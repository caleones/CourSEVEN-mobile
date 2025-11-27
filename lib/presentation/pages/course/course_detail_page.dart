import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:intl/intl.dart';

import '../../../domain/models/course.dart';
import '../../../domain/models/learning_space.dart';
import '../../../domain/use_cases/course/update_course_use_case.dart';
import '../../providers/auth/auth_provider.dart';
import '../../providers/course/course_provider.dart';
import '../../providers/enrollment/enrollment_provider.dart';
import '../../providers/learning_space/learning_space_provider.dart';
import '../../providers/lesson/lesson_provider.dart';
import '../../providers/task/task_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/course/course_actions_drawer.dart';

import '../../widgets/dialogs/app_dialogs.dart';
import '../../widgets/bottom_navigation_dock.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../learning_space/learning_space_detail_page.dart';
import 'course_edit_page.dart';
import 'learning_space_create_page.dart';
import 'course_students_page.dart';
import 'teacher/course_submissions_dashboard_page.dart';
import 'teacher/course_peer_reviews_page.dart';

import '../common/common.dart';

import '../../widgets/common/common.dart';

import '../../utils/weighting_utils.dart';

class CourseDetailPage extends ConsumerStatefulWidget {
  final String courseId;
  final bool isTeacherView;

  const CourseDetailPage({
    super.key,
    this.courseId = '',
    this.isTeacherView = false,
  });

  @override
  ConsumerState<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends ConsumerState<CourseDetailPage> {
  final _dateFmt = DateFormat('dd/MM/yyyy');
  bool _isReorderMode = false;
  bool _isSavingReorder = false;
  bool _isWeightEditMode = false;
  bool _isSavingWeights = false;
  bool _isLifecycleActionInFlight = false;
  List<LearningSpace> _latestSpaces = const [];
  List<LearningSpace> _reorderBuffer = const [];
  Map<String, TextEditingController> _weightControllers = {};
  Course? _currentCourse;

  ProviderSubscription<AsyncValue<List<LearningSpace>>>? _learningSpacesSub;

  @override
  void initState() {
    super.initState();

    _learningSpacesSub = ref.listenManual<AsyncValue<List<LearningSpace>>>(
      learningSpacesByCourseProvider(widget.courseId),
      (previous, next) {
        next.whenData((spaces) {
          if (!mounted) return;

          final ordered = [...spaces]
            ..sort((a, b) => a.position.compareTo(b.position));

          setState(() {
            _latestSpaces = ordered;
            if (!_isReorderMode) {
              _reorderBuffer = ordered;
            }
          });
        });
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _learningSpacesSub?.close();
    _disposeWeightControllers();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    if (widget.courseId.isEmpty) return;
    await Future.wait([
      ref.refresh(courseDetailsProvider(widget.courseId).future),
      ref.refresh(learningSpacesByCourseProvider(widget.courseId).future),
      ref.refresh(enrollmentCountProvider(widget.courseId).future),
    ]);
  }

  int get _nextLearningSpacePosition {
    if (_latestSpaces.isEmpty) return 1;
    var highest = 0;
    for (final space in _latestSpaces) {
      if (space.position > highest) {
        highest = space.position;
      }
    }
    return highest + 1;
  }

  double get _currentManualWeightTotal {
    if (_latestSpaces.isEmpty) return 0;
    return _latestSpaces.fold<double>(
      0,
      (total, space) => total + (space.weight),
    );
  }

  double get _remainingManualWeight {
    final remaining = 100 - _currentManualWeightTotal;
    if (remaining < 0) {
      return 0;
    }
    if (remaining > 100) {
      return 100;
    }
    return remaining;
  }

  void _enterReorderMode() {
    if (_latestSpaces.length < 2) return;
    setState(() {
      _isReorderMode = true;
      _reorderBuffer = [..._latestSpaces];
    });
  }

  void _handleLocalReorder(int oldIndex, int newIndex) {
    if (!_isReorderMode) return;
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final space = _reorderBuffer.removeAt(oldIndex);
      _reorderBuffer.insert(newIndex, space);
    });
  }

  void _cancelReorderMode() {
    setState(() {
      _isReorderMode = false;
      _reorderBuffer = [..._latestSpaces];
    });
  }

  Future<void> _saveReorderChanges() async {
    if (_isSavingReorder || !_isReorderMode) return;
    setState(() => _isSavingReorder = true);
    try {
      final useCase = ref.read(reorderLearningSpacesUseCaseProvider);
      final orderedIds = _reorderBuffer.map((space) => space.id).toList();
      await useCase.execute(orderedIds);
      if (!mounted) return;
      await _handleRefresh();
      if (!mounted) return;
      setState(() {
        _isReorderMode = false;
      });
      AppNotifications.showSuccessToast(
        context,
        'El orden de los espacios se actualizó.',
      );
    } catch (e) {
      if (!mounted) return;
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo guardar el orden',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingReorder = false);
      }
    }
  }

