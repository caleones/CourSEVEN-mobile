import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/navigation_observer.dart';
import '../../../domain/models/content_block.dart';
import '../../../domain/models/course.dart';
import '../../../domain/models/learning_space.dart';
import '../../../domain/models/learning_space_group_membership.dart';
import '../../../domain/models/task.dart';
import '../../../domain/models/task_peer_review.dart';
import '../../../domain/models/task_submission.dart';
import '../../providers/auth/auth_provider.dart';
import '../../providers/group/group_provider.dart';
import '../../providers/membership/membership_provider.dart';
import '../../providers/content_block/content_block_provider.dart';
import '../../providers/task/task_provider.dart';
import '../../providers/task_peer_review/task_peer_review_provider.dart';
import '../../providers/task_submission/task_submission_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/bottom_navigation_dock.dart';
import '../../widgets/common/common.dart';
import '../../widgets/content_block/content_block_components.dart';
import '../../widgets/content_block/content_block_continuous_list.dart';
import '../../widgets/content_block/content_block_utils.dart';
import '../../widgets/dialogs/app_dialogs.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../../widgets/task/task_actions_drawer.dart';
import '../course/course_students_page.dart';
import 'task_peer_review_wizard_page.dart';
import 'task_submission_editor_page.dart';
import 'task_submission_viewer_page.dart';
import 'task_submissions_list_page.dart';
import '../learning_space/learning_space_task_create_page.dart';

class TaskDetailPage extends ConsumerStatefulWidget {
  final Course course;
  final LearningSpace learningSpace;
  final Task task;
  final bool isTeacherView;

  const TaskDetailPage({
    super.key,
    required this.course,
    required this.learningSpace,
    required this.task,
    required this.isTeacherView,
  });

  @override
  ConsumerState<TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends ConsumerState<TaskDetailPage>
    with RouteAware {
  final RouteObserver<PageRoute<dynamic>> _routeObserver = routeObserver;
  final Map<String, String> _draftContents = {};
  ProviderSubscription<AsyncValue<List<ContentBlock>>>? _blocksSubscription;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late Task _task;
  late ContentBlockOwnerArgs _ownerArgs;
  List<ContentBlock> _blocks = [];
  List<ContentBlock> _reorderBuffer = [];
  bool _isOrganizing = false;
  bool _isSavingOrder = false;
  bool _isCreatingBlock = false;
  bool _isFabExpanded = false;
  bool _isLifecycleBusy = false;
  bool _shouldRefreshParent = false;
  String? _editingBlockId;
  String? _savingBlockId;

  TaskSubmission? _studentSubmission;
  bool _isLoadingSubmission = false;
  String? _submissionError;
  String? _studentProfileId;
  bool _isLoadingPeerReviews = false;
  bool _hasLoadedPeerReviews = false;
  String? _peerReviewError;
  List<TaskPeerReview> _peerReviews = [];
  List<LearningSpaceGroupMembership> _peerGroupMembers = [];

  bool get _isStudentView => !widget.isTeacherView;
  bool get _hasPendingDrafts =>
      _draftContents.isNotEmpty || _savingBlockId != null;
  ContentRenderingMode get _contentRenderingMode => widget.isTeacherView
      ? ContentRenderingMode.block
      : ContentRenderingMode.continuous;

  @override
  void initState() {
    super.initState();
    _task = widget.task;
    _ownerArgs = ContentBlockOwnerArgs(ownerType: 'task', ownerId: _task.id);
    _blocksSubscription = ref.listenManual<AsyncValue<List<ContentBlock>>>(
      contentBlocksByOwnerProvider(_ownerArgs),
      (prev, next) {
        next.whenData((value) {
          if (!mounted) return;
          setState(() {
            _blocks = List<ContentBlock>.from(value)
              ..sort((a, b) => a.position.compareTo(b.position));
            if (!_isOrganizing) {
              _reorderBuffer = List<ContentBlock>.from(_blocks);
            }
          });
        });
      },
      fireImmediately: true,
    );
    if (_isStudentView) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadStudentSubmission();
      });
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
  void dispose() {
    _blocksSubscription?.close();
    _routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {
    if (_isStudentView) {
      _loadStudentSubmission();
    }
  }

  Future<void> _loadStudentSubmission() async {
    setState(() {
      _isLoadingSubmission = true;
      _submissionError = null;
    });
    try {
      final studentProfileId = (ref.read(currentUserProvider)?.id ?? '').trim();
      if (studentProfileId.isEmpty) {
        throw Exception(
          'No pudimos identificar tu perfil de estudiante para esta entrega.',
        );
      }
      _studentProfileId = studentProfileId;

      TaskSubmission? submission;
      if (_task.isGroupTask) {
        final activeMembership =
            await _resolveActiveMembership(studentProfileId);
        if (activeMembership == null) {
          if (!mounted) return;
          setState(() {
            _studentSubmission = null;
            _isLoadingSubmission = false;
          });
          return;
        }
        final useCase = ref.read(getSubmissionForGroupUseCaseProvider);
        submission = await useCase.execute(
          taskId: _task.id,
          groupId: activeMembership.groupId,
        );
      } else {
        final useCase = ref.read(getSubmissionForStudentUseCaseProvider);
        submission = await useCase.execute(
          taskId: _task.id,
          studentId: studentProfileId,
        );
      }

      if (!mounted) return;
      setState(() {
        _studentSubmission = submission;
        _isLoadingSubmission = false;
        _submissionError = null;
      });
      if (submission != null && _shouldShowPeerReviewSection(submission)) {
        _loadPeerReviewStatus(submission);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submissionError = e.toString();
        _isLoadingSubmission = false;
      });
    }
  }

