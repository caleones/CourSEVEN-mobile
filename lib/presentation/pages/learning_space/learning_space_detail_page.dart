import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/navigation_observer.dart';
import '../../../domain/models/course.dart';
import '../../../domain/models/learning_space.dart';
import '../../../domain/models/lesson.dart';
import '../../../domain/models/task.dart';
import '../../../domain/use_cases/learning_space/reorder_learning_space_content_use_case.dart';
import '../../providers/lesson/lesson_provider.dart';
import '../../providers/learning_space/learning_space_provider.dart';
import '../../providers/task/task_provider.dart';
import '../../providers/auth/auth_provider.dart';
import '../../providers/group/group_provider.dart';
import '../../providers/membership/membership_provider.dart';
import '../../widgets/learning_space/learning_space_actions_drawer.dart';
import '../../widgets/bottom_navigation_dock.dart';
import '../../theme/app_theme.dart';
import '../../widgets/dialogs/app_dialogs.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../course/course_students_page.dart';
import '../lesson/lesson_detail_page.dart';
import '../task/task_detail_page.dart';
import 'learning_space_edit_page.dart';
import 'learning_space_lesson_create_page.dart';
import 'learning_space_group_create_page.dart';
import 'learning_space_groups_page.dart';
import 'learning_space_task_create_page.dart';

import '../common/common.dart';

import '../../widgets/common/common.dart';

import '../../utils/weighting_utils.dart';

class LearningSpaceDetailPage extends ConsumerStatefulWidget {
  final Course course;
  final LearningSpace initialSpace;
  final bool isTeacherView;

  const LearningSpaceDetailPage({
    super.key,
    required this.course,
    required this.initialSpace,
    required this.isTeacherView,
  });

  @override
  ConsumerState<LearningSpaceDetailPage> createState() =>
      _LearningSpaceDetailPageState();
}

