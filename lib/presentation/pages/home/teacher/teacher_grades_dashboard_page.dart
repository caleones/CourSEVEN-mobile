import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../domain/use_cases/task_student_grade/get_teacher_grades_overview_use_case.dart';

import '../../../providers/providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/bottom_navigation_dock.dart';
import '../../common/common.dart';
import '../../../widgets/common/common.dart';

enum TaskDashboardFilter {
  all,
  withPeer,
  withoutPeer,
}

extension TaskDashboardFilterX on TaskDashboardFilter {
  String get label {
    switch (this) {
      case TaskDashboardFilter.all:
        return 'Todas';
      case TaskDashboardFilter.withPeer:
        return 'Con peer review';
      case TaskDashboardFilter.withoutPeer:
        return 'Solo docente';
    }
  }
}

/// Dashboard page for teachers to view aggregated grades across their courses and tasks.
class TeacherGradesDashboardPage extends ConsumerStatefulWidget {
  const TeacherGradesDashboardPage({super.key});

  @override
  ConsumerState<TeacherGradesDashboardPage> createState() =>
      _TeacherGradesDashboardPageState();
}

class _TeacherGradesDashboardPageState
    extends ConsumerState<TeacherGradesDashboardPage> {
  final DateFormat _dateFormatter = DateFormat('d MMM yyyy', 'es');
  bool _isLoading = true;
  String? _error;
  TeacherGradesOverview? _overview;
  TaskDashboardFilter _currentFilter = TaskDashboardFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(bottomNavIndexProvider.notifier).state = -1;
      _loadOverview();
    });
  }

  Future<void> _loadOverview() async {
    final user = ref.read(authNotifierProvider).user;
    if (user == null) {
      if (mounted) {
        setState(() {
          _error = 'No pudimos validar tu sesión.';
          _isLoading = false;
        });
      }
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final useCase = ref.read(getTeacherGradesOverviewUseCaseProvider);
      final result = await useCase.execute(teacherId: user.id);
      if (!mounted) return;
      setState(() {
        _overview = result;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _updateFilter(TaskDashboardFilter filter) {
    if (_currentFilter == filter) return;
    setState(() {
      _currentFilter = filter;
    });
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    final header = _buildHeader(context, overview);

    final List<Widget> children = <Widget>[];
    children.add(const SizedBox(height: 24));

    if (_isLoading) {
      children.add(const LinearProgressIndicator());
      children.add(const SizedBox(height: 12));
      children.add(
        Text(
          'Cargando notas…',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    } else if (_error != null) {
      children.add(
        _DashboardError(
          message: _error!,
          onRetry: _loadOverview,
        ),
      );
    } else if (overview == null || !overview.hasGrades) {
      children.add(const _DashboardEmpty());
    } else {
      children.add(_buildSummarySection(context, overview));
      children.add(const SizedBox(height: 18));
      if (overview.topPerformance != null || overview.needsAttention != null) {
        children.add(_buildHighlightsSection(context, overview));
        children.add(const SizedBox(height: 18));
      }
      children.add(_buildTasksList(context, overview));
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
      body: SafeArea(
        child: HeroPageScaffold(
          header: header,
          onRefresh: _loadOverview,
          children: children,
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    TeacherGradesOverview? overview,
  ) {
    final cs = Theme.of(context).colorScheme;
    final avgFinal = overview != null
        ? _formatGrade(overview.averageFinalGrade)
        : '—';
    final avgTeacher = overview != null
        ? _formatGrade(overview.averageTeacherGrade)
        : '—';
    final avgPeer = overview != null
        ? _formatGrade(overview.averagePeerGrade)
        : '—';
    final tasksCount = overview != null
        ? overview.gradedTasksCount.toString()
        : '—';

    return HeroHeaderCard(
      onBack: () => Navigator.of(context).maybePop(),
      subtitle: Text(
        'Dashboard docente',
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(color: cs.onSurface.withValues(alpha: 0.7)),
      ),
      title: 'Notas de mis estudiantes',
      description:
          'Visualiza el desempeño de tus cursos y tareas en un solo lugar.',
      pillTiles: [
        InfoPill(
          label: 'Final',
          value: avgFinal,
          icon: Icons.auto_graph_rounded,
          accentColor: AppTheme.goldAccent,
        ),
        InfoPill(
          label: 'Docente',
          value: avgTeacher,
          icon: Icons.school_rounded,
          accentColor: AppTheme.successGreen,
        ),
        InfoPill(
          label: 'Peer',
          value: avgPeer,
          icon: Icons.groups_2_rounded,
          accentColor: cs.primary,
        ),
        InfoPill(
          label: 'Tareas',
          value: tasksCount,
          icon: Icons.fact_check_rounded,
          accentColor: cs.secondary,
        ),
      ],
    );
  }

  Widget _buildSummarySection(
    BuildContext context,
    TeacherGradesOverview overview,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.goldAccent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Resumen general',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Promedio global de las tareas evaluadas',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cs.onSurface.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSummaryItem(
                context,
                label: 'Final',
                value: _formatGrade(overview.averageFinalGrade),
                color: AppTheme.goldAccent,
              ),
              _buildSummaryItem(
                context,
                label: 'Docente',
                value: _formatGrade(overview.averageTeacherGrade),
                color: AppTheme.successGreen,
              ),
              _buildSummaryItem(
                context,
                label: 'Peer',
                value: _formatGrade(overview.averagePeerGrade),
                color: cs.primary,
              ),
              _buildSummaryItem(
                context,
                label: 'Tareas',
                value: overview.gradedTasksCount.toString(),
                color: cs.secondary,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(
    BuildContext context, {
    required String label,
    required String value,
    required Color color,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700, color: color),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.6),
              ),
        ),
      ],
    );
  }

  Widget _buildHighlightsSection(
    BuildContext context,
    TeacherGradesOverview overview,
  ) {
    final cs = Theme.of(context).colorScheme;
    final top = overview.topPerformance;
    final low = overview.needsAttention;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeading(
          title: 'Destacados',
          subtitle:
              'Tareas con mayor y menor promedio final en tus cursos',
        ),
        const SizedBox(height: 12),
        if (top != null)
          _TeacherHighlightCard(
            title: 'Mejor desempeño',
            aggregate: top,
            icon: Icons.arrow_upward_rounded,
            accentColor: AppTheme.successGreen,
            dateFormatter: _dateFormatter,
          ),
        if (top != null && low != null) const SizedBox(height: 12),
        if (low != null)
          _TeacherHighlightCard(
            title: 'Requiere atención',
            aggregate: low,
            icon: Icons.arrow_downward_rounded,
            accentColor: cs.error,
            dateFormatter: _dateFormatter,
          ),
      ],
    );
  }

  Widget _buildTasksList(
    BuildContext context,
    TeacherGradesOverview overview,
  ) {
    // Filter tasks according to selected filter.
    final filtered = overview.aggregates.where((agg) {
      switch (_currentFilter) {
        case TaskDashboardFilter.all:
          return true;
        case TaskDashboardFilter.withPeer:
          // Consider tasks where peer ratio > 0.
          return agg.task.peerRatio > 0;
        case TaskDashboardFilter.withoutPeer:
          return agg.task.peerRatio <= 0;
      }
    }).toList();
    return SectionCard(
      title: 'Detalle por tarea',
      subtitle: 'Promedios por cada tarea y su contexto',
      leadingIcon: Icons.list_alt_rounded,
      count: filtered.length,
      countSuffix: 'tareas',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTasksFilterChips(context),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const EmptyContentBanner(
              icon: Icons.filter_alt_off_rounded,
              message:
                  'No hay tareas para mostrar con este filtro. Prueba con otra vista.',
            )
          else
            ...filtered.map(
              (agg) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TaskAggregateTile(
                  aggregate: agg,
                  dateFormatter: _dateFormatter,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTasksFilterChips(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: TaskDashboardFilter.values.map((filter) {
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
            color: AppTheme.goldAccent
                .withValues(alpha: isSelected ? 0.6 : 0.3),
          ),
          backgroundColor: theme.colorScheme.surfaceContainerHighest
              .withValues(alpha: 0.3),
        );
      }).toList(),
    );
  }

  String _formatGrade(double value) {
    final normalized = value.isNaN ? 0 : value;
    final hasDecimals = (normalized * 10).roundToDouble() % 10 != 0;
    return hasDecimals
        ? normalized.toStringAsFixed(1)
        : normalized.toStringAsFixed(0);
  }
}

class _TeacherHighlightCard extends StatelessWidget {
  const _TeacherHighlightCard({
    required this.title,
    required this.aggregate,
    required this.icon,
    required this.accentColor,
    required this.dateFormatter,
  });
  final String title;
  final TaskGradeAggregates aggregate;
  final IconData icon;
  final Color accentColor;
  final DateFormat dateFormatter;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final grade = aggregate.averageFinalGrade;
    final dateLabel = dateFormatter.format(
        aggregate.task.createdAt.toLocal());
    final courseName = aggregate.course?.name ?? 'Curso sin nombre';
    final spaceName = aggregate.learningSpace?.name ?? 'Espacio sin nombre';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accentColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: accentColor.withValues(alpha: 0.15),
                child: Icon(icon, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      aggregate.task.title,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    Text(
                      '$courseName • $spaceName',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurface.withValues(alpha: 0.6),
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                grade.toStringAsFixed(1),
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(
                        fontWeight: FontWeight.w800, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Creada el $dateLabel',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurface.withValues(alpha: 0.5),
                ),
          ),
        ],
      ),
    );
  }
}

class _TaskAggregateTile extends StatelessWidget {
  const _TaskAggregateTile({
    required this.aggregate,
    required this.dateFormatter,
  });
  final TaskGradeAggregates aggregate;
  final DateFormat dateFormatter;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final courseName = aggregate.course?.name ?? 'Curso sin nombre';
    final spaceName = aggregate.learningSpace?.name ?? 'Espacio sin nombre';
    final dateLabel = dateFormatter.format(
        aggregate.task.createdAt.toLocal());
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outline.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.assignment_rounded,
                color: cs.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      aggregate.task.title,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$courseName • $spaceName',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurface.withValues(alpha: 0.6),
                          ),
                    ),
                    Text(
                      'Creada el $dateLabel',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurface.withValues(alpha: 0.45),
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    aggregate.averageFinalGrade.toStringAsFixed(1),
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.goldAccent),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _smallChip(
                        context,
                        label: 'D: ${aggregate.averageTeacherGrade.toStringAsFixed(1)}',
                        color: AppTheme.successGreen,
                      ),
                      const SizedBox(width: 4),
                      _smallChip(
                        context,
                        label: 'P: ${aggregate.averagePeerGrade.toStringAsFixed(1)}',
                        color: cs.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallChip(BuildContext context,
      {required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.error_outline_rounded,
          color: cs.error,
          size: 32,
        ),
        const SizedBox(height: 12),
        Text(
          'No se pudo cargar el dashboard',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          message,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      ],
    );
  }
}

class _DashboardEmpty extends StatelessWidget {
  const _DashboardEmpty();
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.insights_rounded,
          color: cs.primary,
          size: 48,
        ),
        const SizedBox(height: 12),
        Text(
          'Sin notas por ahora',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Aún no tienes tareas calificadas de tus estudiantes.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
        ),
      ],
    );
  }
}