  Future<LearningSpaceGroupMembership?> _resolveActiveMembership(
    String studentId,
  ) async {
    final memberships =
        await ref.read(studentMembershipsProvider(studentId).future);
    final groupsList =
        await ref.read(groupsProvider(widget.learningSpace.id).future);
    final groupsById = {for (final group in groupsList) group.id: group};
    for (final membership in memberships) {
      if (!membership.isActive) continue;
      if (groupsById.containsKey(membership.groupId)) {
        return membership;
      }
    }
    return null;
  }

  bool _shouldShowPeerReviewSection(TaskSubmission? submission) {
    if (!_isStudentView) return false;
    if (submission == null) return false;
    if (!submission.isSubmitted) return false;
    if (!_task.isGroupTask || _task.peerRatio <= 0) return false;
    return submission.groupId != null && submission.groupId!.isNotEmpty;
  }

  Future<void> _loadPeerReviewStatus(TaskSubmission submission) async {
    if (!_shouldShowPeerReviewSection(submission)) return;
    final reviewerId =
        _studentProfileId ?? (ref.read(currentUserProvider)?.id ?? '').trim();
    if (reviewerId.isEmpty || submission.groupId == null) return;
    setState(() {
      _isLoadingPeerReviews = true;
      _peerReviewError = null;
    });
    try {
      final reviewsUseCase = ref.read(
        listPeerReviewsForSubmissionUseCaseProvider,
      );
      final membershipsUseCase = ref.read(listGroupMembersUseCaseProvider);
      final reviews = await reviewsUseCase.execute(
        submissionId: submission.id,
      );
      final members = await membershipsUseCase.execute(
        groupId: submission.groupId!,
      );
      if (!mounted) return;
      setState(() {
        _peerReviews =
            reviews.where((review) => review.reviewerId == reviewerId).toList();
        _peerGroupMembers = members.where((member) => member.isActive).toList();
        _isLoadingPeerReviews = false;
        _hasLoadedPeerReviews = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _peerReviewError = e.toString();
        _isLoadingPeerReviews = false;
        _hasLoadedPeerReviews = true;
      });
    }
  }

  Future<void> _refreshBlocks() async {
    ref.invalidate(contentBlocksByOwnerProvider(_ownerArgs));
    await ref.read(contentBlocksByOwnerProvider(_ownerArgs).future);
  }

  void _toggleFab() {
    setState(() => _isFabExpanded = !_isFabExpanded);
  }

  void _collapseFab() {
    if (!_isFabExpanded) return;
    setState(() => _isFabExpanded = false);
  }

