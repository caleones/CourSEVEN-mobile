import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../domain/models/course.dart';
import '../../../domain/models/enrollment.dart';
import '../../../domain/models/user.dart';
import '../../../domain/use_cases/enrollment/enroll_to_course_use_case.dart';
import '../../pages/account/account_page.dart';

import '../../providers/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/bottom_navigation_dock.dart';
import '../../widgets/common/common.dart';

import '../../widgets/notifications/app_notifications.dart';
import '../course/course_detail_page.dart';
import 'course_list_filter.dart';
import 'create/course_create_page.dart';
import 'student/student_courses_page.dart';
import 'student/student_grades_dashboard_page.dart';
import 'teacher/teacher_grades_dashboard_page.dart';
import 'teacher/teacher_courses_page.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  bool _hasFetchedInitialData = false;
  String? _lastLoadedUserId;
  bool _isFetching = false;
  final DateFormat _dateFormatter = DateFormat('d MMM yyyy', 'es');
  bool _didSetupAuthListener = false;
  final TextEditingController _joinCourseCodeController =
      TextEditingController();

  @override
  void dispose() {
    _joinCourseCodeController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshHomeData();
    });
  }

  void _openAccountFromShortcut(BuildContext context) {
    ref.read(bottomNavIndexProvider.notifier).state = 3;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AccountPage()),
    );
  }

  Future<void> _refreshHomeData({bool force = false}) async {
    final user = ref.read(authNotifierProvider).user;
    if (user == null) {
      return;
    }
    if (_isFetching) {
      return;
    }
    if (!force && _hasFetchedInitialData && _lastLoadedUserId == user.id) {
      return;
    }

    _isFetching = true;
    final userId = user.id;
    try {
      await Future.wait([
        ref.read(courseNotifierProvider.notifier).loadTeacherCourses(userId),
        ref.read(enrollmentNotifierProvider.notifier).loadMyEnrollments(userId),
      ]);
      _hasFetchedInitialData = true;
      _lastLoadedUserId = userId;
    } catch (e) {
      rethrow;
    } finally {
      _isFetching = false;
    }
  }

  void _openCourseCreation(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const CourseCreatePage()))
        .then((_) {
      _refreshHomeData(force: true);
    });
  }

  Future<void> _openJoinCourse(BuildContext context) async {
    final user = ref.read(authNotifierProvider).user;
    if (user == null) {
      return;
    }
    final codeController = _joinCourseCodeController..text = '';
    bool isSubmitting = false;

    final joinResult = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            Future<void> submit() async {
              final code = codeController.text.trim();
              if (code.isEmpty || code.length < 4) {
                await _showPromptDialog(
                  context: dialogContext,
                  title: 'Código inválido',
                  message: 'Ingresa un código válido antes de intentar unirte.',
                );
                return;
              }

              setState(() {
                isSubmitting = true;
              });

              try {
                final useCase = ref.read(enrollToCourseUseCaseProvider);
                await useCase(
                  EnrollToCourseParams(userId: user.id, joinCode: code),
                );
                if (!mounted) {
                  return;
                }
                if (!dialogContext.mounted) {
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              } catch (e) {
                final rawMessage = e.toString();
                final cleanMessage = rawMessage.startsWith('Exception: ')
                    ? rawMessage.replaceFirst('Exception: ', '')
                    : rawMessage;
                setState(() {
                  isSubmitting = false;
                });
                if (!dialogContext.mounted) {
                  return;
                }
                await _showPromptDialog(
                  context: dialogContext,
                  title: 'No se pudo unir',
                  message: cleanMessage,
                );
              }
            }

            return AlertDialog(
              title: const Text('Unirme a un curso'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ingresa el código que te compartió tu profesor. ',
                    style: Theme.of(dialogContext)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(height: 1.3),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: codeController,
                    autofocus: true,
                    enabled: !isSubmitting,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => submit(),
                    decoration: const InputDecoration(
                      labelText: 'Código de ingreso',
                      hintText: 'ABC123',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(false),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(dialogContext).colorScheme.error,
                  ),
                  child: const Text('CANCELAR'),
                ),
                FilledButton(
                  onPressed: isSubmitting ? null : submit,
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : const Text('UNIRME'),
                ),
              ],
            );
          },
        );
      },
    );

    if (joinResult != true) {
      return;
    }
    if (!mounted || !context.mounted) return;
    AppNotifications.showSuccessToast(
      context,
      'Te uniste al curso. Te avisaremos cuando haya novedades.',
    );
    await _refreshHomeData(force: true);
  }

  void _openCourseDetail(
    String courseId, {
    required bool isTeacherView,
  }) {
    if (courseId.isEmpty) return;
    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (_) => CourseDetailPage(
          courseId: courseId,
          isTeacherView: isTeacherView,
        ),
      ),
    )
        .then((_) {
      _refreshHomeData(force: true);
    });
  }

  Future<void> _handleStudentCourseTap(
    Enrollment enrollment,
    EnrollmentsState enrollmentState,
  ) async {
    if (!mounted) return;
    final course = enrollmentState.coursesCache[enrollment.courseId];
    final courseName = course?.name ?? 'este curso';
    if (enrollment.isSuspended) {
      await AppNotifications.showFailureDialog(
        context,
        title: 'Acceso suspendido',
        message:
            'Tu acceso a "$courseName" está suspendido. Comunícate con tu docente si crees que es un error.',
      );
      return;
    }
    final courseIsActive = course?.isActive ?? true;
    if (!courseIsActive || !enrollment.canAccessCourse) {
      await AppNotifications.showFailureDialog(
        context,
        title: 'Curso no disponible',
        message:
            'Por ahora no puedes acceder a "$courseName". Intenta más tarde o verifica su estado con tu docente.',
      );
      return;
    }
    _openCourseDetail(enrollment.courseId, isTeacherView: false);
  }

  String _formatDate(DateTime date) {
    try {
      return _dateFormatter.format(date.toLocal());
    } catch (_) {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    _ensureDockIndexSynced();

    if (!_didSetupAuthListener) {
      _didSetupAuthListener = true;
      ref.listen(authNotifierProvider, (previous, next) {
        final nextUserId = next.user?.id;
        if (nextUserId != null &&
            (previous?.user?.id != nextUserId || !_hasFetchedInitialData)) {
          _refreshHomeData(force: true);
        }
      });
    }

    final authState = ref.watch(authNotifierProvider);
    final courseState = ref.watch(courseNotifierProvider);
    final enrollmentState = ref.watch(enrollmentNotifierProvider);
    // Whether the logged-in student has any graded tasks.
    final hasStudentGrades = ref.watch(studentHasGradesProvider);
    // Whether the logged-in teacher has any graded tasks.
    final hasTeacherGrades = ref.watch(teacherHasGradesProvider);

    final isLoading = authState.isLoading ||
        courseState.isLoading ||
        enrollmentState.isLoading;
    final errorMessage =
        authState.error ?? courseState.error ?? enrollmentState.error;
    Widget content;
    if (isLoading && !_hasFetchedInitialData) {
      content = const Center(child: CircularProgressIndicator());
    } else if (errorMessage != null) {
      content = _buildErrorState(context, errorMessage);
    } else {
      content = RefreshIndicator(
        color: AppTheme.goldAccent,
        displacement: 24,
        onRefresh: () => _refreshHomeData(force: true),
        child: _buildHomeScrollView(
          context: context,
          user: authState.user,
          teacherCourses: courseState.teacherCourses,
          enrollments: enrollmentState.enrollments,
          enrollmentState: enrollmentState,
          hasStudentGrades: hasStudentGrades,
          hasTeacherGrades: hasTeacherGrades,
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(child: content),
      bottomNavigationBar: const BottomNavigationDock(),
    );
  }

  void _ensureDockIndexSynced() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = ref.read(bottomNavIndexProvider.notifier);
      if (controller.state != 0) {
        controller.state = 0;
      }
    });
  }

  Widget _buildHomeScrollView({
    required BuildContext context,
    required User? user,
    required List<Course> teacherCourses,
    required List<Enrollment> enrollments,
    required EnrollmentsState enrollmentState,
    required AsyncValue<bool> hasStudentGrades,
    required AsyncValue<bool> hasTeacherGrades,
  }) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildWelcomeCard(context, user),
          const SizedBox(height: 24),
          _buildTeachingSection(
            context: context,
            courses: teacherCourses,
            onAddCourse: () => _openCourseCreation(context),
            hasTeacherGrades: hasTeacherGrades,
          ),
          const SizedBox(height: 24),
          _buildLearningSection(
            context: context,
            enrollments: enrollments,
            enrollmentState: enrollmentState,
            onJoinCourse: () => _openJoinCourse(context),
            hasStudentGrades: hasStudentGrades,
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildWelcomeCard(BuildContext context, User? user) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.goldAccent.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openAccountFromShortcut(context),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                InkWell(
                  onTap: () {},
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppTheme.goldAccent.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.goldAccent,
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.person,
                      size: 30,
                      color: AppTheme.goldAccent,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hola de nuevo',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user?.fullName.isNotEmpty == true
                            ? user!.fullName
                            : user?.email ?? 'usuario@courseven.com',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user?.email ?? '',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.7),
                            ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppTheme.goldAccent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 56, color: AppTheme.goldAccent),
            const SizedBox(height: 16),
            Text(
              'No pudimos cargar tus datos',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.7),
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _refreshHomeData(force: true),
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatIndicator(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String description,
    required int value,
    required Color accentColor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accentColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.65),
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  value.toString(),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: accentColor,
                      ),
                ),
              ),
              if (onTap != null)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.chevron_right,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.35),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeachingSection({
    required BuildContext context,
    required List<Course> courses,
    required VoidCallback onAddCourse,
    required AsyncValue<bool> hasTeacherGrades,
  }) {
    final sortedCourses = [...courses]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final activeCourses =
        sortedCourses.where((course) => course.isActive).toList();
    final previewCourses = activeCourses.take(5).toList();
    final activeCount = courses.where((c) => c.isActive).length;
    final inactiveCount = courses.length - activeCount;
    final totalCount = courses.length;
    // Determine whether to show the teacher dashboard button. If
    // teacherHasGrades is loading, we'll show a skeleton placeholder.
    final showGradesButton = hasTeacherGrades.maybeWhen(
      data: (value) => value,
      orElse: () => false,
    );
    final isGradesLoading = hasTeacherGrades.isLoading;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mi enseñanza',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Gestiona los cursos donde eres profesor',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.7),
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Column(
            children: [
              _buildStatIndicator(
                context,
                icon: Icons.play_circle_fill,
                title: 'Cursos activos',
                description: 'Impartiendo ahora',
                value: activeCount,
                accentColor: AppTheme.successGreen,
                onTap: () => _openTeacherCourses(context,
                    filter: CourseListFilter.active),
              ),
              const SizedBox(height: 8),
              _buildStatIndicator(
                context,
                icon: Icons.pause_circle_outline,
                title: 'Cursos inactivos',
                description: 'Material listo pero inactivo',
                value: inactiveCount,
                accentColor: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.7),
                onTap: () => _openTeacherCourses(
                  context,
                  filter: CourseListFilter.inactive,
                ),
              ),
              const SizedBox(height: 8),
              _buildStatIndicator(
                context,
                icon: Icons.all_inbox,
                title: 'Total de cursos',
                description: 'Incluye activos e inactivos',
                value: totalCount,
                accentColor: AppTheme.goldAccent,
                onTap: () =>
                    _openTeacherCourses(context, filter: CourseListFilter.all),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (previewCourses.isEmpty)
            _buildEmptyTeachingState(context)
          else ...[
            ListView.separated(
              itemCount: previewCourses.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, index) {
                final course = previewCourses[index];
                return _buildTeachingCourseCard(
                  ctx,
                  position: index + 1,
                  title: course.name,
                  subtitle: 'Creado ${_formatDate(course.createdAt)}',
                  joinCode: course.joinCode,
                  onTap: () => _openCourseDetail(
                    course.id,
                    isTeacherView: true,
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            _buildPreviewLimitNote(
              context,
              'Mostramos hasta 5 cursos activos recientes aquí.',
            ),
          ],
          const SizedBox(height: 16),
          // Teacher dashboard button: show loading skeleton, button or nothing.
          if (isGradesLoading) ...[
            _buildGradesButtonSkeleton(context),
            const SizedBox(height: 12),
          ] else if (showGradesButton) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _openTeacherGradesDashboard(context),
                icon: const Icon(Icons.insights_rounded),
                label: const Text('VER NOTAS DE ESTUDIANTES'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.goldAccent,
                  side: const BorderSide(color: AppTheme.goldAccent, width: 1.4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onAddCourse,
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('CREAR CURSO'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.goldAccent,
                foregroundColor: AppTheme.premiumBlack,
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyTeachingState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.goldAccent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_stories, color: AppTheme.goldAccent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aún no estás enseñando',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Usa "CREAR CURSO" para preparar tu primera clase.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.7),
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLearningSection({
    required BuildContext context,
    required List<Enrollment> enrollments,
    required EnrollmentsState enrollmentState,
    required VoidCallback onJoinCourse,
    required AsyncValue<bool> hasStudentGrades,
  }) {
    final sortedEnrollments = [...enrollments]
      ..sort((a, b) => b.enrolledAt.compareTo(a.enrolledAt));
    final activeEnrollments = <Enrollment>[];
    for (final enrollment in sortedEnrollments) {
      final course = enrollmentState.coursesCache[enrollment.courseId];
      final courseIsActive = course?.isActive ?? true;
      final canAccess = courseIsActive && enrollment.canAccessCourse;
      if (canAccess) {
        activeEnrollments.add(enrollment);
      }
    }

    final previewEnrollments = activeEnrollments.take(5).toList();
    final totalCount = enrollments.length;
    final activeCount = activeEnrollments.length;
    final inactiveCount = totalCount - activeCount;
    final showGradesButton = hasStudentGrades.maybeWhen(
      data: (value) => value,
      orElse: () => false,
    );
    final isGradesLoading = hasStudentGrades.isLoading;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mi aprendizaje',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Cursos en los que estás inscrito',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.7),
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Column(
            children: [
              _buildStatIndicator(
                context,
                icon: Icons.play_circle_fill,
                title: 'Cursos activos',
                description: 'Clases donde participas',
                value: activeCount,
                accentColor: AppTheme.successGreen,
                onTap: () => _openStudentCourses(
                  context,
                  filter: CourseListFilter.active,
                ),
              ),
              const SizedBox(height: 8),
              _buildStatIndicator(
                context,
                icon: Icons.pause_circle_outline,
                title: 'Cursos inactivos',
                description: 'Sin actividad reciente',
                value: inactiveCount,
                accentColor: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.7),
                onTap: () => _openStudentCourses(
                  context,
                  filter: CourseListFilter.inactive,
                ),
              ),
              const SizedBox(height: 8),
              _buildStatIndicator(
                context,
                icon: Icons.all_inbox,
                title: 'Total de cursos',
                description: 'Incluye activos e inactivos',
                value: totalCount,
                accentColor: AppTheme.goldAccent,
                onTap: () =>
                    _openStudentCourses(context, filter: CourseListFilter.all),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (previewEnrollments.isEmpty)
            _buildEmptyLearningState(context)
          else ...[
            ListView.separated(
              itemCount: previewEnrollments.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, index) {
                final enrollment = previewEnrollments[index];
                final course =
                    enrollmentState.coursesCache[enrollment.courseId];
                final teacher = course != null
                    ? enrollmentState.usersCache[course.teacherId]
                    : null;
                final teacherName = teacher?.fullName.trim() ?? '';
                final subtitle =
                    teacherName.isNotEmpty ? 'Profesor $teacherName' : null;

                final scheme = Theme.of(ctx).colorScheme;
                final chips = [
                  MetaChip(
                    icon: Icons.event_available_rounded,
                    label: 'Inscrito ${_formatDate(enrollment.enrolledAt)}',
                    color: scheme.onSurface.withValues(alpha: 0.85),
                  ),
                ];

                return _buildLearningCourseTile(
                  ctx,
                  position: index + 1,
                  title: course?.name ?? 'Curso sin nombre',
                  subtitle: subtitle,
                  chips: chips,
                  onTap: () => _handleStudentCourseTap(
                    enrollment,
                    enrollmentState,
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            _buildPreviewLimitNote(
              context,
              'Mostramos hasta 5 cursos activos donde participas.',
            ),
          ],
          const SizedBox(height: 16),
          if (isGradesLoading) ...[
            _buildGradesButtonSkeleton(context),
            const SizedBox(height: 12),
          ] else if (showGradesButton) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _openStudentGradesDashboard(context),
                icon: const Icon(Icons.insights_rounded),
                label: const Text('VER MIS NOTAS'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.goldAccent,
                  side:
                      const BorderSide(color: AppTheme.goldAccent, width: 1.4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onJoinCourse,
              icon: const Icon(Icons.login),
              label: const Text('UNIRME A UN CURSO'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.goldAccent,
                foregroundColor: AppTheme.premiumBlack,
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyLearningState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.goldAccent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.explore, color: AppTheme.goldAccent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aún no te has unido a cursos',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ingresa un código con "UNIRME A UN CURSO" para comenzar.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.7),
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGradesButtonSkeleton(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      height: 54,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colorScheme.outline.withValues(alpha: 0.2),
        ),
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.2),
      ),
    );
  }

  Widget _buildCourseEntryCard(
    BuildContext context, {
    required int position,
    required String title,
    String? subtitle,
    required IconData leadingIcon,
    required Color leadingColor,
    required List<Widget> chips,
    VoidCallback? onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;

    final leading = Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: leadingColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: leadingColor.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Icon(
        leadingIcon,
        color: leadingColor,
        size: 22,
      ),
    );

    return EntryCard(
      position: position,
      title: title,
      subtitle: subtitle,
      dragHandle: leading,
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: scheme.onSurface.withValues(alpha: 0.35),
        size: 22,
      ),
      chips: chips,
      onTap: onTap,
      showShadow: true,
    );
  }

  Widget _buildLearningCourseTile(
    BuildContext context, {
    required int position,
    required String title,
    String? subtitle,
    required List<Widget> chips,
    VoidCallback? onTap,
  }) {
    return _buildCourseEntryCard(
      context,
      position: position,
      title: title,
      subtitle: subtitle,
      leadingIcon: Icons.menu_book_rounded,
      leadingColor: AppTheme.goldAccent,
      chips: chips,
      onTap: onTap,
    );
  }

  Widget _buildTeachingCourseCard(
    BuildContext context, {
    required int position,
    required String title,
    required String subtitle,
    required String joinCode,
    VoidCallback? onTap,
  }) {
    final chips = [
      MetaChip(
        icon: Icons.vpn_key_rounded,
        label: joinCode,
        color: AppTheme.goldAccent,
      ),
    ];

    return _buildCourseEntryCard(
      context,
      position: position,
      title: title,
      subtitle: subtitle,
      leadingIcon: Icons.school_rounded,
      leadingColor: AppTheme.successGreen,
      chips: chips,
      onTap: onTap,
    );
  }

  Widget _buildPreviewLimitNote(BuildContext context, String message) {
    final color =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: color, height: 1.3),
          ),
        ),
      ],
    );
  }

  void _openTeacherCourses(
    BuildContext context, {
    CourseListFilter filter = CourseListFilter.all,
  }) {
    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (_) => TeacherCoursesPage(initialFilter: filter),
      ),
    )
        .then((_) {
      _refreshHomeData(force: true);
    });
  }

  void _openStudentCourses(
    BuildContext context, {
    CourseListFilter filter = CourseListFilter.all,
  }) {
    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (_) => StudentCoursesPage(initialFilter: filter),
      ),
    )
        .then((_) {
      _refreshHomeData(force: true);
    });
  }

  void _openStudentGradesDashboard(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const StudentGradesDashboardPage(),
      ),
    );
  }

  void _openTeacherGradesDashboard(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const TeacherGradesDashboardPage(),
      ),
    );
  }

  Future<void> _showPromptDialog({
    required BuildContext context,
    required String title,
    required String message,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(
            message,
            style: Theme.of(dialogContext)
                .textTheme
                .bodyMedium
                ?.copyWith(height: 1.3),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('ENTENDIDO'),
            ),
          ],
        );
      },
    );
  }
}
