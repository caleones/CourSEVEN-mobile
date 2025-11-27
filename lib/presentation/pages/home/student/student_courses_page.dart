import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/enrollment.dart';
import '../../../../domain/models/user.dart';
import '../../../providers/providers.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/bottom_navigation_dock.dart';
import '../../../widgets/common/common.dart';

import '../../common/hero_page_scaffold.dart';
import '../course_list_filter.dart';

class StudentCoursesPage extends ConsumerStatefulWidget {
  const StudentCoursesPage({
    super.key,
    this.initialFilter = CourseListFilter.all,
  });

  final CourseListFilter initialFilter;

  @override
  ConsumerState<StudentCoursesPage> createState() => _StudentCoursesPageState();
}

class _StudentCoursesPageState extends ConsumerState<StudentCoursesPage> {
  bool _hasInitialized = false;
  bool _isFetching = false;
  late CourseListFilter _currentFilter;
  bool _inactiveExpanded = false;

  @override
  void initState() {
    super.initState();
    _currentFilter = widget.initialFilter;
    _inactiveExpanded = widget.initialFilter == CourseListFilter.inactive;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bottomNavIndexProvider.notifier).state = -1;
      _ensureDataLoaded();
    });
  }

  Future<void> _ensureDataLoaded({bool force = false}) async {
    final user = ref.read(authNotifierProvider).user;
    if (user == null || _isFetching) return;
    if (!force && _hasInitialized) return;

    _isFetching = true;
    try {
      await ref
          .read(enrollmentNotifierProvider.notifier)
          .loadMyEnrollments(user.id);
      _hasInitialized = true;
    } finally {
      if (mounted) {
        setState(() {
          _isFetching = false;
        });
      } else {
        _isFetching = false;
      }
    }
  }

  void _updateFilter(CourseListFilter filter) {
    if (_currentFilter == filter) return;
    setState(() {
      _currentFilter = filter;
      if (filter == CourseListFilter.inactive) {
        _inactiveExpanded = true;
      }
    });
  }

  void _toggleInactiveSection() {
    setState(() {
      _inactiveExpanded = !_inactiveExpanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    final enrollmentState = ref.watch(enrollmentNotifierProvider);
    final enrollments = enrollmentState.enrollments;
    final isInitialLoading = enrollmentState.isLoading && !_hasInitialized;

    final split = _splitEnrollments(enrollments, enrollmentState);
    final activeCount = split.active.length;
    final inactiveCount = split.inactive.length;
    final totalCount = enrollments.length;

    final header = HeroHeaderCard(
      onBack: () => Navigator.of(context).maybePop(),
      subtitle: Text(
        'Mi aprendizaje',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.7),
            ),
      ),
      title: 'Todos mis cursos',
      description:
          'Explora tus cursos activos e inactivos con la misma experiencia visual del detalle.',
      pillTiles: [
        InfoPill(
          label: 'Activos',
          value: isInitialLoading ? '—' : activeCount.toString(),
          icon: Icons.play_circle_fill_rounded,
          accentColor: AppTheme.successGreen,
        ),
        InfoPill(
          label: 'Inactivos',
          value: isInitialLoading ? '—' : inactiveCount.toString(),
          icon: Icons.pause_circle_outline_rounded,
          accentColor: Theme.of(context).colorScheme.onSurface,
        ),
        InfoPill(
          label: 'Total',
          value: isInitialLoading ? '—' : totalCount.toString(),
          icon: Icons.all_inbox_rounded,
          accentColor: AppTheme.goldAccent,
        ),
      ],
    );

    final children = <Widget>[
      const SizedBox(height: 24),
      if (isInitialLoading) ...[
        const LinearProgressIndicator(),
        const SizedBox(height: 12),
        Text(
          'Cargando tus cursos…',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ] else
        _buildCoursesContent(
          context: context,
          enrollments: enrollments,
          state: enrollmentState,
        ),
      const SizedBox(height: 20),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
      body: SafeArea(
        child: HeroPageScaffold(
          header: header,
          onRefresh: () => _ensureDataLoaded(force: true),
          children: children,
        ),
      ),
    );
  }

  _EnrollmentsSplit _splitEnrollments(
    List<Enrollment> enrollments,
    EnrollmentsState state,
  ) {
    final active = <Enrollment>[];
    final inactive = <Enrollment>[];
    for (final enrollment in enrollments) {
      final course = state.coursesCache[enrollment.courseId];
      final courseActive = course?.isActive ?? true;
      final canAccess = courseActive && enrollment.canAccessCourse;
      if (canAccess) {
        active.add(enrollment);
      } else {
        inactive.add(enrollment);
      }
    }
    active.sort((a, b) => b.enrolledAt.compareTo(a.enrolledAt));
    inactive.sort((a, b) => b.enrolledAt.compareTo(a.enrolledAt));
    return _EnrollmentsSplit(active: active, inactive: inactive);
  }

  Widget _buildCoursesContent({
    required BuildContext context,
    required List<Enrollment> enrollments,
    required EnrollmentsState state,
  }) {
    final split = _splitEnrollments(enrollments, state);
    final active = split.active;
    final inactive = split.inactive;

    final showActive = _currentFilter != CourseListFilter.inactive;
    final showInactive = _currentFilter != CourseListFilter.active;

    final children = <Widget>[
      _buildFilterChips(context),
      if (_currentFilter != CourseListFilter.all) ...[
        const SizedBox(height: 8),
        Text(
          'Mostrando: ${_currentFilter.label.toLowerCase()}',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Theme.of(context).hintColor),
        ),
      ],
      const SizedBox(height: 16),
    ];

    if (showActive) {
      children.add(
        SectionHeading(
          title: 'Cursos activos',
          trailing: _CountPill(count: active.length),
          margin: const EdgeInsets.only(bottom: 12),
        ),
      );
      if (active.isEmpty) {
        children.add(
          const EmptyContentBanner(
            message:
                'Aún no tienes cursos activos. Únete con un código para empezar.',
            icon: Icons.menu_book_outlined,
          ),
        );
      } else {
        final entries = active.asMap().entries.toList();
        children.addAll(
          entries.map(
            (entry) {
              final i = entry.key;
              final enrollment = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _StudentCourseEntry(
                  position: i + 1,
                  title: state.coursesCache[enrollment.courseId]?.name ??
                      'Curso sin nombre',
                  teacherName: _teacherNameFor(enrollment.courseId),
                  enrolledDate: enrollment.enrolledAt,
                  isActive: true,
                  isSuspended: enrollment.isSuspended,
                ),
              );
            },
          ),
        );
      }
      if (showInactive) {
        children.add(const SizedBox(height: 24));
      }
    }

    if (showInactive) {
      children.add(_buildInactiveEnrollments(context, inactive, state));
    }

    if (!showActive && !showInactive) {
      children.add(
        const EmptyContentBanner(
          message: 'No hay cursos para mostrar con este filtro.',
          icon: Icons.filter_alt_off_outlined,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildFilterChips(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: CourseListFilter.values.map((filter) {
        final isSelected = _currentFilter == filter;
        return ChoiceChip(
          label: Text(filter.label),
          selected: isSelected,
          onSelected: (_) => _updateFilter(filter),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w600,
            color: isSelected
                ? theme.colorScheme.onSurface
                : theme.colorScheme.onSurface.withValues(alpha: 0.7),
          ),
          selectedColor: AppTheme.goldAccent.withValues(alpha: 0.2),
          side: BorderSide(
            color:
                AppTheme.goldAccent.withValues(alpha: isSelected ? 0.6 : 0.3),
          ),
          backgroundColor:
              theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        );
      }).toList(),
    );
  }

  Widget _buildInactiveEnrollments(
    BuildContext context,
    List<Enrollment> inactive,
    EnrollmentsState state,
  ) {
    final count = inactive.length;
    final subtitle =
        count == 0 ? 'No hay cursos inactivos' : 'Cursos archivados o en pausa';
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _toggleInactiveSection,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: scheme.outline.withValues(alpha: 0.12),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _inactiveExpanded ? Icons.expand_less : Icons.expand_more,
                  color: AppTheme.goldAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cursos inactivos ($count)',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurface.withValues(alpha: 0.6),
                            ),
                      ),
                    ],
                  ),
                ),
                _CountPill(
                  count: count,
                  color: scheme.primary,
                ),
              ],
            ),
          ),
        ),
        if (_inactiveExpanded) ...[
          const SizedBox(height: 16),
          if (inactive.isEmpty)
            const EmptyContentBanner(
              message: 'No hay cursos inactivos por ahora.',
              icon: Icons.history_toggle_off_outlined,
            )
          else
            ...inactive.asMap().entries.map(
              (entry) {
                final i = entry.key;
                final enrollment = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _StudentCourseEntry(
                    position: i + 1,
                    title: state.coursesCache[enrollment.courseId]?.name ??
                        'Curso sin nombre',
                    teacherName: _teacherNameFor(enrollment.courseId),
                    enrolledDate: enrollment.enrolledAt,
                    isActive: false,
                    isSuspended: enrollment.isSuspended,
                  ),
                );
              },
            ),
        ],
      ],
    );
  }

  String _teacherNameFor(String courseId) {
    final state = ref.read(enrollmentNotifierProvider);
    final course = state.coursesCache[courseId];
    if (course == null) return 'Profesor no disponible';
    final User? teacher = state.usersCache[course.teacherId];
    final name = teacher?.fullName.trim();
    if (name != null && name.isNotEmpty) {
      return 'Profesor $name';
    }
    return 'Profesor sin nombre';
  }
}