  Future<void> _handleCreateTextBlock() async {
    if (_isCreatingBlock) return;
    _collapseFab();
    if (!await _confirmDiscardDrafts(
      intentDescription: 'crear un nuevo bloque',
    )) {
      return;
    }
    setState(() => _isCreatingBlock = true);
    try {
      final useCase = ref.read(addTextBlockUseCaseProvider);
      await useCase.execute(ownerType: 'task', ownerId: _task.id);
      await _refreshBlocks();
      if (!mounted) return;
      _showToast('Bloque de texto creado.');
    } catch (e) {
      if (!mounted) return;
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo crear el bloque',
        message: 'Intenta nuevamente. Detalle: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isCreatingBlock = false);
      }
    }
  }

  Future<void> _enterOrganizeMode() async {
    if (_blocks.length < 2) {
      await _showBlockingDialog(
        'Necesitas al menos dos bloques para reorganizar el contenido de la tarea.',
      );
      return;
    }
    if (_isOrganizing) return;
    if (!await _confirmDiscardDrafts(
      intentDescription: 'organizar el contenido',
    )) {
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
    if (_isSavingOrder) return;
    setState(() {
      _isOrganizing = false;
      _reorderBuffer = List<ContentBlock>.from(_blocks);
    });
  }

  Future<void> _saveBlocksOrder() async {
    if (_isSavingOrder) return;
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
      _cancelOrganizeMode();
      return;
    }
    setState(() => _isSavingOrder = true);
    try {
      final useCase = ref.read(reorderContentBlocksUseCaseProvider);
      await useCase.execute(
        orderedBlockIds: _reorderBuffer.map((b) => b.id).toList(),
      );
      await _refreshBlocks();
      if (!mounted) return;
      setState(() {
        _isSavingOrder = false;
        _isOrganizing = false;
      });
      _showToast('Orden guardado.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingOrder = false);
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo guardar el orden',
        message: 'Intenta nuevamente. Detalle: $e',
      );
    }
  }

  void _onReorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final updated = List<ContentBlock>.from(_reorderBuffer);
    final block = updated.removeAt(oldIndex);
    updated.insert(newIndex, block);
    setState(() => _reorderBuffer = updated);
    HapticFeedback.selectionClick();
  }

  void _startEditing(ContentBlock block) {
    if (_isOrganizing) return;
    setState(() {
      _editingBlockId = block.id;
      _draftContents.putIfAbsent(block.id, () => readBlockMarkdown(block));
    });
  }

  void _cancelEditing() {
    if (_editingBlockId == null || _savingBlockId != null) return;
    setState(() {
      _draftContents.remove(_editingBlockId);
      _editingBlockId = null;
    });
  }

  Future<void> _saveBlock(ContentBlock block) async {
    final draft = _draftContents[block.id];
    if (draft == null || draft.trim() == readBlockMarkdown(block).trim()) {
      setState(() {
        _draftContents.remove(block.id);
        _editingBlockId = null;
      });
      return;
    }
    setState(() => _savingBlockId = block.id);
    try {
      final useCase = ref.read(updateBlockUseCaseProvider);
      await useCase.execute(
        blockId: block.id,
        data: _withUpdatedContent(block, draft.trim()),
      );
      await _refreshBlocks();
      if (!mounted) return;
      setState(() {
        _savingBlockId = null;
        _editingBlockId = null;
        _draftContents.remove(block.id);
      });
      _showToast('Bloque actualizado.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingBlockId = null);
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo guardar el bloque',
        message: 'Intenta nuevamente. Detalle: $e',
      );
    }
  }

  Future<void> _toggleTaskStatus() async {
    if (_isLifecycleBusy) return;
    final action = _task.isActive ? 'suspender' : 'reactivar';
    final confirm = await _showConfirmationDialog(
      title: '¿Deseas $action la tarea?',
      message:
          'Podrás revertir esta acción más tarde. No afecta las entregas existentes.',
      confirmLabel: _task.isActive ? 'SUSPENDER' : 'REACTIVAR',
    );
    if (!confirm) return;
    setState(() => _isLifecycleBusy = true);
    try {
      final useCase = ref.read(updateTaskUseCaseProvider);
      final updated = await useCase.execute(
        taskId: _task.id,
        isActive: !_task.isActive,
      );
      if (!mounted) return;
      setState(() {
        _task = updated;
        _isLifecycleBusy = false;
        _shouldRefreshParent = true;
      });
      _showToast(_task.isActive ? 'Tarea reactivada.' : 'Tarea suspendida.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLifecycleBusy = false);
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo actualizar la tarea',
        message: 'Intenta nuevamente. Detalle: $e',
      );
    }
  }

  Future<void> _deleteTask() async {
    if (_isLifecycleBusy) return;
    final confirm = await _showConfirmationDialog(
      title: 'Eliminar tarea',
      message:
          'Eliminarás el contenido y las entregas asociadas. Esta acción es definitiva.',
      confirmLabel: 'ELIMINAR',
      destructive: true,
    );
    if (!confirm) return;
    setState(() => _isLifecycleBusy = true);
    try {
      final useCase = ref.read(deleteTaskUseCaseProvider);
      await useCase.execute(_task.id);
      if (!mounted) return;
      _showToast('Tarea eliminada.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLifecycleBusy = false);
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo eliminar la tarea',
        message: 'Intenta nuevamente. Detalle: $e',
      );
    }
  }

  Future<void> _openCourseStudents() async {
    if (!await _confirmDiscardDrafts(
      intentDescription: 'ver estudiantes',
    )) {
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CourseStudentsPage(
          courseId: widget.course.id,
          courseName: widget.course.name,
        ),
      ),
    );
  }

  Future<void> _openSubmissionEditor() async {
    final allowNavigate = await _confirmDiscardDrafts(
      intentDescription: 'abrir tu entrega',
    );
    if (!allowNavigate || !mounted) return;
    final user = ref.read(currentUserProvider);
    final studentProfileId = (user?.id ?? '').trim();
    final userId = (user?.id ?? '').trim();
    if (studentProfileId.isEmpty) {
      await _showBlockingDialog('No encontramos tu perfil de estudiante.');
      return;
    }
    if (userId.isEmpty) {
      await _showBlockingDialog('No pudimos identificar tu sesión de usuario.');
      return;
    }
    late TaskSubmission ensuredSubmission;
    try {
      LearningSpaceGroupMembership? activeMembership;
      if (_task.isGroupTask) {
        final memberships =
            await ref.read(studentMembershipsProvider(studentProfileId).future);
        final groupsList =
            await ref.read(groupsProvider(widget.learningSpace.id).future);
        final groupsById = {for (final g in groupsList) g.id: g};
        for (final membership in memberships) {
          if (!membership.isActive) continue;
          if (groupsById.containsKey(membership.groupId)) {
            activeMembership = membership;
            break;
          }
        }
        if (activeMembership == null) {
          await _showBlockingDialog(
            'Necesitas pertenecer a un equipo de este espacio para entregar esta tarea grupal.',
          );
          return;
        }
        final getGroupUseCase = ref.read(getSubmissionForGroupUseCaseProvider);
        var submission = await getGroupUseCase.execute(
          taskId: _task.id,
          groupId: activeMembership.groupId,
        );
        if (submission == null) {
          final saveDraftUseCase = ref.read(saveSubmissionDraftUseCaseProvider);
          submission = await saveDraftUseCase.execute(
            taskId: _task.id,
            groupId: activeMembership.groupId,
          );
        }
        ensuredSubmission = submission;
      } else {
        final getStudentUseCase =
            ref.read(getSubmissionForStudentUseCaseProvider);
        var submission = await getStudentUseCase.execute(
          taskId: _task.id,
          studentId: studentProfileId,
        );
        if (submission == null) {
          final saveDraftUseCase = ref.read(saveSubmissionDraftUseCaseProvider);
          submission = await saveDraftUseCase.execute(
            taskId: _task.id,
            studentId: studentProfileId,
          );
        }
        ensuredSubmission = submission;
      }
      if (!mounted) return;
      if (_task.isGroupTask) {
        if (ensuredSubmission.isEditing &&
            ensuredSubmission.whoIsEditing != null &&
            ensuredSubmission.whoIsEditing != userId) {
          await _showBlockingDialog(
            'La entrega está siendo editada desde otra sesión. Intenta nuevamente en unos minutos.',
          );
          return;
        }
        try {
          if (!ensuredSubmission.isLockedByCurrent(userId)) {
            final lockUseCase =
                ref.read(updateSubmissionEditingStateUseCaseProvider);
            final locked = await lockUseCase.execute(
              submissionId: ensuredSubmission.id,
              isEditing: true,
              editorUserId: userId,
            );
            if (!mounted) return;
            if (!(locked.isEditing && locked.whoIsEditing == userId)) {
              await _showBlockingDialog(
                'No pudimos reservar la edición en este momento. Intenta nuevamente.',
              );
              return;
            }
            setState(() => _studentSubmission = locked);
          } else {
            setState(() => _studentSubmission = ensuredSubmission);
          }
        } catch (_) {
          if (!mounted) return;
          await _showBlockingDialog(
            'No pudimos preparar la edición. Verifica tu conexión e inténtalo nuevamente.',
          );
          return;
        }
      } else {
        if (ensuredSubmission.isEditing ||
            ensuredSubmission.whoIsEditing != null) {
          try {
            final editingUseCase =
                ref.read(updateSubmissionEditingStateUseCaseProvider);
            ensuredSubmission = await editingUseCase.execute(
              submissionId: ensuredSubmission.id,
              isEditing: false,
              editorUserId: null,
            );
          } catch (_) {}
        }
        setState(() => _studentSubmission = ensuredSubmission);
      }
    } catch (_) {}

    if (!mounted) return;
    final navigator = Navigator.of(context);
    final shouldRefresh = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => TaskSubmissionEditorPage(
          course: widget.course,
          task: _task,
          studentId: studentProfileId,
          initialSubmission: ensuredSubmission,
          learningSpace: widget.learningSpace,
        ),
      ),
    );
    if (shouldRefresh == true && mounted) {
      _loadStudentSubmission();
      _shouldRefreshParent = true;
    }
  }

  Future<void> _openSubmissionViewer() async {
    final allowNavigate = await _confirmDiscardDrafts(
      intentDescription: 'ver entrega',
    );
    if (!allowNavigate || !mounted) return;
    final submission = _studentSubmission;
    if (submission == null) return;
    _releaseFocus();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TaskSubmissionViewerPage(
          submission: submission,
          task: _task,
          course: widget.course,
          learningSpace: widget.learningSpace,
          isTeacherView: false,
        ),
      ),
    );
  }

  Future<void> _openPeerReviewWizard() async {
    final submission = _studentSubmission;
    if (submission == null) return;
    final reviewerId =
        _studentProfileId ?? (ref.read(currentUserProvider)?.id ?? '').trim();
    if (reviewerId.isEmpty) {
      await _showBlockingDialog(
        'No pudimos identificar tu perfil de estudiante para el peer review.',
      );
      return;
    }
    final hadChanges = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TaskPeerReviewWizardPage(
          task: _task,
          learningSpace: widget.learningSpace,
          submission: submission,
          reviewerId: reviewerId,
        ),
      ),
    );
    if (hadChanges == true && mounted) {
      _loadPeerReviewStatus(submission);
    }
  }

  void _openActionsDrawer() {
    if (!widget.isTeacherView) return;
    _collapseFab();
    _scaffoldKey.currentState?.openEndDrawer();
  }

  void _closeActionsDrawer() {
    _scaffoldKey.currentState?.closeEndDrawer();
  }

  Widget _buildActionsDrawer() {
    final width = MediaQuery.of(context).size.width * 0.85;
    return Drawer(
      width: width,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          bottomLeft: Radius.circular(24),
        ),
      ),
      child: TaskActionsDrawer(
        isTeacherView: widget.isTeacherView,
        onClose: _closeActionsDrawer,
        onCreateTextBlock: widget.isTeacherView && !_isCreatingBlock
            ? () {
                _closeActionsDrawer();
                _handleCreateTextBlock();
              }
            : null,
        onEditTask: widget.isTeacherView
            ? () async {
                _closeActionsDrawer();
                await _openEditTask();
              }
            : null,
        onOrganizeBlocks: widget.isTeacherView && !_isOrganizing
            ? () {
                _closeActionsDrawer();
                _enterOrganizeMode();
              }
            : null,
        onViewStudents: widget.isTeacherView
            ? () {
                _closeActionsDrawer();
                _openCourseStudents();
              }
            : null,
        onViewSubmissions: widget.isTeacherView
            ? () async {
                _closeActionsDrawer();
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TaskSubmissionsListPage(
                      course: widget.course,
                      learningSpace: widget.learningSpace,
                      task: _task,
                    ),
                  ),
                );
              }
            : null,
        onToggleTaskStatus: widget.isTeacherView
            ? () {
                _closeActionsDrawer();
                _toggleTaskStatus();
              }
            : null,
        onDeleteTask: widget.isTeacherView && !_task.isActive
            ? () {
                _closeActionsDrawer();
                _deleteTask();
              }
            : null,
        canOrganize: _blocks.length >= 2,
        isOrganizing: _isOrganizing || _isSavingOrder,
        isTaskActive: _task.isActive,
        isLifecycleBusy: _isLifecycleBusy,
      ),
    );
  }

  Future<void> _openEditTask() async {
    final updatedTask = await Navigator.of(context).push<Task>(
      MaterialPageRoute(
        builder: (_) => LearningSpaceTaskCreatePage(
          learningSpaceId: widget.learningSpace.id,
          learningSpaceName: widget.learningSpace.name,
          courseName: widget.course.name,
          weightingMode: widget.learningSpace.weightingMode,
          editingTask: _task,
        ),
      ),
    );
    if (!mounted) return;
    if (updatedTask != null) {
      setState(() {
        _task = updatedTask;
        _shouldRefreshParent = true;
      });
    }
  }

  Future<bool> _confirmDiscardDrafts({
    String? intentDescription,
  }) async {
    if (!_hasPendingDrafts) return true;
    _releaseFocus();
    final actionLabel = intentDescription ?? 'continuar';
    final result = await showAppConfirmDialog(
      context,
      title: 'Cambios sin guardar',
      message: 'Tienes ediciones pendientes en tus bloques. Si continúas para '
          '$actionLabel se perderán. ¿Deseas descartarlas?',
      confirmLabel: 'Descartar y continuar',
      cancelLabel: 'Seguir editando',
      destructive: true,
    );
    if (result == true && mounted) {
      setState(() {
        _draftContents.clear();
        _editingBlockId = null;
        _savingBlockId = null;
      });
      return true;
    }
    return result;
  }

  Future<void> _handleBackNavigation() async {
    final navigator = Navigator.of(context);
    final canLeave = await _confirmDiscardDrafts(
      intentDescription: 'salir de la tarea',
    );
    if (!canLeave || !mounted) return;
    navigator.pop(_shouldRefreshParent);
  }

  void _showToast(String message) {
    AppNotifications.showSuccessToast(context, message);
  }

  Future<void> _showBlockingDialog(String message) async {
    await AppNotifications.showFailureDialog(
      context,
      title: 'Acción no disponible',
      message: message,
    );
  }

  void _releaseFocus() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<bool> _showConfirmationDialog({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    return showAppConfirmDialog(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: 'Cancelar',
      destructive: destructive,
    );
  }

  Map<String, dynamic> _withUpdatedContent(ContentBlock block, String text) {
    return {'markdown': text};
  }

  @override
  Widget build(BuildContext context) {
    final blocksAsync = ref.watch(contentBlocksByOwnerProvider(_ownerArgs));
    final bottomPadding = _isOrganizing ? 140.0 : 32.0;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBackNavigation();
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        floatingActionButton: _buildFab(),
        floatingActionButtonLocation: _isOrganizing
            ? FloatingActionButtonLocation.centerFloat
            : FloatingActionButtonLocation.endFloat,
        endDrawer: widget.isTeacherView ? _buildActionsDrawer() : null,
        bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              await _refreshBlocks();
              if (_isStudentView && !_task.isGroupTask) {
                await _loadStudentSubmission();
              }
            },
            color: AppTheme.goldAccent,
            displacement: 24,
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPadding),
              children: [
                _TaskHeroCard(
                  courseName: widget.course.name,
                  learningSpaceName: widget.learningSpace.name,
                  task: _task,
                  onBack: () {
                    _handleBackNavigation();
                  },
                  showMenuButton: widget.isTeacherView,
                  onMenuTap: widget.isTeacherView ? _openActionsDrawer : null,
                  isTeacherView: widget.isTeacherView,
                ),
                if (_isStudentView) ...[
                  const SizedBox(height: 16),
                  _buildSubmissionSummary(),
                  if (_shouldShowPeerReviewSection(_studentSubmission)) ...[
                    const SizedBox(height: 16),
                    _buildPeerReviewSection(),
                  ],
                ],
                const SizedBox(height: 24),
                _buildBlocksSection(blocksAsync),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubmissionSummary() {
    if (_isLoadingSubmission) {
      return const _SubmissionSummaryLoading();
    }
    if (_submissionError != null) {
      return _SubmissionSummaryError(
        message:
            'No pudimos cargar el estado de tu entrega. ${_submissionError!}',
        onRetry: _loadStudentSubmission,
      );
    }

    final submission = _studentSubmission;
    final isGroupTask = _task.isGroupTask;
    final isExpired = _task.isExpired;
    final isSubmitted = submission?.isSubmitted ?? false;
    final theme = Theme.of(context);
    final dueLabel = _task.dueDate != null
        ? _formatDateLabel(_task.dueDate!)
        : 'Sin fecha límite';

    IconData heroIcon;
    Color accentColor;
    String title;
    String subtitle;

    if (isSubmitted) {
      heroIcon = Icons.check_circle_rounded;
      accentColor = AppTheme.successGreen;
      final submittedAt = submission!.submittedAt;
      title = 'Entrega enviada';
      subtitle = submittedAt == null
          ? 'Tu entrega está registrada y lista para calificación.'
          : 'Enviada el ${_formatDateLabel(submittedAt)}. Puedes consultarla cuando desees.';
    } else if (isExpired) {
      heroIcon = Icons.event_busy_rounded;
      accentColor = theme.colorScheme.error;
      title = 'Tarea vencida';
      subtitle =
          'La fecha límite fue el $dueLabel. Los botones de entrega permanecen deshabilitados.';
    } else if (submission == null) {
      heroIcon = Icons.pending_actions_rounded;
      accentColor = theme.colorScheme.primary;
      title = 'Entrega pendiente';
      subtitle = isGroupTask
          ? 'Nadie de tu equipo ha iniciado el borrador. Usa “ENTREGAR TAREA” para crear uno compartido.'
          : 'Todavía no iniciaste tu borrador. Presiona “ENTREGAR TAREA” para comenzar.';
    } else {
      heroIcon = Icons.edit_document;
      accentColor = AppTheme.goldAccent;
      title = 'Borrador en curso';
      subtitle = isGroupTask
          ? 'Tu equipo tiene un borrador compartido. Solo una persona puede editar a la vez.'
          : 'Puedes continuar editando y enviar la entrega cuando estés listo.';
    }

    final currentUserId = ref.watch(currentUserProvider)?.id;
    Widget? lockWarning;
    if (submission != null &&
        !submission.isSubmitted &&
        submission.isEditing &&
        submission.whoIsEditing != null &&
        submission.whoIsEditing!.isNotEmpty &&
        submission.whoIsEditing != currentUserId) {
      lockWarning = const _SummaryLockInfo(
        message:
            'Otro integrante está editando la entrega en este momento. Espera a que libere el turno para continuar.',
      );
    }

    final note = isGroupTask
        ? 'Los borradores y la entrega final se comparten con todos los integrantes de tu equipo asignado.'
        : null;

    return _SubmissionSummaryCard(
      icon: heroIcon,
      accentColor: accentColor,
      title: title,
      subtitle: subtitle,
      note: note,
      lockWarning: lockWarning,
    );
  }

  Widget _buildPeerReviewSection() {
    final submission = _studentSubmission;
    if (!_shouldShowPeerReviewSection(submission)) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final reviewerId =
        _studentProfileId ?? (ref.read(currentUserProvider)?.id ?? '').trim();
    final teammates = _peerGroupMembers
        .where((member) => member.studentId != reviewerId)
        .toList();
    final completedIds = _peerReviews.map((r) => r.targetStudentId).toSet();
    final completedCount = completedIds.length;
    final totalCount = teammates.length;
    final pendingCount = totalCount - completedCount;
    final ratio = totalCount > 0
        ? (completedCount / totalCount).clamp(0.0, 1.0).toDouble()
        : 0.0;

    Widget buildCardBody() {
      if (_isLoadingPeerReviews && !_hasLoadedPeerReviews) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (_peerReviewError != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'No pudimos cargar tu progreso de calificaciones a tus compañeros.',
              style: theme.textTheme.bodyMedium?.copyWith(color: cs.error),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                final currentSubmission = _studentSubmission;
                if (currentSubmission != null) {
                  _loadPeerReviewStatus(currentSubmission);
                }
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('REINTENTAR'),
            ),
          ],
        );
      }
      if (totalCount == 0) {
        return Text(
          'No encontramos compañeros activos para calificar.',
          style: theme.textTheme.bodyMedium,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            pendingCount <= 0
                ? 'Terminaste de calificar a todos tus compañeros. ¡Bien hecho!'
                : 'Has calificado a $completedCount compañeros y te faltan $totalCount compañeros por calificar, calíficalos pronto.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: cs.primary.withValues(alpha: 0.15),
            color: pendingCount <= 0 ? AppTheme.successGreen : cs.primary,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: teammates.map((member) {
              final isDone = completedIds.contains(member.studentId);
              final color = isDone
                  ? AppTheme.successGreen
                  : cs.primary.withValues(alpha: 0.8);
              final icon =
                  isDone ? Icons.check_circle_rounded : Icons.pending_rounded;
              final label = isDone ? 'Completado' : 'Pendiente';
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 6),
                    Text(
                      '${member.studentId} · $label',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.primary.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Evaluaciones en equipo',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Esta tarea asigna ${_task.peerRatio.toStringAsFixed(0)}% de la nota a las evaluaciones por pares. Califica a cada uno de tus compañeros para recibir tu evaluación correspondiente.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.onSurface.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 16),
          buildCardBody(),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _isLoadingPeerReviews && !_hasLoadedPeerReviews
                ? null
                : _openPeerReviewWizard,
            icon: const Icon(Icons.rate_review_rounded),
            label: Text(
              pendingCount <= 0 ? 'VER REVISIONES' : 'EVALÚA A TUS COMPAÑEROS',
            ),
          ),
          if (_isLoadingPeerReviews && _hasLoadedPeerReviews) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(minHeight: 4),
          ],
        ],
      ),
    );
  }

  String _formatDateLabel(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }

  Widget _buildBlocksSection(AsyncValue<List<ContentBlock>> asyncBlocks) {
    final subtitle = widget.isTeacherView
        ? 'Crea, edita y reorganiza los bloques desde el menú (☰).'
        : 'Explora el contenido publicado por tu docente para esta tarea.';

    if (asyncBlocks.isLoading) {
      return SectionCard(
        title: 'Contenido de la tarea',
        subtitle: subtitle,
        count: _blocks.isEmpty ? null : _blocks.length,
        countSuffix: 'bloques',
        leadingIcon: Icons.view_agenda_rounded,
        child: const _SectionLoader(label: 'Cargando bloques…'),
      );
    }

    if (asyncBlocks.hasError) {
      return SectionCard(
        title: 'Contenido de la tarea',
        subtitle: subtitle,
        count: _blocks.isEmpty ? null : _blocks.length,
        countSuffix: 'bloques',
        leadingIcon: Icons.view_agenda_rounded,
        child: _SectionError(
          message: 'No pudimos cargar el contenido.',
          onRetry: _refreshBlocks,
        ),
      );
    }

    if (_blocks.isEmpty) {
      final hint = widget.isTeacherView
          ? 'Usa “Crear bloque de texto” para compartir instrucciones o material.'
          : 'El docente aún no publica contenido para esta tarea.';
      return SectionCard(
        title: 'Contenido de la tarea',
        subtitle: subtitle,
        count: 0,
        countSuffix: 'bloques',
        leadingIcon: Icons.view_agenda_rounded,
        child: EmptyContentBanner(message: hint),
      );
    }

    if (_contentRenderingMode == ContentRenderingMode.continuous) {
      return SectionCard(
        title: 'Contenido de la tarea',
        subtitle: subtitle,
        count: _blocks.length,
        countSuffix: 'bloques',
        leadingIcon: Icons.view_agenda_rounded,
        child: ContentBlockContinuousCard(
          blocks: _blocks,
          showPositionBadge: false,
          showTypeChip: false,
        ),
      );
    }

    final contentList = _isOrganizing
        ? _buildReorderableBlocks()
        : Column(
            children: [
              for (var i = 0; i < _blocks.length; i++)
                Builder(
                  builder: (context) {
                    final block = _blocks[i];
                    final savedText = readBlockMarkdown(block);
                    final draftText = _draftContents[block.id] ?? savedText;
                    final isEditing = _editingBlockId == block.id;
                    final hasDraft = _draftContents.containsKey(block.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: ContentBlockTile(
                        block: block,
                        displayPosition: i + 1,
                        isEditing: isEditing,
                        displayText: savedText,
                        draftText: draftText,
                        hasDraft: hasDraft,
                        onEdit: widget.isTeacherView
                            ? () => _startEditing(block)
                            : null,
                        onChanged: (value) {
                          setState(() {
                            if (value.trim() == savedText.trim()) {
                              _draftContents.remove(block.id);
                            } else {
                              _draftContents[block.id] = value;
                            }
                          });
                        },
                        onCancel: _cancelEditing,
                        onSave: (_) => _saveBlock(block),
                        isSaving: _savingBlockId == block.id,
                      ),
                    );
                  },
                ),
            ],
          );

    return SectionCard(
      title: 'Contenido de la tarea',
      subtitle: subtitle,
      count: _reorderBuffer.length,
      countSuffix: 'bloques',
      leadingIcon: Icons.view_agenda_rounded,
      child: Column(
        children: [
          if (_isOrganizing) ...[
            ContentBlockReorderHint(
              isSaving: _isSavingOrder,
              idleLabel:
                  'Arrastra los bloques para definir el orden en que verán la tarea.',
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
      onReorder: _onReorder,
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
        final text = readBlockMarkdown(block);
        return Padding(
          key: ValueKey(block.id),
          padding: const EdgeInsets.only(bottom: 14),
          child: ContentBlockTile(
            block: block,
            displayPosition: index + 1,
            dragHandle: ContentBlockDragHandle(index: index),
            isEditing: false,
            displayText: text,
            draftText: text,
            hasDraft: false,
            onEdit: null,
            onChanged: (_) {},
            onCancel: () {},
            onSave: (_) {},
            isSaving: false,
          ),
        );
      },
    );
  }

  Widget? _buildFab() {
    if (_isOrganizing) {
      final bottomInset = MediaQuery.of(context).viewPadding.bottom;
      final errorColor = Theme.of(context).colorScheme.error;
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset),
        child: Row(
          children: [
            FloatingActionButton.small(
              heroTag: 'task-cancel-reorder',
              backgroundColor: errorColor,
              foregroundColor: Theme.of(context).colorScheme.onError,
              onPressed: _isSavingOrder ? null : _cancelOrganizeMode,
              child: const Icon(Icons.close_rounded),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FloatingActionButton.extended(
                heroTag: 'task-save-reorder',
                onPressed: _isSavingOrder ? null : _saveBlocksOrder,
                backgroundColor: AppTheme.goldAccent,
                foregroundColor: AppTheme.premiumBlack,
                icon: _isSavingOrder
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(_isSavingOrder ? 'GUARDANDO…' : 'GUARDAR ORDEN'),
              ),
            ),
          ],
        ),
      );
    }

    if (widget.isTeacherView) {
      return ExpandableActionsFab(
        isExpanded: _isFabExpanded,
        onToggle: _toggleFab,
        primaryLabel: 'CREAR CONTENIDO',
        mainHeroTag: 'task-content-actions-fab',
        actions: [
          FabActionConfig(
            heroTag: 'task-create-text-block',
            label: _isCreatingBlock ? 'CREANDO…' : 'CREAR TEXTO',
            icon: Icons.text_fields_rounded,
            onTap: _isCreatingBlock ? null : _handleCreateTextBlock,
            enabled: !_isCreatingBlock,
          ),
        ],
      );
    }

    return FloatingActionButton.extended(
      heroTag: 'task-submit-fab',
      onPressed: _deriveStudentFabOnPressed(),
      backgroundColor: _deriveStudentFabColor(),
      foregroundColor: AppTheme.premiumBlack,
      icon: _deriveStudentFabIcon(),
      label: Text(_deriveStudentFabLabel()),
    );
  }

  VoidCallback? _deriveStudentFabOnPressed() {
    if (!_isStudentView) return null;
    if (!_task.isActive || _task.isExpired) {
      if (_studentSubmission != null && _studentSubmission!.isSubmitted) {
        return _openSubmissionViewer;
      }
      return null;
    }
    if (_studentSubmission != null && _studentSubmission!.isSubmitted) {
      return _openSubmissionViewer;
    }
    return _openSubmissionEditor;
  }

  String _deriveStudentFabLabel() {
    if (!_isStudentView) return 'ACCIONES';
    final s = _studentSubmission;
    if (s == null) return 'ENTREGAR TAREA';
    if (s.isSubmitted) return 'VER ENTREGA';
    return 'CONTINUAR ENTREGA';
  }

  Widget _deriveStudentFabIcon() {
    final s = _studentSubmission;
    if (s == null) return const Icon(Icons.assignment_turned_in_rounded);
    if (s.isSubmitted) return const Icon(Icons.visibility_rounded);
    return const Icon(Icons.edit_document);
  }

  Color _deriveStudentFabColor() {
    if (!_isStudentView) return AppTheme.goldAccent;
    if (!_task.isActive || _task.isExpired) {
      if (_studentSubmission != null && _studentSubmission!.isSubmitted) {
        return AppTheme.goldAccent;
      }
      return Theme.of(context).disabledColor;
    }
    return AppTheme.goldAccent;
  }
}

