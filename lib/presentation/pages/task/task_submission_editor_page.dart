import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/navigation_observer.dart';
import '../../../domain/models/content_block.dart';
import '../../../domain/models/course.dart';
import '../../../domain/models/learning_space.dart';
import '../../../domain/models/learning_space_group.dart';
import '../../../domain/models/learning_space_group_membership.dart';
import '../../../domain/models/task.dart';
import '../../../domain/models/task_submission.dart';
import '../../../domain/models/user.dart';
import '../../providers/content_block/content_block_provider.dart';
import '../../providers/common/unsaved_changes_provider.dart';
import '../../providers/auth/auth_provider.dart';
import '../../providers/group/group_provider.dart';
import '../../providers/membership/membership_provider.dart';
import '../../providers/task_submission/task_submission_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/bottom_navigation_dock.dart';
import '../../widgets/content_block/content_block_components.dart';
import '../../widgets/notifications/app_notifications.dart';

import '../common/common.dart';
import '../../widgets/common/common.dart';

class TaskSubmissionEditorPage extends ConsumerStatefulWidget {
  final Course course;
  final LearningSpace learningSpace;
  final Task task;
  final String studentId;
  final TaskSubmission? initialSubmission;

  const TaskSubmissionEditorPage({
    super.key,
    required this.course,
    required this.learningSpace,
    required this.task,
    required this.studentId,
    this.initialSubmission,
  });

  @override
  ConsumerState<TaskSubmissionEditorPage> createState() =>
      _TaskSubmissionEditorPageState();
}