class _LearningSpaceDetailPageState
    extends ConsumerState<LearningSpaceDetailPage> with RouteAware {
  final RouteObserver<PageRoute<dynamic>> _routeObserver = routeObserver;

  ProviderSubscription<AsyncValue<List<Lesson>>>? _lessonsSub;
  ProviderSubscription<AsyncValue<List<Task>>>? _tasksSub;

  late LearningSpace _space;
  bool _isOrganizingContent = false;
  bool _isSavingOrder = false;
  bool _isWeightEditMode = false;
  bool _isSavingWeights = false;
  bool _isLifecycleActionInFlight = false;
  bool _isFabExpanded = false;
  List<_LearningSpaceItemModel> _latestItems = const [];
  List<_LearningSpaceItemModel> _reorderBuffer = const [];
  List<Task> _currentTasks = const [];
  Map<String, TextEditingController> _taskWeightControllers = {};

  @override
  void initState() {
    super.initState();
    _space = widget.initialSpace;

    _lessonsSub = ref.listenManual<AsyncValue<List<Lesson>>>(
      lessonsProvider(_space.id),
      (_, __) => _syncItems(),
      fireImmediately: true,
    );

    _tasksSub = ref.listenManual<AsyncValue<List<Task>>>(
      tasksProvider(_space.id),
      (_, __) => _syncItems(),
      fireImmediately: true,
    );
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
    _lessonsSub?.close();
    _tasksSub?.close();
    _disposeWeightControllers();
    _routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPush() {
    _collapseFab(expandSilently: true);
  }

  @override
  void didPopNext() {
    _collapseFab(expandSilently: false);
  }

  @override
  void didPushNext() {
    _collapseFab(expandSilently: true);
  }

  Future<void> _refreshContent() async {
    await Future.wait([
      ref.refresh(lessonsProvider(_space.id).future),
      ref.refresh(tasksProvider(_space.id).future),
    ]);
  }

  void _toggleFabExpansion() {
    setState(() => _isFabExpanded = !_isFabExpanded);
  }

  void _syncItems() {
    if (!mounted) return;

    final lessons =
        ref.read(lessonsProvider(_space.id)).valueOrNull ?? const <Lesson>[];
    final tasks =
        ref.read(tasksProvider(_space.id)).valueOrNull ?? const <Task>[];

    final combined = _buildItemModels(lessons, tasks);

    setState(() {
      _latestItems = combined;

      if (!_isOrganizingContent) {
        _reorderBuffer = List<_LearningSpaceItemModel>.from(combined);
      }

      _currentTasks = tasks;
    });
  }

  void _collapseFab({bool expandSilently = false}) {
    if (!_isFabExpanded) return;
    if (expandSilently) {
      _isFabExpanded = false;
    } else {
      setState(() => _isFabExpanded = false);
    }
  }

  Future<void> _handleFabAction(Future<void> Function() action) async {
    _collapseFab();
    await action();
  }

  void _enterOrganizeMode() {
    if (_latestItems.length < 2) {
      _showBlockingDialog(
        'Necesitas al menos dos elementos para reorganizar este espacio.',
      );
      return;
    }
    if (_isWeightEditMode) {
      _cancelWeightEditMode();
    }
    setState(() {
      _isOrganizingContent = true;
      _reorderBuffer = List<_LearningSpaceItemModel>.from(_latestItems);
    });
  }

  void _handleLocalReorder(int oldIndex, int newIndex) {
    if (!_isOrganizingContent) return;
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final item = _reorderBuffer.removeAt(oldIndex);
      _reorderBuffer.insert(newIndex, item);
    });
  }

  void _cancelOrganizeMode() {
    if (!_isOrganizingContent) return;
    setState(() {
      _isOrganizingContent = false;
      _reorderBuffer = List<_LearningSpaceItemModel>.from(_latestItems);
    });
  }

  Future<void> _saveContentOrder() async {
    if (!_isOrganizingContent || _isSavingOrder) return;
    setState(() => _isSavingOrder = true);
    try {
      final useCase = ref.read(reorderLearningSpaceContentUseCaseProvider);
      final payload = _reorderBuffer
          .map(
            (item) => LearningSpaceContentOrder(
              id: item.id,
              type: item.type == _LearningSpaceItemType.lesson
                  ? LearningSpaceContentType.lesson
                  : LearningSpaceContentType.task,
            ),
          )
          .toList();
      await useCase.execute(payload);
      await _refreshContent();
      if (!mounted) return;
      setState(() {
        _isOrganizingContent = false;
      });
      _showSuccessToast('El orden del espacio se actualizó.');
    } catch (e) {
      if (mounted) {
        await AppNotifications.showFailureDialog(
          context,
          title: 'No se pudo guardar el orden',
          message: 'Intenta nuevamente en unos segundos. Detalle: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingOrder = false);
      }
    }
  }

  void _enterWeightEditMode() {
    if (_currentTasks.length < 2) {
      _showBlockingDialog(
        'Necesitas al menos dos tareas evaluables para asignar ponderaciones.',
      );
      return;
    }
    if (_isOrganizingContent) {
      _cancelOrganizeMode();
    }
    _initWeightControllers();
    setState(() {
      _isWeightEditMode = true;
    });
  }

  void _cancelWeightEditMode() {
    if (!_isWeightEditMode) return;
    _disposeWeightControllers();
    setState(() {
      _isWeightEditMode = false;
    });
  }

  void _initWeightControllers() {
    _disposeWeightControllers();
    final controllers = <String, TextEditingController>{};
    for (final task in _currentTasks) {
      controllers[task.id] = TextEditingController(
        text: WeightingUtils.format(task.weight),
      );
    }
    _taskWeightControllers = controllers;
  }

  void _disposeWeightControllers() {
    for (final controller in _taskWeightControllers.values) {
      controller.dispose();
    }
    _taskWeightControllers = {};
  }

  double get _editedWeightsSum =>
      WeightingUtils.sumControllers(_taskWeightControllers);

  bool get _hasValidWeightSum =>
      WeightingUtils.hasValidSum(_taskWeightControllers);

  Future<void> _saveWeightAssignments() async {
    if (!_isWeightEditMode || _isSavingWeights) return;
    if (_taskWeightControllers.isEmpty) {
      _showBlockingDialog('No hay ponderaciones para actualizar.');
      return;
    }
    if (!_hasValidWeightSum) {
      _showBlockingDialog(
        'Las ponderaciones deben sumar exactamente 100%. Revisa los valores.',
      );
      return;
    }
    setState(() => _isSavingWeights = true);
    try {
      const tolerance = 0.01;
      final updateTaskUseCase = ref.read(updateTaskWeightUseCaseProvider);
      final updateSpaceUseCase = ref.read(updateLearningSpaceUseCaseProvider);
      final updates = <Future>[];
      for (final task in _currentTasks) {
        final controller = _taskWeightControllers[task.id];
        if (controller == null) continue;
        final targetWeight = WeightingUtils.parse(controller.text);
        if ((task.weight - targetWeight).abs() <= tolerance) {
          continue;
        }
        updates.add(updateTaskUseCase.execute(
          taskId: task.id,
          newWeight: targetWeight,
        ));
      }
      if (updates.isNotEmpty) {
        await Future.wait(updates);
      }

      if (_space.weightingMode != 'manual') {
        final updatedSpace = await updateSpaceUseCase.execute(
          learningSpaceId: _space.id,
          weightingMode: 'manual',
        );
        if (mounted) {
          setState(() => _space = updatedSpace);
        }
      }

      await _refreshContent();
      if (!mounted) return;
      _cancelWeightEditMode();
      _showSuccessToast('Ponderaciones del espacio actualizadas.');
    } catch (e) {
      if (mounted) {
        await AppNotifications.showFailureDialog(
          context,
          title: 'No se pudo guardar',
          message: 'Intenta nuevamente en unos segundos. Detalle: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingWeights = false);
      }
    }
  }

  Future<void> _showBlockingDialog(String message) {
    return AppNotifications.showFailureDialog(
      context,
      title: 'Acción no disponible',
      message: message,
    );
  }

  void _showSuccessToast(String message) {
    AppNotifications.showSuccessToast(context, message);
  }

  Future<bool> _confirmSpaceLifecycleChange({
    required String title,
    required String message,
    required String confirmLabel,
    bool preferCancel = false,
    bool destructiveConfirm = false,
  }) async {
    final actions = <AppDialogAction<bool>>[
      AppDialogAction<bool>(
        label: 'Cancelar',
        value: false,
        isPrimary: preferCancel,
      ),
      AppDialogAction<bool>(
        label: confirmLabel,
        value: true,
        isPrimary: true,
        destructive: destructiveConfirm,
      ),
    ];

    final result = await showAppDialog<bool>(
      context: context,
      title: title,
      message: message,
      actions: actions,
    );
    return result ?? false;
  }

  Future<void> _handleLearningSpaceStatusToggle() async {
    if (_isLifecycleActionInFlight) return;
    final targetActive = !_space.isActive;
    final confirmed = await _confirmSpaceLifecycleChange(
      title: targetActive ? 'Reactivar espacio' : 'Suspender espacio',
      message: targetActive
          ? 'El espacio volverá a mostrarse dentro del curso.'
          : 'Mientras esté suspendido nadie podrá acceder a sus lecciones.',
      confirmLabel: targetActive ? 'Reactivar' : 'Suspender',
      preferCancel: !targetActive,
      destructiveConfirm: !targetActive,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isLifecycleActionInFlight = true);
    try {
      final updateUseCase = ref.read(updateLearningSpaceUseCaseProvider);
      final updated = await updateUseCase.execute(
        learningSpaceId: _space.id,
        isActive: targetActive,
      );
      if (!mounted) return;
      setState(() => _space = updated);
      _showSuccessToast(
        targetActive
            ? 'El espacio está visible nuevamente.'
            : 'Suspendiste temporalmente este espacio.',
      );
    } catch (e) {
      if (mounted) {
        await AppNotifications.showFailureDialog(
          context,
          title: 'No pudimos actualizar el espacio',
          message: e.toString(),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLifecycleActionInFlight = false);
      }
    }
  }

  void _showActionsPanel() {
    final canOrganize = _latestItems.length >= 2 && !_isWeightEditMode;

    final canAssignWeights = _currentTasks.length >= 2 && !_isOrganizingContent;

    AppActionsPanel.show(
      context: context,
      widthFactor: 0.85,
      barrierLabel: 'Acciones del espacio',
      child: LearningSpaceActionsDrawer(
        isTeacherView: widget.isTeacherView,
        onClose: () => Navigator.of(context).pop(),
        organizeEnabled: canOrganize,
        assignWeightsEnabled: canAssignWeights,
        isOrganizing: _isOrganizingContent || _isSavingOrder,
        isAssigningWeights: _isWeightEditMode || _isSavingWeights,
        isSpaceActive: _space.isActive,
        isLifecycleBusy: _isLifecycleActionInFlight,
        onCreateTask: widget.isTeacherView
            ? () async {
                Navigator.of(context).pop();
                await _handleFabAction(_openCreateTask);
              }
            : null,
        onCreateLesson: widget.isTeacherView
            ? () async {
                Navigator.of(context).pop();
                await _handleFabAction(_openCreateLesson);
              }
            : null,
        onCreateGroup: widget.isTeacherView
            ? () async {
                Navigator.of(context).pop();
                await _openCreateGroup();
              }
            : null,
        onEditLearningSpace: widget.isTeacherView
            ? () async {
                Navigator.of(context).pop();
                await _openEditSpace();
              }
            : null,
        onOrganizeContent: widget.isTeacherView
            ? () {
                Navigator.of(context).pop();
                _enterOrganizeMode();
              }
            : null,
        onAssignWeights: widget.isTeacherView
            ? () {
                Navigator.of(context).pop();
                _enterWeightEditMode();
              }
            : null,
        onViewStudents: () async {
          Navigator.of(context).pop();
          await _openStudentsList();
        },
        onViewGroups: () async {
          Navigator.of(context).pop();
          await _openGroupsList();
        },
        onToggleSpaceStatus: widget.isTeacherView
            ? () {
                Navigator.of(context).pop();
                _handleLearningSpaceStatusToggle();
              }
            : null,
      ),
    );
  }

  Future<void> _openEditSpace() async {
    final updated = await Navigator.of(context).push<LearningSpace>(
      MaterialPageRoute(
        builder: (_) => LearningSpaceEditPage(
          space: _space,
          courseName: widget.course.name,
        ),
      ),
    );
    if (updated != null) {
      setState(() => _space = updated);
    }
  }

  Future<void> _openCreateGroup() async {
    final created = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LearningSpaceGroupCreatePage(
          learningSpaceId: _space.id,
          learningSpaceName: _space.name,
          courseName: widget.course.name,
        ),
      ),
    );
    if (created != null) {
      await _refreshContent();
    }
  }

  Future<void> _openStudentsList() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CourseStudentsPage(
          courseId: widget.course.id,
          courseName: widget.course.name,
        ),
      ),
    );
  }

  Future<void> _openGroupsList() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LearningSpaceGroupsPage(
          learningSpaceId: _space.id,
          learningSpaceName: _space.name,
          courseName: widget.course.name,
          courseId: widget.course.id,
          isTeacherView: widget.isTeacherView,
        ),
      ),
    );
  }

  Future<void> _openCreateLesson() async {
    final lesson = await Navigator.of(context).push<Lesson>(
      MaterialPageRoute(
        builder: (_) => LearningSpaceLessonCreatePage(
          learningSpaceId: _space.id,
          learningSpaceName: _space.name,
          courseName: widget.course.name,
        ),
      ),
    );
    if (lesson != null) {
      await _refreshContent();
    }
  }

  Future<void> _openCreateTask() async {
    final task = await Navigator.of(context).push<Task>(
      MaterialPageRoute(
        builder: (_) => LearningSpaceTaskCreatePage(
          learningSpaceId: _space.id,
          learningSpaceName: _space.name,
          courseName: widget.course.name,
          weightingMode: _space.weightingMode,
        ),
      ),
    );
    if (task != null) {
      await _refreshContent();
    }
  }

  Future<void> _openLessonDetail(Lesson lesson) async {
    final shouldRefresh = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LessonDetailPage(
          course: widget.course,
          learningSpace: _space,
          lesson: lesson,
          isTeacherView: widget.isTeacherView,
        ),
      ),
    );
    if (!mounted) return;
    if (widget.isTeacherView || shouldRefresh == true) {
      await _refreshContent();
    }
  }

  Future<bool> _userHasGroupInCurrentSpace() async {
    try {
      final currentUser = ref.read(currentUserProvider);
      if (currentUser == null || currentUser.id.isEmpty) {
        return false;
      }

      final groups = await ref.read(groupsProvider(_space.id).future);
      if (groups.isEmpty) {
        return false;
      }

      final memberships =
          await ref.read(studentMembershipsProvider(currentUser.id).future);

      final groupIdsInSpace = groups.map((g) => g.id).toSet();

      return memberships.any(
        (m) => m.isActive && groupIdsInSpace.contains(m.groupId),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> _openTaskDetail(Task task) async {
    if (!widget.isTeacherView && task.isGroupTask) {
      final hasGroup = await _userHasGroupInCurrentSpace();
      if (!mounted) return;
      if (!hasGroup) {
        await _showBlockingDialog(
          'Para acceder a esta tarea grupal necesitas pertenecer a un grupo de este espacio de aprendizaje.',
        );
        return;
      }
    }

    final shouldRefresh = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TaskDetailPage(
          course: widget.course,
          learningSpace: _space,
          task: task,
          isTeacherView: widget.isTeacherView,
        ),
      ),
    );
    if (!mounted) return;
    if (widget.isTeacherView || shouldRefresh == true) {
      await _refreshContent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lessonsAsync = ref.watch(lessonsProvider(_space.id));
    final tasksAsync = ref.watch(tasksProvider(_space.id));

    final lessonsCount = lessonsAsync.maybeWhen(
      data: (value) => value.length,
      orElse: () => _latestItems
          .where((item) => item.type == _LearningSpaceItemType.lesson)
          .length,
    );
    final tasksCount = tasksAsync.maybeWhen(
      data: (value) => value.length,
      orElse: () => _latestItems
          .where((item) => item.type == _LearningSpaceItemType.task)
          .length,
    );

    final hasFloatingPanel = _isOrganizingContent || _isWeightEditMode;
    final bottomPadding = hasFloatingPanel ? 140.0 : 32.0;
    final fabLocation = hasFloatingPanel
        ? FloatingActionButtonLocation.centerFloat
        : FloatingActionButtonLocation.endFloat;

    final description = _space.description?.trim();

    final weightLabel = WeightingUtils.format(_space.weight);
    final modeLabel =
        _space.weightingMode == 'manual' ? 'Manual' : 'Automático';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: _buildFloatingControls(context),
      floatingActionButtonLocation: fabLocation,
      bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
      body: SafeArea(
        child: HeroPageScaffold(
          onRefresh: _refreshContent,
          scrollThreshold: 140,
          padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPadding),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            onMenuTap: _showActionsPanel,
            subtitle: Text(
              widget.course.name,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.7),
                  ),
            ),
            title: _space.name,
            description: (description != null && description.isNotEmpty)
                ? description
                : 'Mantén este espacio actualizado para tus estudiantes.',
            pillTiles: [
              InfoPill(
                label: 'Ponderación',
                value: '$weightLabel%',
                icon: Icons.percent_rounded,
              ),
              InfoPill(
                label: 'Modo',
                value: modeLabel,
                icon: Icons.scale_rounded,
              ),
              InfoPill(
                label: 'Lecciones',
                value: '$lessonsCount',
                icon: Icons.menu_book_rounded,
              ),
              InfoPill(
                label: 'Tareas',
                value: '$tasksCount',
                icon: Icons.task_alt_rounded,
              ),
            ],
            contentBelowPills: _StatusBanner(
              isTeacherView: widget.isTeacherView,
              isActive: _space.isActive,
            ),
          ),
          children: [
            const SizedBox(height: 24),
            _buildContentSection(context, lessonsAsync, tasksAsync),
          ],
          floatingShortcutBuilder: (context, visible) {
            return HeroMenuShortcut(
              visible: visible,
              onTap: _showActionsPanel,
            );
          },
        ),
      ),
    );
  }

  Widget? _buildFloatingControls(BuildContext context) {
    if (_isWeightEditMode) {
      return _buildWeightEditControls(context);
    }
    if (_isOrganizingContent) {
      return _buildReorderControls(context);
    }
    if (!widget.isTeacherView) {
      return null;
    }
    return _ExpandableContentFab(
      isExpanded: _isFabExpanded,
      onToggle: _toggleFabExpansion,
      onCreateLesson: () => _handleFabAction(_openCreateLesson),
      onCreateTask: () => _handleFabAction(_openCreateTask),
    );
  }

  Widget _buildReorderControls(BuildContext context) {
    return ModeFabControls(
      isSaving: _isSavingOrder,
      canSave: true,
      onCancel: _cancelOrganizeMode,
      onSave: _saveContentOrder,
      saveIcon: Icons.save_rounded,
      savingIcon: Icons.hourglass_top_rounded,
      saveColor: AppTheme.goldAccent,
      saveForeground: AppTheme.premiumBlack,
    );
  }

  Widget _buildWeightEditControls(BuildContext context) {
    final canSave = _hasValidWeightSum && !_isSavingWeights;
    final colorScheme = Theme.of(context).colorScheme;

    return ModeFabControls(
      isSaving: _isSavingWeights,
      canSave: canSave,
      onCancel: _cancelWeightEditMode,
      onSave: _saveWeightAssignments,
      saveIcon: Icons.check_rounded,
      savingIcon: Icons.hourglass_top_rounded,
      saveColor: colorScheme.primary,
      saveForeground: colorScheme.onPrimary,
      disabledSaveColor: colorScheme.surfaceContainerHighest,
      disabledSaveForeground: colorScheme.onSurface,
    );
  }

  Widget _buildContentSection(
    BuildContext context,
    AsyncValue<List<Lesson>> lessonsAsync,
    AsyncValue<List<Task>> tasksAsync,
  ) {
    final headingSubtitle = widget.isTeacherView
        ? 'Gestiona este espacio desde el panel de acciones (☰).'
        : 'Explora las lecciones y tareas habilitadas para ti.';

    if (lessonsAsync.isLoading || tasksAsync.isLoading) {
      return SectionCard(
        title: 'Contenido del espacio',
        subtitle: headingSubtitle,
        child: const _SectionLoader(label: 'Cargando contenido…'),
      );
    }

    if (lessonsAsync.hasError) {
      return SectionCard(
        title: 'Contenido del espacio',
        subtitle: headingSubtitle,
        child: _SectionError(
          message: 'No pudimos cargar las lecciones.',
          onRetry: _refreshContent,
        ),
      );
    }

    if (tasksAsync.hasError) {
      return SectionCard(
        title: 'Contenido del espacio',
        subtitle: headingSubtitle,
        child: _SectionError(
          message: 'No pudimos cargar las tareas.',
          onRetry: _refreshContent,
        ),
      );
    }

    if (_isWeightEditMode) {
      return _TaskWeightEditorPanel(
        tasks: _currentTasks,
        controllers: _taskWeightControllers,
        totalSum: _editedWeightsSum,
        hasValidSum: _hasValidWeightSum,
        isSaving: _isSavingWeights,
        onFieldChanged: () => setState(() {}),
      );
    }

    final items = _isOrganizingContent ? _reorderBuffer : _latestItems;

    if (items.isEmpty) {
      return SectionCard(
        title: 'Contenido del espacio',
        subtitle: headingSubtitle,
        count: 0,
        countSuffix: 'elementos',
        child: _EmptyContentHint(
          message: widget.isTeacherView
              ? 'Abre el panel (☰) para crear la primera lección o tarea.'
              : 'Aún no hay contenido publicado en este espacio.',
        ),
      );
    }

    final listWidget = _isOrganizingContent
        ? ReorderableEntryList<_LearningSpaceItemModel>(
            items: items,
            onReorder: _handleLocalReorder,
            itemBuilder: (item, index) {
              return _LearningSpaceItemTile(
                item: item,
                displayPosition: index + 1,
                dragHandle: ReorderDragHandle(index: index),
                showShadow: true,
              );
            },
          )
        : Column(
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _LearningSpaceItemTile(
                    item: item,
                    displayPosition: item.position,
                    onTap: _resolveItemTap(item),
                  ),
                ),
            ],
          );

    return SectionCard(
      title: 'Contenido del espacio',
      subtitle: headingSubtitle,
      count: items.length,
      countSuffix: 'elementos',
      child: Column(
        children: [
          if (_isOrganizingContent) ...[
            ReorderHintBanner(isSaving: _isSavingOrder),
            const SizedBox(height: 12),
          ],
          listWidget,
        ],
      ),
    );
  }

  VoidCallback? _resolveItemTap(_LearningSpaceItemModel item) {
    if (_isOrganizingContent) return null;
    if (item.lesson != null) {
      return () => _openLessonDetail(item.lesson!);
    }
    if (item.task != null) {
      return () => _openTaskDetail(item.task!);
    }
    return null;
  }

  List<_LearningSpaceItemModel> _buildItemModels(
    List<Lesson> lessons,
    List<Task> tasks,
  ) {
    final items = <_LearningSpaceItemModel>[];
    for (final lesson in lessons) {
      items.add(_LearningSpaceItemModel.lesson(lesson));
    }
    for (final task in tasks) {
      items.add(_LearningSpaceItemModel.task(task));
    }
    items.sort((a, b) {
      final positionComparison = a.position.compareTo(b.position);
      if (positionComparison != 0) return positionComparison;
      return a.createdAt.compareTo(b.createdAt);
    });
    return items;
  }
}