class _TaskHeroCard extends StatelessWidget {
  final String courseName;
  final String learningSpaceName;
  final Task task;
  final VoidCallback onBack;
  final bool showMenuButton;
  final VoidCallback? onMenuTap;
  final bool isTeacherView;

  const _TaskHeroCard({
    required this.courseName,
    required this.learningSpaceName,
    required this.task,
    required this.onBack,
    this.showMenuButton = true,
    this.onMenuTap,
    required this.isTeacherView,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dueDateText =
        task.dueDate != null ? _formatDate(task.dueDate!) : 'Sin fecha límite';
    final weightLabel = task.weight % 1 == 0
        ? task.weight.toStringAsFixed(0)
        : task.weight.toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _HeroActionButton(
                icon: Icons.arrow_back_ios_new_rounded,
                tooltip: 'Volver',
                onTap: onBack,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      courseName,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color:
                                colorScheme.onSurface.withValues(alpha: 0.65),
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      task.title,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      learningSpaceName,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (showMenuButton)
                _HeroActionButton(
                  icon: Icons.menu_rounded,
                  tooltip: 'Acciones de la tarea',
                  onTap: onMenuTap ?? () {},
                ),
            ],
          ),
          const SizedBox(height: 18),
          _InfoGrid(
            children: [
              _InfoPill(
                label: 'Fecha límite',
                value: dueDateText,
                icon: Icons.event_rounded,
              ),
              _InfoPill(
                label: 'Ponderación',
                value: '$weightLabel%',
                icon: Icons.percent_rounded,
              ),
              if (task.isGroupTask)
                const _InfoPill(
                  label: 'Tipo',
                  value: 'Grupal',
                  icon: Icons.groups_rounded,
                )
              else
                const _InfoPill(
                  label: 'Tipo',
                  value: 'Individual',
                  icon: Icons.person_rounded,
                ),
            ],
          ),
          const SizedBox(height: 16),
          _StatusBanner(isTeacherView: isTeacherView, task: task),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

class _HeroActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeroActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.primary.withValues(alpha: 0.08),
      shape: const CircleBorder(),
      child: IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        onPressed: onTap,
      ),
    );
  }
}