  void _initWeightControllers() {
    _disposeWeightControllers();
    final controllers = <String, TextEditingController>{};
    for (final space in _latestSpaces) {
      controllers[space.id] = TextEditingController(
        text: WeightingUtils.format(space.weight),
      );
    }
    _weightControllers = controllers;
  }

  void _disposeWeightControllers() {
    for (final controller in _weightControllers.values) {
      controller.dispose();
    }
    _weightControllers = {};
  }

  double get _editedWeightsSum =>
      WeightingUtils.sumControllers(_weightControllers);

  bool get _hasValidWeightSum => WeightingUtils.hasValidSum(_weightControllers);

  void _enterWeightEditMode() {
    if (_isWeightEditMode || _latestSpaces.isEmpty) return;
    if (_isReorderMode) {
      _cancelReorderMode();
    }
    _initWeightControllers();
    setState(() {
      _isWeightEditMode = true;
    });
  }

  void _cancelWeightEditMode() {
    _disposeWeightControllers();
    setState(() {
      _isWeightEditMode = false;
    });
  }

  Future<void> _showAlert(String title, String message) {
    return AppNotifications.showFailureDialog(
      context,
      title: title,
      message: message,
    );
  }

  Future<void> _saveWeightAssignments() async {
    if (_isSavingWeights || !_isWeightEditMode) return;
    final course = _currentCourse;
    if (course == null) return;

    final updates = <Future>[];
    final updateUseCase = ref.read(updateLearningSpaceWeightUseCaseProvider);
    const tolerance = 0.01;

    if (!_hasValidWeightSum) {
      await _showAlert(
        'Revisa las ponderaciones',
        'Las ponderaciones deben sumar exactamente 100%. Actualmente suman ${_editedWeightsSum.toStringAsFixed(2)}%.',
      );
      return;
    }

    for (final space in _latestSpaces) {
      final controller = _weightControllers[space.id];
      if (controller == null) continue;
      final targetWeight = WeightingUtils.parse(controller.text);
      if ((space.weight - targetWeight).abs() <= tolerance) {
        continue;
      }
      updates.add(updateUseCase.execute(
        learningSpaceId: space.id,
        newWeight: targetWeight,
      ));
    }

    if (updates.isEmpty && course.weightingMode == 'manual') {
      _cancelWeightEditMode();
      return;
    }

    setState(() => _isSavingWeights = true);

    try {
      if (updates.isNotEmpty) {
        await Future.wait(updates);
      }

      if (course.weightingMode != 'manual') {
        final updateCourseUseCase = ref.read(updateCourseUseCaseProvider);
        await updateCourseUseCase.execute(
          UpdateCourseParams(
            courseId: course.id,
            name: course.name,
            description: course.description,
            joinCode: course.joinCode,
            weightingMode: 'manual',
          ),
        );
      }

      await _handleRefresh();
      if (!mounted) return;
      _cancelWeightEditMode();
      AppNotifications.showSuccessToast(
        context,
        'Las ponderaciones del curso se actualizaron.',
      );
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

  Future<bool> _confirmCourseLifecycleChange({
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

  Future<void> _handleCourseStatusToggle(Course course) async {
    if (_isLifecycleActionInFlight) return;
    final targetActive = !course.isActive;
    final confirmed = await _confirmCourseLifecycleChange(
      title: targetActive ? 'Reactivar curso' : 'Pausar curso',
      message: targetActive
          ? 'Tus estudiantes volverán a ver este curso en sus listas.'
          : 'Mientras esté en pausa nadie podrá acceder ni entregar tareas.',
      confirmLabel: targetActive ? 'Reactivar' : 'Pausar',
      preferCancel: !targetActive,
      destructiveConfirm: !targetActive,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isLifecycleActionInFlight = true);
    try {
      final useCase = ref.read(updateCourseStatusUseCaseProvider);
      await useCase.execute(courseId: course.id, isActive: targetActive);
      if (!mounted) return;
      await _handleRefresh();
      if (!mounted) return;
      AppNotifications.showSuccessToast(
        context,
        targetActive
            ? 'El curso está activo nuevamente.'
            : 'El curso quedó en pausa temporalmente.',
      );
    } catch (e) {
      if (mounted) {
        await AppNotifications.showFailureDialog(
          context,
          title: 'No pudimos actualizar el curso',
          message: e.toString(),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLifecycleActionInFlight = false);
      }
    }
  }

  bool _isTeacherForCourse(Course? course, String currentUserId) {
    if (course == null) {
      return widget.isTeacherView;
    }
    if (widget.isTeacherView) {
      return true;
    }
    if (currentUserId.isEmpty) {
      return false;
    }
    return currentUserId == course.teacherId;
  }

  Widget? _buildFloatingActionButton(
    BuildContext context,
    Course? course,
    bool isTeacher,
  ) {
    if (_isWeightEditMode) {
      return _buildWeightEditControls(context);
    }
    if (_isReorderMode) {
      return _buildReorderControls(context);
    }
    if (!isTeacher || course == null) {
      return null;
    }
    return FloatingActionButton.extended(
      heroTag: 'create-learning-space',
      onPressed: () => _openCreateLearningSpace(context, course),
      backgroundColor: AppTheme.goldAccent,
      foregroundColor: AppTheme.premiumBlack,
      icon: const Icon(Icons.add_rounded),
      label: const Text('CREAR ESPACIO'),
    );
  }

  Widget _buildReorderControls(BuildContext context) {
    return ModeFabControls(
      isSaving: _isSavingReorder,
      canSave: true,
      onCancel: _cancelReorderMode,
      onSave: _saveReorderChanges,
      saveIcon: Icons.check_rounded,
      savingIcon: Icons.hourglass_top_rounded,
      saveColor: AppTheme.goldAccent,
      saveForeground: AppTheme.premiumBlack,
    );
  }

  Widget _buildWeightEditControls(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final canSave = _hasValidWeightSum && !_isSavingWeights;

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

  Future<void> _openCreateLearningSpace(
      BuildContext context, Course course) async {
    final created = await Navigator.of(context).push<LearningSpace>(
      MaterialPageRoute(
        builder: (_) => LearningSpaceCreatePage(
          courseId: course.id,
          courseName: course.name,
          nextPosition: _nextLearningSpacePosition,
          totalSpaces: _latestSpaces.length,
          isAutomaticWeighting: course.weightingMode == 'auto',
          remainingManualWeight: _remainingManualWeight,
          currentManualWeightTotal: _currentManualWeightTotal,
        ),
      ),
    );

    if (created != null) {
      await _handleRefresh();
    }
  }

  Future<void> _openLearningSpaceDetail(
    Course course,
    LearningSpace space,
    bool isTeacher,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LearningSpaceDetailPage(
          course: course,
          initialSpace: space,
          isTeacherView: isTeacher,
        ),
      ),
    );
    if (!mounted) return;
    await _handleRefresh();
  }

  Future<void> _handleCodeTap(String joinCode) async {
    await Clipboard.setData(ClipboardData(text: joinCode));
    if (!mounted) return;
    AppNotifications.showSuccessToast(
      context,
      'Código copiado. Desliza para descartar.',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.courseId.isEmpty) {
      return const _MissingCourseView(
        message: 'Selecciona un curso desde la vista principal.',
      );
    }

    final authState = ref.watch(authNotifierProvider);
    final currentUserId = authState.user?.id ?? '';
    final courseAsync = ref.watch(courseDetailsProvider(widget.courseId));
    final spacesAsync =
        ref.watch(learningSpacesByCourseProvider(widget.courseId));
    final enrollmentCountAsync =
        ref.watch(enrollmentCountProvider(widget.courseId));

    final courseForFab = courseAsync.valueOrNull;
    final isTeacherForFab = _isTeacherForCourse(courseForFab, currentUserId);
    final floatingActionButton =
        _buildFloatingActionButton(context, courseForFab, isTeacherForFab);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButtonLocation: (_isReorderMode || _isWeightEditMode)
          ? FloatingActionButtonLocation.centerFloat
          : FloatingActionButtonLocation.endFloat,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
      body: SafeArea(
        child: courseAsync.when(
          data: (course) {
            if (course == null) {
              return _ErrorState(
                message: 'No encontramos información de este curso.',
                onRetry: _handleRefresh,
              );
            }

            _currentCourse = course;
            final isTeacher = _isTeacherForCourse(course, currentUserId);
            final enrollmentCount = enrollmentCountAsync.maybeWhen(
              data: (value) => value,
              orElse: () => null,
            );

            final bottomPadding =
                (_isReorderMode || _isWeightEditMode) ? 220.0 : 140.0;

            return HeroPageScaffold(
              onRefresh: _handleRefresh,
              scrollThreshold: 140,
              padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPadding),
              header: HeroHeaderCard(
                onBack: () => Navigator.of(context).maybePop(),
                onMenuTap: () => _showActionsPanel(context, course, isTeacher),
                subtitle: Text(
                  isTeacher ? 'Continúa enseñando' : 'Continúa aprendiendo',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.7),
                      ),
                ),
                title: course.name,
                description: course.description.trim().isNotEmpty
                    ? course.description
                    : 'Aún no hay descripción para este curso.',
                pillTiles: [
                  InfoPill(
                    label: 'Código',
                    value: course.joinCode,
                    icon: Icons.qr_code_rounded,
                    onTap: () => _handleCodeTap(course.joinCode),
                  ),
                  InfoPill(
                    label: 'Estudiantes',
                    value: enrollmentCount?.toString() ?? '…',
                    icon: Icons.people_alt_rounded,
                    onTap: () => _openStudentsList(context, course),
                  ),
                  InfoPill(
                    label: 'Ponderación',
                    value: course.weightingMode == 'auto'
                        ? 'Automática'
                        : 'Manual',
                    icon: Icons.scale_rounded,
                  ),
                  InfoPill(
                    label: 'Creado',
                    value: _dateFmt.format(course.createdAt),
                    icon: Icons.schedule_rounded,
                  ),
                ],
              ),
              children: [
                const SizedBox(height: 24),
                if (_isWeightEditMode && isTeacher) ...[
                  _WeightEditorPanel(
                    spaces: _latestSpaces,
                    controllers: _weightControllers,
                    totalSum: _editedWeightsSum,
                    hasValidSum: _hasValidWeightSum,
                    isSaving: _isSavingWeights,
                    onFieldChanged: () => setState(() {}),
                  ),
                ] else ...[
                  spacesAsync.when(
                    data: (spaces) => _LearningSpacesSection(
                      spaces: _isReorderMode ? _reorderBuffer : spaces,
                      isTeacherView: isTeacher,
                      isReorderMode: _isReorderMode,
                      isSavingOrder: _isSavingReorder,
                      onReorder: _isReorderMode ? _handleLocalReorder : null,
                      onSpaceTap: (space) => _openLearningSpaceDetail(
                        course,
                        space,
                        isTeacher,
                      ),
                    ),
                    loading: () => const _SectionLoader(
                      label: 'Cargando espacios de aprendizaje…',
                    ),
                    error: (err, stack) => _SectionError(
                      message: 'No se pudieron cargar los espacios.',
                      onRetry: _handleRefresh,
                    ),
                  ),
                ],
              ],
              floatingShortcutBuilder: (context, visible) {
                return HeroMenuShortcut(
                  visible: visible,
                  onTap: () => _showActionsPanel(context, course, isTeacher),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => _ErrorState(
            message: 'Tuvimos un problema al cargar el curso.',
            onRetry: _handleRefresh,
          ),
        ),
      ),
    );
  }

  void _showActionsPanel(BuildContext context, Course course, bool isTeacher) {
    AppActionsPanel.show(
      context: context,
      widthFactor: 0.8,
      barrierLabel: 'Acciones del curso',
      child: CourseActionsDrawer(
        isTeacherView: isTeacher,
        onClose: () => Navigator.of(context).pop(),
        organizeEnabled: _latestSpaces.length > 1 && !_isWeightEditMode,
        isOrganizing: _isReorderMode,
        assignWeightsEnabled: _latestSpaces.length > 1 && !_isReorderMode,
        isAssigningWeights: _isWeightEditMode || _isSavingWeights,
        isCourseActive: course.isActive,
        isLifecycleBusy: _isLifecycleActionInFlight,
        onCreateLearningSpace: isTeacher
            ? () async {
                Navigator.pop(context);
                await _openCreateLearningSpace(context, course);
              }
            : null,
        onEditCourse: isTeacher
            ? () async {
                Navigator.pop(context);
                await _openEditCourse(context, course);
              }
            : null,
        onViewStudents: () async {
          Navigator.pop(context);
          await _openStudentsList(context, course);
        },
        onOrganizeSpaces: isTeacher
            ? () {
                Navigator.pop(context);
                _enterReorderMode();
              }
            : null,
        onAssignWeights: isTeacher
            ? () {
                Navigator.pop(context);
                _enterWeightEditMode();
              }
            : null,
        onToggleCourseStatus: isTeacher
            ? () {
                Navigator.pop(context);
                _handleCourseStatusToggle(course);
              }
            : null,
        onViewSubmissions: isTeacher
            ? () {
                Navigator.pop(context);
                _openCourseSubmissionsDashboard(context, course);
              }
            : null,
        onViewPeerReviews: isTeacher
            ? () {
                Navigator.pop(context);
                _openCoursePeerReviewsPage(context, course);
              }
            : null,
      ),
    );
  }

  Future<void> _openEditCourse(BuildContext context, Course course) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CourseEditPage(course: course),
      ),
    );
    if (updated == true) {
      await _handleRefresh();
    }
  }