class _EnrollmentsSplit {
  final List<Enrollment> active;
  final List<Enrollment> inactive;

  const _EnrollmentsSplit({
    required this.active,
    required this.inactive,
  });
}

class _StudentCourseEntry extends StatelessWidget {
  final int position;
  final String title;
  final String teacherName;
  final DateTime enrolledDate;
  final bool isActive;
  final bool isSuspended;

  const _StudentCourseEntry({
    required this.position,
    required this.title,
    required this.teacherName,
    required this.enrolledDate,
    required this.isActive,
    required this.isSuspended,
  });

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final String statusLabel;
    late final IconData statusIcon;

    if (isSuspended) {
      color = Colors.orangeAccent;
      statusLabel = 'Suspendido';
      statusIcon = Icons.block_rounded;
    } else if (isActive) {
      color = AppTheme.goldAccent;
      statusLabel = 'Activo';
      statusIcon = Icons.play_circle_fill_rounded;
    } else {
      color = Colors.grey;
      statusLabel = 'Inactivo';
      statusIcon = Icons.pause_circle_outline_rounded;
    }

    final subtitle = '$teacherName • Inscrito el ${_formatDate(enrolledDate)}';

    return EntryCard(
      position: position,
      title: title,
      subtitle: subtitle,
      trailing: _StatusPill(label: statusLabel, color: color),
      chips: [
        MetaChip(
          icon: statusIcon,
          label: isSuspended
              ? 'Acceso suspendido'
              : isActive
                  ? 'Curso activo'
                  : 'Curso en pausa',
          color: color,
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final d = date.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusPill({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final int count;
  final Color? color;

  const _CountPill({required this.count, this.color});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pillColor = color ?? scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: pillColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          color: pillColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