class _TaskSubmissionEditorPageState
    extends ConsumerState<TaskSubmissionEditorPage>
    with RouteAware, WidgetsBindingObserver {
  static const _draftCachePrefix = 'submission_drafts_';
  static const Duration _groupSoftKickDelay = Duration(minutes: 10);

  final RouteObserver<PageRoute<dynamic>> _routeObserver = routeObserver;
  final Map<String, String> _draftContents = {};
  ProviderSubscription<AsyncValue<List<ContentBlock>>>? _blocksSubscription;
  ProviderSubscription<User?>? _currentUserSubscription;
  late final StateController<UnsavedChangesGuard?> _unsavedGuardController;

  TaskSubmission? _submission;
  ContentBlockOwnerArgs? _ownerArgs;
  _SubmissionOwner? _submissionOwner;
  LearningSpaceGroup? _groupForSubmission;
  User? _currentUser;
  String? _activeDraftCacheKey;
  Timer? _draftPersistDebounce;
  final Set<String> _localBlockIds = <String>{};
  final Set<String> _dirtyBlockIds = <String>{};
  bool _hasOrderChanges = false;
  int _tempBlockSeed = 0;
  List<ContentBlock> _serverBlocks = [];
  Timer? _groupSoftKickTimer;
  List<ContentBlock> _blocks = [];
  List<ContentBlock> _reorderBuffer = [];

  bool _isLoadingSubmission = true;
  String? _submissionError;
  String? _forbiddenReason;
  bool _isOrganizing = false;
  bool _isSavingOrder = false;
  bool _isCreatingBlock = false;
  bool _isFabExpanded = false;
  bool _isSubmitting = false;
  bool _shouldNotifyParent = false;
  bool _guardRegistered = false;
  String? _editingBlockId;
  String? _savingBlockId;
  bool _hasEditingLock = false;
  bool _isLockingSubmission = false;
  bool _isLockedByAnotherUser = false;

  bool get _isSubmitted => _submission?.isSubmitted ?? false;
  bool get _hasUnsyncedBlockChanges =>
      _localBlockIds.isNotEmpty ||
      _dirtyBlockIds.isNotEmpty ||
      _hasOrderChanges;
  bool get _hasPendingDrafts =>
      _draftContents.isNotEmpty ||
      _savingBlockId != null ||
      _hasUnsyncedBlockChanges;
  bool get _usesGroupSemaphore => widget.task.isGroupTask;
  bool get _hasEditingRights => _usesGroupSemaphore ? _hasEditingLock : true;
  bool get _canEditContent =>
      !_isSubmitted && !_isLockedByAnotherUser && _hasEditingRights;
  bool get _isAwaitingLock =>
      _usesGroupSemaphore &&
      !_isSubmitted &&
      !_hasEditingLock &&
      !_isLockedByAnotherUser;

  @override
  void initState() {
    super.initState();
    _unsavedGuardController = ref.read(unsavedChangesGuardProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
    _currentUser = ref.read(currentUserProvider);
    _currentUserSubscription = ref.listenManual<User?>(
      currentUserProvider,
      (previous, next) {
        if (!mounted) return;
        if (previous?.id == next?.id) return;
        setState(() => _currentUser = next);
      },
      fireImmediately: false,
    );
    final initialSubmission = widget.initialSubmission;
    if (initialSubmission != null) {
      unawaited(_bootstrapSubmission(initialSubmission));
    } else {
      _initializeSubmissionContext(forceOwnerResolution: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      _routeObserver.subscribe(this, route);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _cancelGroupSoftKickTimer();
        _refreshSubmissionStateWithoutLoader();
        break;
      case AppLifecycleState.detached:
        _cancelGroupSoftKickTimer();
        unawaited(
          _saveDraftSubmission(
            silent: true,
            awaitBlockSave: true,
            releaseLock: _usesGroupSemaphore,
          ),
        );
        break;
      default:
        _persistDraftsSoon();
        _scheduleGroupSoftKick();
        unawaited(_saveDraftSubmission(
          silent: true,
          awaitBlockSave: true,
        ));
        break;
    }
  }

  @override
  void dispose() {
    unawaited(_releaseEditingLock(silent: true));
    _blocksSubscription?.close();
    unawaited(_persistDraftsImmediately());
    _currentUserSubscription?.close();
    _routeObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _draftPersistDebounce?.cancel();
    _groupSoftKickTimer?.cancel();
    _unsavedGuardController.state = null;
    super.dispose();
  }

  Future<void> _bootstrapSubmission(TaskSubmission submission) async {
    final owner = submission.groupId != null
        ? _SubmissionOwner.group(ownerId: submission.groupId!)
        : _SubmissionOwner.student(submission.studentId ?? widget.studentId);

    setState(() {
      _submissionOwner = owner;
      _submission = submission;
      _ownerArgs = ContentBlockOwnerArgs(
        ownerType: 'task_submission',
        ownerId: submission.id,
      );
      _activeDraftCacheKey = submission.id;
      _isLoadingSubmission = false;
      _submissionError = null;
      _forbiddenReason = null;
    });

    if (submission.groupId != null) {
      unawaited(_loadGroupMetadata(submission.groupId!));
    }

    _subscribeToBlocks();
    _registerGuardIfNeeded();
    await _restoreDraftsFromCache(submission.id);
    await _handleEditingSemaphore(updatedSubmission: submission);
  }

  Future<void> _loadGroupMetadata(String groupId) async {
    try {
      final groups =
          await ref.read(groupsProvider(widget.learningSpace.id).future);
      LearningSpaceGroup? group;
      for (final candidate in groups) {
        if (candidate.id == groupId) {
          group = candidate;
          break;
        }
      }
      if (group != null && mounted) {
        setState(() => _groupForSubmission = group);
      }
    } catch (_) {}
  }

  Future<void> _initializeSubmissionContext({
    bool forceOwnerResolution = false,
    bool showGlobalLoader = true,
  }) async {
    if (!mounted) return;
    if (showGlobalLoader) {
      setState(() {
        _isLoadingSubmission = true;
        _submissionError = null;
      });
    } else {
      setState(() {
        _submissionError = null;
      });
    }

    if (forceOwnerResolution) {
      if (widget.studentId.isNotEmpty) {
        ref.invalidate(studentMembershipsProvider(widget.studentId));
      }
      ref.invalidate(groupsProvider(widget.learningSpace.id));
    }

    final needsOwnerResolution =
        forceOwnerResolution || _submissionOwner == null;
    try {
      _SubmissionOwner? owner = _submissionOwner;
      if (needsOwnerResolution) {
        owner = await _determineSubmissionOwner();
        if (!mounted) return;
        if (owner == null) {
          setState(() {
            _resetSubmissionState();
            _isLoadingSubmission = false;
          });
          return;
        }
        final resolvedOwner = owner;
        setState(() {
          _submissionOwner = resolvedOwner;
          _groupForSubmission = resolvedOwner.group;
          _forbiddenReason = null;
        });
      }

      await _ensureSubmission(owner: owner, showGlobalLoader: false);

      if (showGlobalLoader && mounted) {
        setState(() => _isLoadingSubmission = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submissionError = e.toString();
        _isLoadingSubmission = false;
      });
    }
  }

  Future<_SubmissionOwner?> _determineSubmissionOwner() async {
    if (widget.studentId.isEmpty) {
      if (mounted) {
        setState(() {
          _forbiddenReason = 'No pudimos identificar tu usuario estudiante.';
        });
      }
      return null;
    }

    if (!widget.task.isGroupTask) {
      return _SubmissionOwner.student(widget.studentId);
    }

    final memberships =
        await ref.read(studentMembershipsProvider(widget.studentId).future);
    final groupsList =
        await ref.read(groupsProvider(widget.learningSpace.id).future);
    final groupsById = {
      for (final group in groupsList) group.id: group,
    };

    LearningSpaceGroupMembership? activeMembership;
    for (final membership in memberships) {
      if (!membership.isActive) continue;
      if (groupsById.containsKey(membership.groupId)) {
        activeMembership = membership;
        break;
      }
    }

    if (activeMembership == null) {
      if (mounted) {
        setState(() {
          _forbiddenReason =
              'Necesitas pertenecer a un equipo de este espacio para entregar esta tarea grupal.';
        });
      }
      return null;
    }

    return _SubmissionOwner.group(
      ownerId: activeMembership.groupId,
      group: groupsById[activeMembership.groupId],
      membership: activeMembership,
    );
  }

  Future<void> _ensureSubmission({
    _SubmissionOwner? owner,
    bool showGlobalLoader = false,
  }) async {
    final targetOwner = owner ?? _submissionOwner;
    if (targetOwner == null) return;
    final shouldUnsetLoader = showGlobalLoader || _isLoadingSubmission;
    if (showGlobalLoader) {
      setState(() {
        _isLoadingSubmission = true;
        _submissionError = null;
      });
    } else {
      setState(() {
        _submissionError = null;
      });
    }

    try {
      TaskSubmission? submission;
      if (targetOwner.isGroup) {
        final groupSubmissionUseCase =
            ref.read(getSubmissionForGroupUseCaseProvider);
        submission = await groupSubmissionUseCase.execute(
          taskId: widget.task.id,
          groupId: targetOwner.ownerId,
        );
      } else {
        final studentSubmissionUseCase =
            ref.read(getSubmissionForStudentUseCaseProvider);
        submission = await studentSubmissionUseCase.execute(
          taskId: widget.task.id,
          studentId: targetOwner.ownerId,
        );
      }

      var createdNew = false;
      if (submission == null) {
        if (widget.task.isExpired) {
          if (!mounted) return;
          setState(() {
            _forbiddenReason =
                'La tarea venció el ${widget.task.dueDate!.toLocal()}. No puedes crear entregas para esta tarea.';
            if (shouldUnsetLoader) {
              _isLoadingSubmission = false;
            }
          });
          return;
        }
        final saveDraftUseCase = ref.read(saveSubmissionDraftUseCaseProvider);
        submission = await saveDraftUseCase.execute(
          taskId: widget.task.id,
          studentId: targetOwner.isStudent ? targetOwner.ownerId : null,
          groupId: targetOwner.isGroup ? targetOwner.ownerId : null,
        );
        createdNew = true;
      } else {
        if (widget.task.isExpired && submission.isDraft) {
          try {
            final deleteUseCase =
                ref.read(deleteSubmissionWithBlocksUseCaseProvider);
            await deleteUseCase.execute(submissionId: submission.id);
            await _clearDraftCache();
          } catch (_) {}
          if (!mounted) return;
          setState(() {
            _forbiddenReason =
                'La tarea venció el ${widget.task.dueDate!.toLocal()}. Tu entrega en borrador fue eliminada.';
            if (shouldUnsetLoader) {
              _isLoadingSubmission = false;
            }
          });
          return;
        }
      }

      if (!mounted) return;

      final TaskSubmission resolvedSubmission = submission;
      setState(() {
        _submission = resolvedSubmission;
        _ownerArgs = ContentBlockOwnerArgs(
          ownerType: 'task_submission',
          ownerId: resolvedSubmission.id,
        );
        if (createdNew) {
          _shouldNotifyParent = true;
        }
      });
      _subscribeToBlocks();
      _registerGuardIfNeeded();
      final previousCacheKey = _activeDraftCacheKey;
      final newCacheKey = resolvedSubmission.id;
      final shouldHydrateDrafts =
          previousCacheKey != newCacheKey && _draftContents.isEmpty;
      _activeDraftCacheKey = newCacheKey;
      if (shouldHydrateDrafts) {
        await _restoreDraftsFromCache(newCacheKey);
      }
      await _handleEditingSemaphore(updatedSubmission: resolvedSubmission);

      if (shouldUnsetLoader && mounted) {
        setState(() => _isLoadingSubmission = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submissionError = e.toString();
        if (shouldUnsetLoader) {
          _isLoadingSubmission = false;
        }
      });
    }
  }

  void _resetSubmissionState() {
    _blocksSubscription?.close();
    _blocksSubscription = null;
    _submissionOwner = null;
    _submission = null;
    _ownerArgs = null;
    _groupForSubmission = null;
    _activeDraftCacheKey = null;
    _draftContents.clear();
    _editingBlockId = null;
    _savingBlockId = null;
    _hasEditingLock = false;
    _isLockedByAnotherUser = false;
    _serverBlocks = [];
    _localBlockIds.clear();
    _dirtyBlockIds.clear();
    _hasOrderChanges = false;
    _tempBlockSeed = 0;
    _blocks = [];
    _reorderBuffer = [];
  }

  Future<void> _restoreDraftsFromCache(String submissionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_draftCachePrefix$submissionId');
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      if (!mounted) return;
      setState(() {
        decoded.forEach((key, value) {
          _draftContents[key] = value?.toString() ?? '';
        });
      });
    } catch (_) {}
  }

  void _persistDraftsSoon() {
    _draftPersistDebounce?.cancel();
    _draftPersistDebounce = Timer(const Duration(milliseconds: 400), () {
      unawaited(_persistDraftsImmediately());
    });
  }

  Future<void> _persistDraftsImmediately() async {
    final submissionId = _activeDraftCacheKey ?? _submission?.id;
    if (submissionId == null || submissionId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    if (_draftContents.isEmpty) {
      await prefs.remove('$_draftCachePrefix$submissionId');
      return;
    }
    await prefs.setString(
      '$_draftCachePrefix$submissionId',
      jsonEncode(_draftContents),
    );
  }

  String _nextTempBlockId() {
    _tempBlockSeed += 1;
    return 'submission-local-$_tempBlockSeed';
  }

  List<ContentBlock> _withSequentialPositions(List<ContentBlock> source) {
    final updated = <ContentBlock>[];
    for (var i = 0; i < source.length; i++) {
      updated.add(source[i].copyWith(position: i + 1));
    }
    return updated;
  }

  void _restoreBlocksFromServerSnapshot() {
    _blocks = List<ContentBlock>.from(_serverBlocks);
    _reorderBuffer = List<ContentBlock>.from(_serverBlocks);
    _localBlockIds.clear();
    _dirtyBlockIds.clear();
    _hasOrderChanges = false;
  }

  ContentBlock? _blockById(List<ContentBlock> source, String blockId) {
    for (final block in source) {
      if (block.id == blockId) return block;
    }
    return null;
  }

  void _updateLocalBlockContent(String blockId, String markdown) {
    final updated = <ContentBlock>[];
    for (final block in _blocks) {
      if (block.id == blockId) {
        updated.add(block.copyWith(data: {'markdown': markdown}));
      } else {
        updated.add(block);
      }
    }
    _blocks = updated;
    if (!_isOrganizing) {
      _reorderBuffer = List<ContentBlock>.from(_blocks);
    }
  }

  void _markBlockDirty(String blockId) {
    if (_localBlockIds.contains(blockId)) {
      return;
    }
    final serverBlock = _blockById(_serverBlocks, blockId);
    final localBlock = _blockById(_blocks, blockId);
    if (serverBlock == null || localBlock == null) {
      _dirtyBlockIds.add(blockId);
      return;
    }
    final localText = _readContent(localBlock).trim();
    final serverText = _readContent(serverBlock).trim();
    if (localText == serverText) {
      _dirtyBlockIds.remove(blockId);
    } else {
      _dirtyBlockIds.add(blockId);
    }
  }

  void _applyDraftContentsToBlocks() {
    if (_draftContents.isEmpty) return;
    final entries = Map<String, String>.from(_draftContents);
    setState(() {
      entries.forEach((blockId, text) {
        _updateLocalBlockContent(blockId, text);
        _markBlockDirty(blockId);
      });
      _draftContents.clear();
      _editingBlockId = null;
      _savingBlockId = null;
    });
    _persistDraftsSoon();
  }

  void _scheduleGroupSoftKick() {
    if (!_usesGroupSemaphore) return;
    if (!_hasEditingLock) return;
    _groupSoftKickTimer?.cancel();
    _groupSoftKickTimer = Timer(_groupSoftKickDelay, () {
      unawaited(_handleGroupSoftKickTimeout());
    });
  }

  void _cancelGroupSoftKickTimer() {
    _groupSoftKickTimer?.cancel();
    _groupSoftKickTimer = null;
  }

  bool get _hasDeadline => widget.task.dueDate != null;

  String _formatDeadline(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }

  Future<bool> _ensureTaskIsEditable({
    bool silent = false,
    bool exitEditor = true,
    bool showDialog = true,
  }) async {
    if (!_hasDeadline || !widget.task.isExpired) {
      return true;
    }
    await _handleExpiredTaskCleanup(
      silent: silent,
      exitEditor: exitEditor,
      showDialog: showDialog,
    );
    return false;
  }

  Future<void> _handleExpiredTaskCleanup({
    bool silent = false,
    bool exitEditor = true,
    bool showDialog = true,
  }) async {
    final submission = _submission;
    if (submission != null) {
      await _releaseEditingLock(silent: true);
      try {
        final deleteUseCase =
            ref.read(deleteSubmissionWithBlocksUseCaseProvider);
        await deleteUseCase.execute(submissionId: submission.id);
      } catch (_) {}
    }
    await _clearDraftCache();
    if (!mounted) return;
    setState(() {
      _draftContents.clear();
      _submission = null;
      _isSubmitting = false;
      _hasEditingLock = false;
      _isLockedByAnotherUser = false;
      _shouldNotifyParent = true;
    });
    if (!silent && showDialog) {
      final dueLabel = widget.task.dueDate != null
          ? _formatDeadline(widget.task.dueDate!)
          : 'la fecha límite';
      await AppNotifications.showFailureDialog(
        context,
        title: 'Tarea vencida',
        message:
            'La tarea venció el $dueLabel. Eliminamos tu borrador para liberar el recurso compartido.',
      );
    }
    if (exitEditor && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _handleGroupSoftKickTimeout() async {
    _groupSoftKickTimer?.cancel();
    _groupSoftKickTimer = null;
    if (!_usesGroupSemaphore) return;
    final success = await _saveDraftSubmission(
      silent: true,
      awaitBlockSave: true,
      releaseLock: true,
      exitEditorAfterSave: true,
    );
    if (!success) {
      await _releaseEditingLock(silent: true);
    }
  }

  Future<void> _clearDraftCache() async {
    final submissionId = _activeDraftCacheKey ?? _submission?.id;
    if (submissionId == null || submissionId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_draftCachePrefix$submissionId');
  }

  Future<void> _handleEditingSemaphore(
      {TaskSubmission? updatedSubmission}) async {
    final submission = updatedSubmission ?? _submission;
    final userId = _currentUser?.id;
    if (!mounted) return;

    if (submission == null || userId == null || userId.isEmpty) {
      setState(() {
        _hasEditingLock = false;
        _isLockedByAnotherUser = false;
      });
      return;
    }

    if (!_usesGroupSemaphore) {
      setState(() {
        _hasEditingLock = true;
        _isLockedByAnotherUser = false;
      });
      return;
    }

    if (submission.isLockedBy(userId)) {
      if (!mounted) return;
      setState(() {
        _isLockedByAnotherUser = true;
        _hasEditingLock = false;
      });
      return;
    }

    if (submission.isLockedByCurrent(userId)) {
      if (!mounted) return;
      setState(() {
        _isLockedByAnotherUser = false;
        _hasEditingLock = true;
      });
      return;
    }

    await _acquireEditingLock(submission: submission);
  }

  Future<void> _acquireEditingLock({TaskSubmission? submission}) async {
    if (!_usesGroupSemaphore) {
      setState(() {
        _hasEditingLock = true;
        _isLockedByAnotherUser = false;
      });
      return;
    }
    final targetSubmission = submission ?? _submission;
    final userId = _currentUser?.id;
    if (targetSubmission == null || userId == null || userId.isEmpty) return;
    if (_isLockingSubmission || _hasEditingLock || _isSubmitted) return;

    setState(() {
      _isLockingSubmission = true;
    });

    try {
      final useCase = ref.read(updateSubmissionEditingStateUseCaseProvider);
      final updated = await useCase.execute(
        submissionId: targetSubmission.id,
        isEditing: true,
        editorUserId: userId,
      );
      if (!mounted) {
        _submission = updated;
        _hasEditingLock = true;
        _isLockedByAnotherUser = false;
        return;
      }
      setState(() {
        _submission = updated;
        _hasEditingLock = true;
        _isLockedByAnotherUser = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasEditingLock = false;
        _isLockedByAnotherUser = true;
      });
      _showWarningSnack(
        'No pudimos reservar la edición. Intenta nuevamente en unos segundos.',
      );
    } finally {
      if (mounted) {
        setState(() => _isLockingSubmission = false);
      } else {
        _isLockingSubmission = false;
      }
    }
  }

  Future<void> _releaseEditingLock({bool silent = false}) async {
    if (!_usesGroupSemaphore) {
      _hasEditingLock = false;
      _isLockedByAnotherUser = false;
      return;
    }
    if (!_hasEditingLock) return;
    final submission = _submission;
    final userId = _currentUser?.id;
    if (submission == null || userId == null || userId.isEmpty) return;
    if (submission.whoIsEditing != null && submission.whoIsEditing != userId) {
      _hasEditingLock = false;
      return;
    }
    try {
      final useCase = ref.read(updateSubmissionEditingStateUseCaseProvider);
      final updated = await useCase.execute(
        submissionId: submission.id,
        isEditing: false,
        editorUserId: null,
      );
      if (!mounted) {
        _submission = updated;
        _hasEditingLock = false;
        _isLockedByAnotherUser = false;
        return;
      }
      setState(() {
        _submission = updated;
        _hasEditingLock = false;
        _isLockedByAnotherUser = false;
      });
    } catch (_) {
      if (!silent && mounted) {
        _showWarningSnack(
          'No pudimos liberar la edición. Verifica tu conexión.',
        );
      }
    }
  }

  void _refreshSubmissionStateWithoutLoader() {
    final owner = _submissionOwner;
    if (owner == null) return;
    unawaited(_ensureSubmission(owner: owner, showGlobalLoader: false));
  }

  void _subscribeToBlocks() {
    _blocksSubscription?.close();
    final args = _ownerArgs;
    if (args == null) return;
    _blocksSubscription = ref.listenManual<AsyncValue<List<ContentBlock>>>(
      contentBlocksByOwnerProvider(args),
      (prev, next) {
        next.whenData((value) {
          if (!mounted) return;
          final sorted = List<ContentBlock>.from(value)
            ..sort((a, b) => a.position.compareTo(b.position));
          setState(() {
            _serverBlocks = List<ContentBlock>.from(sorted);
            if (!_hasUnsyncedBlockChanges) {
              _blocks = List<ContentBlock>.from(_serverBlocks);
              if (!_isOrganizing) {
                _reorderBuffer = List<ContentBlock>.from(_blocks);
              }
            }
          });
        });
      },
      fireImmediately: true,
    );
  }

  void _registerGuardIfNeeded() {
    if (_guardRegistered) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _unsavedGuardController.state =
          (intent) => _confirmDiscardDrafts(intentDescription: intent);
    });
    _guardRegistered = true;
  }

  Future<void> _reloadBlocksFromServer() async {
    final args = _ownerArgs;
    if (args == null) return;
    final fresh = await ref.refresh(
      contentBlocksByOwnerProvider(args).future,
    );
    if (!mounted) return;
    setState(() {
      _serverBlocks = List<ContentBlock>.from(fresh)
        ..sort((a, b) => a.position.compareTo(b.position));
      if (!_hasUnsyncedBlockChanges) {
        _blocks = List<ContentBlock>.from(_serverBlocks);
        _reorderBuffer = List<ContentBlock>.from(_serverBlocks);
      }
    });
  }

  Future<void> _handleCreateTextBlock() async {
    if (_isCreatingBlock || _ownerArgs == null || _submission == null) return;
    if (!_canEditContent) {
      _showLockRestrictionMessage();
      return;
    }
    setState(() => _isCreatingBlock = true);
    try {
      final tempId = _nextTempBlockId();
      final submissionId = _submission!.id;
      final newBlock = ContentBlock(
        id: tempId,
        ownerType: 'task_submission',
        ownerId: submissionId,
        type: 'text',
        position: _blocks.length + 1,
        data: const {'markdown': ''},
        createdAt: DateTime.now(),
        isActive: true,
      );
      setState(() {
        final updated = List<ContentBlock>.from(_blocks)..add(newBlock);
        _blocks = _withSequentialPositions(updated);
        _reorderBuffer = List<ContentBlock>.from(_blocks);
        _localBlockIds.add(tempId);
        _hasOrderChanges = true;
        _editingBlockId = tempId;
        _draftContents[tempId] = '';
      });
      _persistDraftsSoon();
      _showToast('Bloque de texto añadido a tu borrador.');
    } finally {
      if (mounted) {
        setState(() => _isCreatingBlock = false);
      }
    }
    HapticFeedback.lightImpact();
  }

  Future<void> _enterOrganizeMode() async {
    if (_blocks.length < 2) {
      await _showBlockingDialog(
        'Necesitas al menos dos bloques para reorganizar.',
      );
      return;
    }
    if (_isOrganizing) return;
    if (!_canEditContent) {
      _showLockRestrictionMessage();
      return;
    }
    setState(() {
      _isOrganizing = true;
      _reorderBuffer = List<ContentBlock>.from(_blocks);
      _editingBlockId = null;
    });
    HapticFeedback.lightImpact();
  }

  void _cancelOrganizeMode() {
    if (!_isOrganizing) return;
    setState(() {
      _isOrganizing = false;
      _reorderBuffer = List<ContentBlock>.from(_blocks);
    });
  }

  void _handleReorder(int oldIndex, int newIndex) {
    if (!_isOrganizing) return;
    if (newIndex > oldIndex) newIndex -= 1;
    setState(() {
      final item = _reorderBuffer.removeAt(oldIndex);
      _reorderBuffer.insert(newIndex, item);
    });
    HapticFeedback.selectionClick();
  }

  Future<void> _saveBlocksOrder() async {
    if (!_isOrganizing || _isSavingOrder) return;
    var hasChanges = _reorderBuffer.length != _blocks.length;
    if (!hasChanges) {
      for (var i = 0; i < _reorderBuffer.length; i++) {
        if (_reorderBuffer[i].id != _blocks[i].id) {
          hasChanges = true;
          break;
        }
      }
    }
    if (!hasChanges) {
      _showToast('El orden permanece igual.');
      setState(() => _isOrganizing = false);
      return;
    }
    setState(() {
      _isSavingOrder = true;
      _blocks = _withSequentialPositions(_reorderBuffer);
      _reorderBuffer = List<ContentBlock>.from(_blocks);
      _isOrganizing = false;
      _hasOrderChanges = true;
    });
    _persistDraftsSoon();
    _showToast('Orden actualizado en tu borrador.');
    if (mounted) {
      setState(() => _isSavingOrder = false);
    }
  }

  void _startEditingBlock(ContentBlock block) {
    if (_savingBlockId != null) return;
    if (!_canEditContent) {
      _showLockRestrictionMessage();
      return;
    }
    _releaseEditorFocus();
    setState(() {
      _editingBlockId = block.id;
      _draftContents.putIfAbsent(block.id, () => _readContent(block));
    });
    _persistDraftsSoon();
  }

  void _cancelEditingBlock() {
    if (_editingBlockId == null) return;
    final closingId = _editingBlockId!;
    _releaseEditorFocus();
    setState(() {
      _editingBlockId = null;
      _savingBlockId = null;
      _draftContents.remove(closingId);
    });
    _persistDraftsSoon();
  }

  Future<void> _saveBlockContent(ContentBlock block) async {
    if (_savingBlockId != null) return;
    final current = _readContent(block);
    final draft = _draftContents[block.id] ?? current;
    if (draft.trim() == current.trim()) {
      setState(() {
        _draftContents.remove(block.id);
        _editingBlockId = null;
      });
      _persistDraftsSoon();
      _showToast('No hiciste cambios en este bloque.');
      return;
    }
    setState(() => _savingBlockId = block.id);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    setState(() {
      _updateLocalBlockContent(block.id, draft);
      _draftContents.remove(block.id);
      _editingBlockId = null;
      _savingBlockId = null;
      _markBlockDirty(block.id);
    });
    _persistDraftsSoon();
    _showToast('Bloque actualizado en tu borrador.');
  }

  Future<void> _handleSubmitDelivery() async {
    if (_submission == null || _isSubmitted) return;
    final canContinue = await _ensureTaskIsEditable(
      silent: false,
      exitEditor: true,
      showDialog: true,
    );
    if (!canContinue) return;
    if (_blocks.isEmpty) {
      _showBlockingDialog('Agrega contenido antes de enviar tu entrega.');
      return;
    }
    if (_savingBlockId != null) {
      _showBlockingDialog(
          'Espera a que termine el guardado del bloque en curso.');
      return;
    }
    final shouldSubmit = await _showSubmitConfirmationDialog();
    if (!shouldSubmit) return;
    setState(() => _isSubmitting = true);
    final draftsCommitted = await _commitDraftBlocks();
    if (!draftsCommitted) {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
      return;
    }
    try {
      final submitUseCase = ref.read(submitTaskUseCaseProvider);
      final updated = await submitUseCase.execute(
        submissionId: _submission!.id,
        task: widget.task,
      );
      if (!mounted) return;
      setState(() {
        _submission = updated;
        _isSubmitting = false;
        _shouldNotifyParent = true;
      });
      await _clearDraftCache();
      if (mounted) {
        setState(() {
          _draftContents.clear();
        });
      }
      _persistDraftsSoon();
      await _releaseEditingLock(silent: true);
      _showToast('¡Entrega enviada correctamente!');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final errorMsg = e.toString();
      if (errorMsg.contains('venció') || errorMsg.contains('deadline')) {
        try {
          final deleteUseCase =
              ref.read(deleteSubmissionWithBlocksUseCaseProvider);
          await deleteUseCase.execute(submissionId: _submission!.id);
          await _clearDraftCache();
          if (!mounted) return;
          setState(() {
            _draftContents.clear();
            _submission = null;
          });
          await AppNotifications.showFailureDialog(
            context,
            title: 'Tarea vencida',
            message:
                'La tarea ya venció. Tu entrega fue cancelada y eliminada.',
          );
          if (mounted) {
            Navigator.of(context).pop(true);
          }
          return;
        } catch (_) {}
      }
      if (!mounted) return;
      await AppNotifications.showFailureDialog(
        context,
        title: 'No pudimos enviar tu entrega',
        message: 'Intenta nuevamente. Detalle: $e',
      );
    }
  }

  Future<bool> _confirmDiscardDrafts({String? intentDescription}) async {
    if (!_hasPendingDrafts) {
      await _releaseEditingLockOnExit();
      return true;
    }
    _releaseEditorFocus();
    final actionLabel = intentDescription ?? 'continuar';
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Cambios sin guardar'),
          content: Text(
            'Tienes ediciones pendientes en tus bloques. Antes de $actionLabel '
            'guarda tu borrador o envía la tarea para no perder cambios. '
            '¿Deseas descartar el contenido y continuar?',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('SEGUIR EDITANDO'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('DESCARTAR Y SALIR'),
            ),
          ],
        );
      },
    );
    if (result == true) {
      if (mounted) {
        setState(() {
          _draftContents.clear();
          _editingBlockId = null;
          _savingBlockId = null;
          _restoreBlocksFromServerSnapshot();
        });
        _persistDraftsSoon();
      }
      await _releaseEditingLockOnExit();
      return true;
    }
    return result ?? false;
  }

  Future<void> _releaseEditingLockOnExit() async {
    if (!_usesGroupSemaphore || !_hasEditingLock) return;
    await _releaseEditingLock(silent: true);
  }

  void _releaseEditorFocus() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _showBlockingDialog(String message) {
    return AppNotifications.showFailureDialog(
      context,
      title: 'Acción no disponible',
      message: message,
    );
  }

  Future<bool> _showSubmitConfirmationDialog() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Enviar entrega'),
          content: const Text(
            'Una vez enviada, ya no podrás editar tu entrega. ¿Deseas continuar?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('CANCELAR'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('ENVIAR'),
            ),
          ],
        );
      },
    );
    return result == true;
  }

  void _showLockRestrictionMessage() {
    if (_isLockedByAnotherUser) {
      _showWarningSnack(
        'Otro integrante está editando esta entrega en este momento.',
      );
    } else {
      _showWarningSnack('Estamos asegurando tu turno de edición…');
    }
  }

  void _showToast(String message) {
    AppNotifications.showSuccessToast(context, message);
  }

  Future<void> _handleSaveDraft() async {
    if (_submission == null || !_canEditContent) return;
    await _saveDraftSubmission(
      awaitBlockSave: false,
      silent: false,
      showSuccessToast: true,
    );
  }

  void _showWarningSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _readContent(ContentBlock block) {
    final data = block.data;
    final markdown = data['markdown'];
    if (markdown is String) return markdown;
    if (markdown != null) return markdown.toString();
    final legacy = data['content'];
    if (legacy is String) return legacy;
    if (legacy != null) return legacy.toString();
    return '';
  }

  Future<bool> _commitDraftBlocks() async {
    _applyDraftContentsToBlocks();
    if (!_hasUnsyncedBlockChanges) {
      return true;
    }
    final submission = _submission;
    if (submission == null) {
      return false;
    }

    final updateUseCase = ref.read(updateBlockUseCaseProvider);
    final addTextBlockUseCase = ref.read(addTextBlockUseCaseProvider);
    final reorderUseCase = ref.read(reorderContentBlocksUseCaseProvider);

    try {
      final updatedBlocks = <String, ContentBlock>{};
      for (final blockId in List<String>.from(_dirtyBlockIds)) {
        if (_localBlockIds.contains(blockId)) continue;
        final block = _blockById(_blocks, blockId);
        if (block == null) continue;
        final updated = await updateUseCase.execute(
          blockId: blockId,
          data: {'markdown': _readContent(block)},
        );
        updatedBlocks[blockId] = updated;
      }

      final createdBlocks = <String, ContentBlock>{};
      for (final block in _blocks) {
        if (!_localBlockIds.contains(block.id)) continue;
        final created = await addTextBlockUseCase.execute(
          ownerType: block.ownerType,
          ownerId: block.ownerId,
          content: _readContent(block),
          position: block.position,
        );
        createdBlocks[block.id] = created;
      }

      if (createdBlocks.isNotEmpty || updatedBlocks.isNotEmpty) {
        setState(() {
          _blocks = _blocks.map((block) {
            final created = createdBlocks[block.id];
            if (created != null) {
              return created.copyWith(position: block.position);
            }
            final updated = updatedBlocks[block.id];
            return updated ?? block;
          }).toList();
        });
      }

      List<ContentBlock>? reorderedSnapshot;
      if (_hasOrderChanges || createdBlocks.isNotEmpty) {
        final orderedIds = _blocks.map((b) => b.id).toList();
        final reordered = await reorderUseCase.execute(
          orderedBlockIds: orderedIds,
        );
        reorderedSnapshot = List<ContentBlock>.from(reordered)
          ..sort((a, b) => a.position.compareTo(b.position));
      }

      if (mounted) {
        setState(() {
          if (reorderedSnapshot != null) {
            _serverBlocks = reorderedSnapshot;
            _blocks = List<ContentBlock>.from(_serverBlocks);
            _reorderBuffer = List<ContentBlock>.from(_serverBlocks);
          } else {
            if (createdBlocks.isNotEmpty) {
              _serverBlocks = _withSequentialPositions(_blocks);
            }
            if (updatedBlocks.isNotEmpty) {
              _serverBlocks = _serverBlocks.map((block) {
                final replacement = updatedBlocks[block.id];
                return replacement ?? block;
              }).toList();
            }
          }
          _localBlockIds.clear();
          _dirtyBlockIds.clear();
          _hasOrderChanges = false;
        });
      }

      _persistDraftsSoon();
      return true;
    } catch (e) {
      if (mounted) {
        await AppNotifications.showFailureDialog(
          context,
          title: 'No pudimos guardar tus cambios',
          message: 'Intenta nuevamente. Detalle: $e',
        );
      }
      return false;
    }
  }

  Future<void> _waitForActiveBlockSave() async {
    while (_savingBlockId != null) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
  }

  Future<bool> _saveDraftSubmission({
    required bool awaitBlockSave,
    bool silent = false,
    bool releaseLock = false,
    bool exitEditorAfterSave = false,
    bool showSuccessToast = true,
  }) async {
    final submission = _submission;
    if (submission == null || _isSubmitted) {
      return false;
    }

    final canContinue = await _ensureTaskIsEditable(
      silent: silent,
      exitEditor: true,
      showDialog: !silent,
    );
    if (!canContinue) {
      return false;
    }

    if (_savingBlockId != null && !awaitBlockSave) {
      if (!silent) {
        _showWarningSnack('Estamos guardando un bloque. Intenta nuevamente.');
      }
      return false;
    }

    if (awaitBlockSave) {
      await _waitForActiveBlockSave();
    }

    if (!silent && mounted) {
      setState(() => _isSubmitting = true);
    }

    final draftsCommitted = await _commitDraftBlocks();
    if (!draftsCommitted) {
      if (!silent && mounted) {
        setState(() => _isSubmitting = false);
      }
      return false;
    }
    if (_ownerArgs != null) {
      ref.invalidate(contentBlocksByOwnerProvider(_ownerArgs!));
    }

    try {
      final saveDraftUseCase = ref.read(saveSubmissionDraftUseCaseProvider);
      final updated = await saveDraftUseCase.execute(
        taskId: widget.task.id,
        studentId: submission.studentId,
        groupId: submission.groupId,
        existingSubmissionId: submission.id,
      );
      if (mounted) {
        setState(() {
          _submission = updated;
          if (!silent) {
            _isSubmitting = false;
          }
          _shouldNotifyParent = true;
        });
        if (!silent && showSuccessToast) {
          _showToast('Borrador actualizado.');
        }
      }
      if (releaseLock) {
        await _releaseEditingLock(silent: true);
      }
      if (exitEditorAfterSave && mounted) {
        final navigator = Navigator.of(context);
        if (navigator.canPop()) {
          navigator.pop(true);
        }
      }
      return true;
    } catch (e) {
      if (!silent && mounted) {
        setState(() => _isSubmitting = false);
        await AppNotifications.showFailureDialog(
          context,
          title: 'No pudimos guardar el borrador',
          message: 'Intenta nuevamente. Detalle: $e',
        );
      } else {}
      return false;
    }
  }

  @override
  void didPush() => _collapseFab(expandSilently: true);

  @override
  void didPushNext() {
    _collapseFab(expandSilently: true);
    unawaited(_releaseEditingLock(silent: true));
  }

  @override
  void didPopNext() {
    _collapseFab(expandSilently: false);
    _refreshSubmissionStateWithoutLoader();
  }

  @override
  void didPop() {
    unawaited(_releaseEditingLock(silent: true));
  }

  void _toggleFab() {
    setState(() => _isFabExpanded = !_isFabExpanded);
  }

  void _collapseFab({bool expandSilently = false}) {
    if (!_isFabExpanded) return;
    if (expandSilently) {
      _isFabExpanded = false;
    } else {
      setState(() => _isFabExpanded = false);
    }
  }

  Future<void> _handleWillPop() async {
    final navigator = Navigator.of(context);
    final canLeave = await _confirmDiscardDrafts(
      intentDescription: 'salir de tu entrega',
    );
    if (!canLeave || !mounted) return;
    await _releaseEditingLock(silent: true);
    if (!mounted) return;
    navigator.pop(_shouldNotifyParent);
  }

  @override
  Widget build(BuildContext context) {
    if (_forbiddenReason != null) {
      return Scaffold(
        bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline,
                      size: 64, color: Theme.of(context).colorScheme.error),
                  const SizedBox(height: 16),
                  Text(
                    _forbiddenReason!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: const Text('VOLVER'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleWillPop();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        floatingActionButton: _buildFab(),
        floatingActionButtonLocation: _isOrganizing
            ? FloatingActionButtonLocation.centerFloat
            : FloatingActionButtonLocation.endFloat,
        bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
        body: SafeArea(
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoadingSubmission) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_submissionError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: Colors.redAccent, size: 48),
              const SizedBox(height: 16),
              Text(
                'No pudimos preparar tu entrega. ${_submissionError!}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _initializeSubmissionContext(
                  forceOwnerResolution: widget.task.isGroupTask,
                ),
                child: const Text('REINTENTAR'),
              ),
            ],
          ),
        ),
      );
    }

    final blocksAsync = _ownerArgs == null
        ? const AsyncValue<List<ContentBlock>>.loading()
        : ref.watch(contentBlocksByOwnerProvider(_ownerArgs!));

    final submission = _submission!;
    final isGroup = widget.task.isGroupTask;
    final groupName = _groupForSubmission?.name;
    final statusLabel = submission.isSubmitted ? 'Entregado' : 'Borrador';
    final dueDate = widget.task.dueDate;
    final dueLabel = dueDate == null
        ? 'Sin fecha límite'
        : widget.task.isExpired
            ? _formatDeadline(dueDate)
            : _formatDeadline(dueDate);

    final lockBanner = _buildLockStateBanner();

    final bottomPadding = _isOrganizing ? 160.0 : 32.0;
    final scheme = Theme.of(context).colorScheme;

    return HeroPageScaffold(
      onRefresh: () async {
        final allow = await _confirmDiscardDrafts(
          intentDescription: 'actualizar el contenido',
        );
        if (!allow) return;
        await _initializeSubmissionContext(
          forceOwnerResolution: widget.task.isGroupTask,
          showGlobalLoader: false,
        );
        await _reloadBlocksFromServer();
      },
      scrollThreshold: 140,
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPadding),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      header: HeroHeaderCard(
        onBack: () => _handleWillPop(),
        onMenuTap: null,
        subtitle: Text(
          widget.course.name,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.7),
              ),
        ),
        title: widget.task.title,
        description: widget.learningSpace.name,
        pillTiles: [
          InfoPill(
            label: 'Entrega',
            value: dueLabel,
            icon: Icons.schedule,
          ),
          InfoPill(
            label: 'Ponderación',
            value: '${widget.task.weight.toStringAsFixed(0)}%',
            icon: Icons.leaderboard_outlined,
          ),
          InfoPill(
            label: 'Estado',
            value: statusLabel,
            icon: submission.isSubmitted
                ? Icons.verified_rounded
                : Icons.pending_actions_rounded,
          ),
          if (isGroup && groupName != null && groupName.trim().isNotEmpty)
            InfoPill(
              label: 'Equipo',
              value: groupName,
              icon: Icons.groups_2_rounded,
            ),
        ],
      ),
      children: [
        if (lockBanner != null) ...[
          const SizedBox(height: 16),
          lockBanner,
        ],
        const SizedBox(height: 24),
        _buildBlocksSection(blocksAsync),
      ],
    );
  }

  Widget? _buildLockStateBanner() {
    if (_isLockedByAnotherUser) {
      final message = widget.task.isGroupTask
          ? 'Otro integrante del equipo está editando esta entrega. Vuelve a intentarlo en unos minutos.'
          : 'Ya tienes una sesión de edición abierta en otro dispositivo.';
      return _EditingLockBanner(
        icon: Icons.lock_clock_rounded,
        title: 'Edición en uso',
        message: message,
        actionLabel: 'ACTUALIZAR ESTADO',
        onAction: _refreshSubmissionStateWithoutLoader,
      );
    }
    if (_isAwaitingLock) {
      return _EditingLockBanner(
        icon: Icons.hourglass_bottom_rounded,
        title: 'Reservando turno…',
        message:
            'Preparamos el espacio para tus ediciones. Esto tomará instantes.',
        isLoading: _isLockingSubmission,
      );
    }
    return null;
  }

  Widget? _buildFab() {
    if (_isOrganizing) {
      return ModeFabControls(
        isSaving: _isSavingOrder,
        canSave: true,
        onCancel: _cancelOrganizeMode,
        onSave: _saveBlocksOrder,
        saveIcon: Icons.save_rounded,
        savingIcon: Icons.hourglass_top_rounded,
        saveColor: AppTheme.goldAccent,
        saveForeground: AppTheme.premiumBlack,
        saveLabel: 'GUARDAR ORDEN',
        savingLabel: 'GUARDANDO…',
      );
    }

    if (_isSubmitted) {
      return null;
    }

    if (_isLockedByAnotherUser) {
      return null;
    }

    if (_isAwaitingLock) {
      return _LockingFabIndicator(isBusy: _isLockingSubmission);
    }

    if (!_canEditContent) {
      return null;
    }

    return ExpandableActionsFab(
      isExpanded: _isFabExpanded,
      onToggle: _toggleFab,
      primaryLabel: 'ACCIONES',
      actions: [
        FabActionConfig(
          heroTag: 'submission-create-block',
          label: _isCreatingBlock ? 'CREANDO…' : 'CREAR TEXTO',
          icon: Icons.text_fields_rounded,
          onTap: _isCreatingBlock ? null : _handleCreateTextBlock,
        ),
        FabActionConfig(
          heroTag: 'submission-organize-blocks',
          label: 'REORGANIZAR',
          icon: Icons.drag_indicator,
          onTap: _enterOrganizeMode,
          enabled: _blocks.length >= 2,
        ),
        FabActionConfig(
          heroTag: 'submission-save-draft',
          label: _isSubmitting ? 'GUARDANDO…' : 'GUARDAR BORRADOR',
          icon: Icons.save_outlined,
          onTap: _isSubmitting ? null : _handleSaveDraft,
        ),
        FabActionConfig(
          heroTag: 'submission-submit-task',
          label: _isSubmitting ? 'ENVIANDO…' : 'ENVIAR TAREA',
          icon: Icons.send_rounded,
          onTap: _isSubmitting ? null : _handleSubmitDelivery,
        ),
      ],
      mainHeroTag: 'submission-main-fab',
    );
  }

  Widget _buildBlocksSection(AsyncValue<List<ContentBlock>> blocksAsync) {
    if (blocksAsync.isLoading) {
      return const SectionCard(
        title: 'Contenido de tu entrega',
        child: _SectionLoader(label: 'Cargando bloques…'),
      );
    }

    if (blocksAsync.hasError) {
      return SectionCard(
        title: 'Contenido de tu entrega',
        child: _SectionError(
          message: 'No pudimos cargar tus bloques.',
          onRetry: _reloadBlocksFromServer,
        ),
      );
    }

    if (_blocks.isEmpty) {
      return const SectionCard(
        title: 'Contenido de tu entrega',
        child: EmptyContentBanner(
          message: 'Usa el botón de “ACCIONES” para agregar el primer bloque.',
        ),
      );
    }

    final contentList = _isOrganizing
        ? _buildReorderableBlocks()
        : Column(
            children: [
              for (var i = 0; i < _blocks.length; i++)
                Builder(builder: (context) {
                  final block = _blocks[i];
                  final savedText = _readContent(block);
                  final draftText = _draftContents[block.id] ?? savedText;
                  final isEditing = _editingBlockId == block.id;
                  final hasDraft = _draftContents.containsKey(block.id) ||
                      _dirtyBlockIds.contains(block.id) ||
                      _localBlockIds.contains(block.id);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: ContentBlockTile(
                      block: block,
                      displayPosition: i + 1,
                      isEditing: isEditing,
                      displayText: savedText,
                      draftText: draftText,
                      hasDraft: hasDraft,
                      onEdit: _canEditContent
                          ? () => _startEditingBlock(block)
                          : null,
                      onChanged: (value) {
                        setState(() {
                          if (value == savedText) {
                            _draftContents.remove(block.id);
                          } else {
                            _draftContents[block.id] = value;
                          }
                        });
                        _persistDraftsSoon();
                      },
                      onCancel: _cancelEditingBlock,
                      onSave: (_) => _saveBlockContent(block),
                      isSaving: _savingBlockId == block.id,
                    ),
                  );
                }),
            ],
          );

    return SectionCard(
      title: 'Contenido de tu entrega',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isOrganizing) ...[
            ContentBlockReorderHint(
              isSaving: _isSavingOrder,
              idleLabel: 'Arrastra los bloques para reorganizar tu entrega.',
            ),
            const SizedBox(height: 12),
          ],
          contentList,
        ],
      ),
    );
  }

  Widget _buildReorderableBlocks() {
    final colorScheme = Theme.of(context).colorScheme;
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      onReorder: _handleReorder,
      buildDefaultDragHandles: false,
      itemCount: _reorderBuffer.length,
      proxyDecorator: (child, index, animation) {
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final scale = 1 + (0.02 * animation.value);
            return Transform.scale(scale: scale, child: child);
          },
          child: Material(
            color: Colors.transparent,
            elevation: 6,
            borderRadius: BorderRadius.circular(20),
            shadowColor: colorScheme.primary.withValues(alpha: 0.2),
            child: child,
          ),
        );
      },
      itemBuilder: (context, index) {
        final block = _reorderBuffer[index];
        return Padding(
          key: ValueKey(block.id),
          padding: const EdgeInsets.only(bottom: 14),
          child: ContentBlockTile(
            block: block,
            displayPosition: index + 1,
            dragHandle: ContentBlockDragHandle(index: index),
            isEditing: false,
            displayText: _readContent(block),
            draftText: _readContent(block),
            hasDraft: false,
            onChanged: (_) {},
            onCancel: () {},
            onSave: (_) {},
            isSaving: false,
          ),
        );
      },
    );
  }
}