class _LearningSpaceItemModel {
  final String id;
  final int position;
  final _LearningSpaceItemType type;
  final String title;
  final String? description;
  final Task? task;
  final Lesson? lesson;
  final DateTime createdAt;

  const _LearningSpaceItemModel._({
    required this.id,
    required this.position,
    required this.type,
    required this.title,
    required this.description,
    required this.task,
    required this.lesson,
    required this.createdAt,
  });

  factory _LearningSpaceItemModel.lesson(Lesson lesson) {
    return _LearningSpaceItemModel._(
      id: lesson.id,
      position: lesson.position,
      type: _LearningSpaceItemType.lesson,
      title: lesson.title,
      description: lesson.description,
      lesson: lesson,
      task: null,
      createdAt: lesson.createdAt,
    );
  }

  factory _LearningSpaceItemModel.task(Task task) {
    return _LearningSpaceItemModel._(
      id: task.id,
      position: task.position,
      type: _LearningSpaceItemType.task,
      title: task.title,
      description: task.description,
      lesson: null,
      task: task,
      createdAt: task.createdAt,
    );
  }

  bool get isTask => type == _LearningSpaceItemType.task;
}

class _StatusBanner extends StatelessWidget {
  final bool isTeacherView;
  final bool isActive;

  const _StatusBanner({
    required this.isTeacherView,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    if (isActive) {
      return const SizedBox.shrink();
    }
    final colorScheme = Theme.of(context).colorScheme;
    final gradient = [Colors.orange.shade700, Colors.orange.shade400];
    final message = isTeacherView
        ? 'Este espacio está suspendido. Reactívalo para que tus estudiantes lo vean.'
        : 'Tu docente suspendió este espacio temporalmente.';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(colors: gradient),
      ),
      child: Row(
        children: [
          Icon(
            isTeacherView ? Icons.workspace_premium : Icons.school_rounded,
            color: colorScheme.onPrimary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LearningSpaceItemTile extends StatelessWidget {
  final _LearningSpaceItemModel item;
  final int displayPosition;
  final Widget? dragHandle;
  final bool showShadow;
  final VoidCallback? onTap;

  const _LearningSpaceItemTile({
    required this.item,
    required this.displayPosition,
    this.dragHandle,
    this.showShadow = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isTask = item.isTask;
    final iconColor = isTask ? AppTheme.goldAccent : colorScheme.primary;

    final chips = <Widget>[];
    if (item.task != null) {
      if (item.task!.hasDueDate) {
        chips.add(
          MetaChip(
            icon: Icons.event,
            label: 'Entrega ${_formatDate(item.task!.dueDate!)}',
          ),
        );
      }
      chips.add(
        MetaChip(
          icon: item.task!.isGroupTask
              ? Icons.groups_2_rounded
              : Icons.person_rounded,
          label: item.task!.isGroupTask ? 'Trabajo grupal' : 'Individual',
        ),
      );
    } else {
      chips.add(
        const MetaChip(
          icon: Icons.menu_book_outlined,
          label: 'Material teórico',
        ),
      );
    }

    return EntryCard(
      position: displayPosition,
      title: item.title,
      subtitle: isTask ? 'Actividad evaluable' : 'Lección',
      trailing: isTask && item.task != null
          ? WeightTag.weight(
              weight: item.task!.weight,
              color: iconColor,
              icon: Icons.check_circle_rounded,
            )
          : WeightTag.icon(
              icon: Icons.menu_book_rounded,
              color: iconColor,
            ),
      chips: chips,
      dragHandle: dragHandle,
      showShadow: showShadow,
      onTap: onTap,
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }
}

class _TaskWeightEditorPanel extends StatelessWidget {
  final List<Task> tasks;
  final Map<String, TextEditingController> controllers;
  final double totalSum;
  final bool hasValidSum;
  final bool isSaving;
  final VoidCallback? onFieldChanged;

  const _TaskWeightEditorPanel({
    required this.tasks,
    required this.controllers,
    required this.totalSum,
    required this.hasValidSum,
    required this.isSaving,
    this.onFieldChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty || controllers.isEmpty) {
      return const SectionCard(
        title: 'Asignar ponderaciones',
        subtitle:
            'Distribuye el 100% entre las tareas evaluables de este espacio.',
        leadingIcon: Icons.scale_rounded,
        count: 0,
        countSuffix: 'tareas',
        child: _EmptyContentHint(
          message:
              'Necesitas al menos una tarea evaluable para asignar ponderaciones.',
        ),
      );
    }

    final orderedTasks = [...tasks]
      ..sort((a, b) => a.position.compareTo(b.position));

    return SectionCard(
      title: 'Asignar ponderaciones',
      subtitle:
          'Distribuye el 100% entre las tareas evaluables de este espacio.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final task in orderedTasks) ...[
            _TaskWeightRow(
              task: task,
              controller: controllers[task.id],
              isSaving: isSaving,
              onChanged: onFieldChanged,
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 4),
          _WeightSumIndicator(totalSum: totalSum, hasValidSum: hasValidSum),
        ],
      ),
    );
  }
}

class _TaskWeightRow extends StatelessWidget {
  final Task task;
  final TextEditingController? controller;
  final bool isSaving;
  final VoidCallback? onChanged;

  const _TaskWeightRow({
    required this.task,
    required this.controller,
    required this.isSaving,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (controller == null) {
      return const SizedBox.shrink();
    }
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  task.isGroupTask ? 'Trabajo grupal' : 'Individual',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 110,
            child: TextField(
              controller: controller,
              enabled: !isSaving,
              textAlign: TextAlign.center,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Peso',
                suffixText: '%',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (_) => onChanged?.call(),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeightSumIndicator extends StatelessWidget {
  final double totalSum;
  final bool hasValidSum;

  const _WeightSumIndicator({
    required this.totalSum,
    required this.hasValidSum,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final accent = hasValidSum ? colorScheme.primary : colorScheme.error;
    final icon = hasValidSum ? Icons.verified_outlined : Icons.error_outline;
    final label = hasValidSum
        ? 'Todo suma 100%'
        : 'Ajusta las ponderaciones hasta llegar a 100%';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
        color: accent.withValues(alpha: 0.08),
      ),
      child: Row(
        children: [
          Icon(icon, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                Text(
                  '${totalSum.toStringAsFixed(2)}% / 100%',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: accent.withValues(alpha: 0.85),
                      ),
                ),
              ],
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

  const _SectionError({
    required this.message,
    this.onRetry,
  });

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
          TextButton(
            onPressed: onRetry,
            child: const Text('Reintentar'),
          ),
      ],
    );
  }
}

class _EmptyContentHint extends StatelessWidget {
  final String message;

  const _EmptyContentHint({required this.message});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.2),
      ),
      child: Row(
        children: [
          const Icon(Icons.lightbulb_outline, color: AppTheme.goldAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.75),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpandableContentFab extends StatelessWidget {
  const _ExpandableContentFab({
    required this.isExpanded,
    required this.onToggle,
    required this.onCreateLesson,
    required this.onCreateTask,
  });

  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback onCreateLesson;
  final VoidCallback onCreateTask;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: 16 + bottomInset, right: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _FabChildButton(
            heroTag: 'fab-create-task',
            label: 'CREAR TAREA',
            icon: Icons.assignment_add,
            visible: isExpanded,
            onPressed: onCreateTask,
          ),
          const SizedBox(height: 12),
          _FabChildButton(
            heroTag: 'fab-create-lesson',
            label: 'CREAR LECCIÓN',
            icon: Icons.menu_book_rounded,
            visible: isExpanded,
            onPressed: onCreateLesson,
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'fab-create-content',
            onPressed: onToggle,
            backgroundColor: AppTheme.goldAccent,
            foregroundColor: AppTheme.premiumBlack,
            icon: Icon(
              isExpanded
                  ? Icons.keyboard_arrow_down_rounded
                  : Icons.keyboard_arrow_up_rounded,
            ),
            label: const Text('CREAR CONTENIDO'),
          ),
        ],
      ),
    );
  }
}

class _FabChildButton extends StatelessWidget {
  const _FabChildButton({
    required this.heroTag,
    required this.label,
    required this.icon,
    required this.visible,
    required this.onPressed,
  });

  final String heroTag;
  final String label;
  final IconData icon;
  final bool visible;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 200),
          offset: visible ? Offset.zero : const Offset(0, 0.2),
          curve: Curves.easeOutCubic,
          child: FloatingActionButton.extended(
            heroTag: heroTag,
            onPressed: onPressed,
            backgroundColor: AppTheme.goldAccent,
            foregroundColor: AppTheme.premiumBlack,
            icon: Icon(icon),
            label: Text(label),
          ),
        ),
      ),
    );
  }
}

enum _LearningSpaceItemType { lesson, task }