  Future<void> _openStudentsList(BuildContext context, Course course) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CourseStudentsPage(
          courseId: course.id,
          courseName: course.name,
        ),
      ),
    );
  }

  Future<void> _openCourseSubmissionsDashboard(
      BuildContext context, Course course) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CourseSubmissionsDashboardPage(course: course),
      ),
    );
  }

  Future<void> _openCoursePeerReviewsPage(
      BuildContext context, Course course) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CoursePeerReviewsPage(course: course),
      ),
    );
  }
}

class _WeightEditorPanel extends StatelessWidget {
  final List<LearningSpace> spaces;
  final Map<String, TextEditingController> controllers;
  final double totalSum;
  final bool hasValidSum;
  final bool isSaving;
  final VoidCallback? onFieldChanged;

  const _WeightEditorPanel({
    required this.spaces,
    required this.controllers,
    required this.totalSum,
    required this.hasValidSum,
    required this.isSaving,
    this.onFieldChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (spaces.isEmpty || controllers.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: colorScheme.surface,
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.12),
          ),
        ),
        child: Text(
          'No hay espacios para asignar ponderaciones.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    final sortedSpaces = [...spaces]
      ..sort((a, b) => a.position.compareTo(b.position));
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: colorScheme.surface,
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.scale_rounded, color: colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'Asignar ponderaciones',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Distribuye el peso de cada espacio hasta completar el 100%.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.7),
                ),
          ),
          const SizedBox(height: 16),
          ...sortedSpaces.map((space) {
            final controller = controllers[space.id];
            if (controller == null) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _WeightFieldRow(
                space: space,
                controller: controller,
                isSaving: isSaving,
                onChanged: onFieldChanged,
              ),
            );
          }),
          const SizedBox(height: 8),
          _WeightSumIndicator(
            totalSum: totalSum,
            hasValidSum: hasValidSum,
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
    final label = hasValidSum ? 'Todo suma 100%' : 'Ajusta hasta llegar a 100%';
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
                        color: accent.withValues(alpha: 0.8),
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

class _WeightFieldRow extends StatelessWidget {
  final LearningSpace space;
  final TextEditingController controller;
  final bool isSaving;
  final VoidCallback? onChanged;

  const _WeightFieldRow({
    required this.space,
    required this.controller,
    required this.isSaving,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final description = space.description?.trim();
    return Container(
      padding: const EdgeInsets.all(14),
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
                  space.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                if (description != null && description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                  ),
                ],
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

class _LearningSpacesSection extends StatelessWidget {
  final List<LearningSpace> spaces;
  final bool isTeacherView;
  final bool isReorderMode;
  final bool isSavingOrder;
  final void Function(int oldIndex, int newIndex)? onReorder;
  final ValueChanged<LearningSpace>? onSpaceTap;

  const _LearningSpacesSection({
    required this.spaces,
    required this.isTeacherView,
    this.isReorderMode = false,
    this.isSavingOrder = false,
    this.onReorder,
    this.onSpaceTap,
  });

  @override
  Widget build(BuildContext context) {
    if (spaces.isEmpty) {
      return _EmptyState(
        title: isTeacherView
            ? 'Aún no has creado espacios'
            : 'Aún no hay espacios de aprendizaje',
        subtitle: isTeacherView
            ? 'Abre el panel (botón ☰) para publicar tu primer bloque de aprendizaje.'
            : 'Cuando el docente los publique aparecerán aquí.',
        footer: null,
      );
    }

    final orderedSpaces = isReorderMode
        ? [...spaces]
        : ([...spaces]..sort((a, b) => a.position.compareTo(b.position)));

    final Widget listWidget;
    if (isReorderMode) {
      listWidget = ReorderableEntryList<LearningSpace>(
        items: orderedSpaces,
        onReorder: onReorder!,
        itemBuilder: (space, index) {
          return _LearningSpaceCard(
            space: space,
            isTeacherView: isTeacherView,
            dragHandle: ReorderDragHandle(index: index),
          );
        },
      );
    } else {
      listWidget = Column(
        children: orderedSpaces
            .map(
              (space) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _LearningSpaceCard(
                  space: space,
                  isTeacherView: isTeacherView,
                  onTap: onSpaceTap != null ? () => onSpaceTap!(space) : null,
                ),
              ),
            )
            .toList(),
      );
    }

    return SectionCard(
      title: 'Espacios de aprendizaje',
      subtitle: isTeacherView
          ? 'Organiza los espacios y ajusta sus ponderaciones.'
          : 'Explora el contenido del curso.',
      count: spaces.length,
      countSuffix: 'espacios',
      child: Column(
        children: [
          if (isReorderMode) ...[
            ReorderHintBanner(isSaving: isSavingOrder),
            const SizedBox(height: 12),
          ],
          listWidget,
        ],
      ),
    );
  }
}

class _LearningSpaceCard extends ConsumerWidget {
  final LearningSpace space;
  final bool isTeacherView;
  final Widget? dragHandle;
  final VoidCallback? onTap;

  const _LearningSpaceCard({
    required this.space,
    required this.isTeacherView,
    this.dragHandle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessonsAsync = ref.watch(lessonsProvider(space.id));
    final tasksAsync = ref.watch(tasksProvider(space.id));
    final lessonsCount = lessonsAsync.maybeWhen(
      data: (value) => value.length,
      orElse: () => space.lessonsCount,
    );
    final tasksCount = tasksAsync.maybeWhen(
      data: (value) => value.length,
      orElse: () => space.tasksCount,
    );
    final lessonsLabel = _formatCount(lessonsCount, 'lección', 'lecciones');
    final tasksLabel = _formatCount(tasksCount, 'tarea', 'tareas');

    return EntryCard(
      position: space.position,
      title: space.name,
      dragHandle: dragHandle,
      trailing: WeightTag.weight(
        weight: space.weight,
        color: AppTheme.goldAccent,
        icon: Icons.percent_rounded,
      ),
      chips: [
        MetaChip(
          icon: Icons.menu_book_outlined,
          label: lessonsLabel,
        ),
        MetaChip(
          icon: Icons.task_alt_rounded,
          label: tasksLabel,
        ),
      ],
      onTap: onTap,
    );
  }

  String _formatCount(int count, String singular, String plural) {
    if (count == 1) {
      return '1 $singular';
    }
    return '$count $plural';
  }
}

class _SectionLoader extends StatelessWidget {
  final String label;

  const _SectionLoader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 24),
        const LinearProgressIndicator(),
        const SizedBox(height: 12),
        Text(label),
      ],
    );
  }
}

class _SectionError extends StatelessWidget {
  final String message;
  final Future<void> Function()? onRetry;

  const _SectionError({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 24),
        Text(message),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onRetry,
          child: const Text('Reintentar'),
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final Future<void> Function()? onRetry;

  const _ErrorState({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 48),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onRetry,
                child: const Text('Volver a intentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? footer;

  const _EmptyState({
    required this.title,
    required this.subtitle,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        children: [
          const Icon(Icons.inbox_outlined, size: 48),
          const SizedBox(height: 12),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.6),
                ),
          ),
          if (footer != null) ...[
            const SizedBox(height: 16),
            footer!,
          ],
        ],
      ),
    );
  }
}

class _MissingCourseView extends StatelessWidget {
  final String message;

  const _MissingCourseView({required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            message,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