enum _SubmissionOwnerType { student, group }

class _SubmissionOwner {
  final _SubmissionOwnerType type;
  final String ownerId;
  final LearningSpaceGroup? group;
  final LearningSpaceGroupMembership? membership;

  const _SubmissionOwner._(
    this.type,
    this.ownerId, {
    this.group,
    this.membership,
  });

  factory _SubmissionOwner.student(String studentId) {
    return _SubmissionOwner._(
      _SubmissionOwnerType.student,
      studentId,
    );
  }

  factory _SubmissionOwner.group({
    required String ownerId,
    LearningSpaceGroup? group,
    LearningSpaceGroupMembership? membership,
  }) {
    return _SubmissionOwner._(
      _SubmissionOwnerType.group,
      ownerId,
      group: group,
      membership: membership,
    );
  }

  bool get isGroup => type == _SubmissionOwnerType.group;
  bool get isStudent => type == _SubmissionOwnerType.student;
}

class _EditingLockBanner extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final bool isLoading;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EditingLockBanner({
    required this.icon,
    required this.title,
    required this.message,
    this.isLoading = false,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: colorScheme.primary.withValues(alpha: 0.15),
            ),
            child: Icon(icon, color: colorScheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (isLoading)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.8),
                      ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: onAction,
                    icon: isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LockingFabIndicator extends StatelessWidget {
  final bool isBusy;

  const _LockingFabIndicator({this.isBusy = true});

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: 16 + bottomInset),
      child: FloatingActionButton.extended(
        heroTag: 'submission-locking-fab',
        onPressed: null,
        backgroundColor: Theme.of(context).disabledColor.withValues(alpha: 0.3),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isBusy)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(Icons.hourglass_empty_rounded, size: 18),
            const SizedBox(width: 12),
            Text(isBusy ? 'Reservando edición…' : 'Listo para editar'),
          ],
        ),
      ),
    );
  }
}

class _SectionLoader extends StatelessWidget {
  final String label;

  const _SectionLoader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
      ],
    );
  }
}

class _SectionError extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _SectionError({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.error_outline, color: Colors.redAccent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Colors.redAccent),
          ),
        ),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
      ],
    );
  }
}