class _InfoGrid extends StatelessWidget {
  final List<Widget> children;

  const _InfoGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      final second = i + 1 < children.length ? children[i + 1] : null;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: children[i]),
            if (second != null) ...[
              const SizedBox(width: 12),
              Expanded(child: second),
            ],
          ],
        ),
      );
      if (i + 2 < children.length) {
        rows.add(const SizedBox(height: 12));
      }
    }
    return Column(children: rows);
  }
}

class _InfoPill extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _InfoPill({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: colorScheme.primary.withValues(alpha: 0.08),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: colorScheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final bool isTeacherView;
  final Task task;

  const _StatusBanner({
    required this.isTeacherView,
    required this.task,
  });

  @override
  Widget build(BuildContext context) {
    if (task.isActive && !task.isExpired) {
      return const SizedBox.shrink();
    }
    final colorScheme = Theme.of(context).colorScheme;
    final gradient = task.isExpired
        ? [Colors.red.shade700, Colors.red.shade400]
        : [Colors.orange.shade700, Colors.orange.shade400];
    final message = task.isExpired
        ? (isTeacherView
            ? 'Esta tarea venció el ${_formatDate(task.dueDate!)}. Los estudiantes no pueden enviar nuevas entregas.'
            : 'Esta tarea venció el ${_formatDate(task.dueDate!)}.')
        : (isTeacherView
            ? 'Esta tarea está suspendida. Reactívala para que tus estudiantes puedan entregar.'
            : 'Tu docente suspendió esta tarea temporalmente.');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(colors: gradient),
      ),
      child: Row(
        children: [
          Icon(
            task.isExpired ? Icons.event_busy : Icons.pause_circle_outline,
            color: colorScheme.onPrimary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onPrimary,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

class _SubmissionSummaryCard extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final String? note;
  final Widget? lockWarning;

  const _SubmissionSummaryCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    this.note,
    this.lockWarning,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accentColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accentColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (note != null) ...[
            const SizedBox(height: 12),
            Text(
              note!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
          if (lockWarning != null) ...[
            const SizedBox(height: 12),
            lockWarning!,
          ],
        ],
      ),
    );
  }
}

class _SummaryLockInfo extends StatelessWidget {
  final String message;

  const _SummaryLockInfo({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_clock_rounded, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.75),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubmissionSummaryError extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _SubmissionSummaryError({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: colorScheme.error.withValues(alpha: 0.08),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                onRetry();
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('REINTENTAR'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubmissionSummaryLoading extends StatelessWidget {
  const _SubmissionSummaryLoading();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: colorScheme.surface,
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Preparando el estado de tu entrega…',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLoader extends StatelessWidget {
  final String label;

  const _SectionLoader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  final String message;
  final Future<void> Function()? onRetry;

  const _SectionError({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.error,
                ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('INTENTAR DE NUEVO'),
            ),
          ],
        ],
      ),
    );
  }
}
