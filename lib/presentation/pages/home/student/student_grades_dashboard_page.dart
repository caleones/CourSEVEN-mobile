import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../domain/use_cases/task_student_grade/get_student_grades_overview_use_case.dart';

import '../../../providers/providers.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/bottom_navigation_dock.dart';
import '../../common/common.dart';
import '../../../widgets/common/common.dart';

enum GradeListFilter {
  all,
  withPeer,
  withoutPeer,
}

extension GradeListFilterX on GradeListFilter {
  String get label {
    switch (this) {
      case GradeListFilter.all:
        return 'Todas';
      case GradeListFilter.withPeer:
        return 'Con peer review';
      case GradeListFilter.withoutPeer:
        return 'Solo docente';
    }
  }
}

class StudentGradesDashboardPage extends ConsumerStatefulWidget {
  const StudentGradesDashboardPage({super.key});

  @override
  ConsumerState<StudentGradesDashboardPage> createState() =>
      _StudentGradesDashboardPageState();
}

class _StudentGradesDashboardPageState
    extends ConsumerState<StudentGradesDashboardPage> {
  final DateFormat _dateFormatter = DateFormat('d MMM yyyy', 'es');
  bool _isLoading = true;
  String? _error;
  StudentGradesOverview? _overview;
  GradeListFilter _currentFilter = GradeListFilter.all;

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
      final useCase = ref.read(getStudentGradesOverviewUseCaseProvider);
      final result = await useCase.execute(studentId: user.id);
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

  void _updateFilter(GradeListFilter filter) {
    if (_currentFilter == filter) return;
    setState(() {
      _currentFilter = filter;
    });
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    final header = _buildHeader(context, overview);

    final children = <Widget>[];
    children.add(const SizedBox(height: 24));

    if (_isLoading) {
      children.add(const LinearProgressIndicator());
      children.add(const SizedBox(height: 12));
      children.add(
        Text(
          'Cargando tus notas…',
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
      children.add(_buildPeerReviewSection(context, overview));

      if (overview.topPerformance != null || overview.needsAttention != null) {
        children.add(const SizedBox(height: 18));
        children.add(_buildHighlightsSection(context, overview));
      }

      children.add(const SizedBox(height: 18));
      children.add(_buildGradesList(context, overview));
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
    StudentGradesOverview? overview,
  ) {
    final cs = Theme.of(context).colorScheme;
    final avgFinal =
        overview != null ? _formatGrade(overview.averageFinalGrade) : '—';
    final avgTeacher =
        overview != null ? _formatGrade(overview.averageTeacherGrade) : '—';
    final avgPeer =
        overview != null ? _formatGrade(overview.averagePeerGrade) : '—';
    final tasks = overview != null ? overview.gradedTasksCount.toString() : '—';

    return HeroHeaderCard(
      onBack: () => Navigator.of(context).maybePop(),
      subtitle: Text(
        'Dashboard académico',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: cs.onSurface.withValues(alpha: 0.7),
            ),
      ),
      title: 'Mis notas',
      description:
          'Consulta tu promedio general, el aporte del peer review y el detalle por tarea.',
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
          value: tasks,
          icon: Icons.fact_check_rounded,
          accentColor: cs.secondary,
        ),
      ],
    );
  }

  Widget _buildSummarySection(
    BuildContext context,
    StudentGradesOverview overview,
  ) {
    final cs = Theme.of(context).colorScheme;

    return SectionCard(
      title: 'Resumen general',
      subtitle: 'Promedios de tus tareas calificadas (escala 0 a 5)',
      leadingIcon: Icons.insights_rounded,
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          InfoPill(
            label: 'Promedio final',
            value: _formatGrade(overview.averageFinalGrade),
            icon: Icons.auto_graph_rounded,
            accentColor: AppTheme.goldAccent,
          ),
          InfoPill(
            label: 'Promedio docente',
            value: _formatGrade(overview.averageTeacherGrade),
            icon: Icons.school_rounded,
            accentColor: AppTheme.successGreen,
          ),
          InfoPill(
            label: 'Promedio peer',
            value: _formatGrade(overview.averagePeerGrade),
            icon: Icons.groups_2_rounded,
            accentColor: cs.primary,
          ),
          InfoPill(
            label: 'Tareas evaluadas',
            value: overview.gradedTasksCount.toString(),
            icon: Icons.fact_check_rounded,
            accentColor: cs.secondary,
          ),
        ],
      ),
    );
  }

  Widget _buildPeerReviewSection(
    BuildContext context,
    StudentGradesOverview overview,
  ) {
    final cs = Theme.of(context).colorScheme;
    final snapshots = overview.snapshots;

    if (snapshots.isEmpty) {
      return const SizedBox.shrink();
    }

    int withPeerComponent = 0;
    int withoutPeerComponent = 0;
    int withPeerEnabled = 0;
    double sumTeacherRatio = 0;
    double sumPeerRatio = 0;
    int ratioCount = 0;

    for (final snapshot in snapshots) {
      final grade = snapshot.grade;
      final task = snapshot.task;

      if (grade.hasPeerContribution) {
        withPeerComponent++;
      } else {
        withoutPeerComponent++;
      }

      if (task != null) {
        if (task.requiresPeerReview) {
          withPeerEnabled++;
        }
        sumTeacherRatio += task.teacherRatio;
        sumPeerRatio += task.peerRatio;
        ratioCount++;
      }
    }

    final avgTeacherRatio =
        ratioCount == 0 ? 0.0 : (sumTeacherRatio / ratioCount);
    final avgPeerRatio = ratioCount == 0 ? 0.0 : (sumPeerRatio / ratioCount);

    String formatPercent(double value) => '${value.toStringAsFixed(0)}%';

    return SectionCard(
      title: 'Docente y peer review',
      subtitle: 'Cómo se distribuye tu calificación entre profesor y pares',
      leadingIcon: Icons.groups_3_rounded,
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          InfoPill(
            label: 'Peso docente prom.',
            value: formatPercent(avgTeacherRatio),
            icon: Icons.school_rounded,
            accentColor: AppTheme.successGreen,
          ),
          InfoPill(
            label: 'Peso peer prom.',
            value: formatPercent(avgPeerRatio),
            icon: Icons.groups_2_rounded,
            accentColor: cs.primary,
          ),
          InfoPill(
            label: 'Con peer activo',
            value: withPeerComponent.toString(),
            icon: Icons.group_work_rounded,
            accentColor: AppTheme.goldAccent,
          ),
          InfoPill(
            label: 'Solo docente',
            value: withoutPeerComponent.toString(),
            icon: Icons.person_rounded,
            accentColor: cs.onSurface,
          ),
          InfoPill(
            label: 'Tareas con peer',
            value: withPeerEnabled.toString(),
            icon: Icons.rate_review_rounded,
            accentColor: cs.secondary,
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightsSection(
    BuildContext context,
    StudentGradesOverview overview,
  ) {
    final children = <Widget>[];
    final best = overview.topPerformance;
    final needsHelp = overview.needsAttention;

    if (best != null) {
      children.add(
        _HighlightCard(
          title: 'Mejor desempeño',
          snapshot: best,
          icon: Icons.workspace_premium_rounded,
          accentColor: AppTheme.successGreen,
          dateFormatter: _dateFormatter,
        ),
      );
    }

    if (needsHelp != null) {
      if (children.isNotEmpty) {
        children.add(const SizedBox(height: 12));
      }
      children.add(
        _HighlightCard(
          title: 'Necesita atención',
          snapshot: needsHelp,
          icon: Icons.flag_circle_rounded,
          accentColor: Theme.of(context).colorScheme.error,
          dateFormatter: _dateFormatter,
        ),
      );
    }

    return SectionCard(
      title: 'Destacados',
      subtitle:
          'Actividades que resaltan tu progreso y oportunidades de mejora',
      leadingIcon: Icons.star_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildGradesList(
    BuildContext context,
    StudentGradesOverview overview,
  ) {
    final filteredSnapshots = overview.snapshots.where((snapshot) {
      switch (_currentFilter) {
        case GradeListFilter.all:
          return true;
        case GradeListFilter.withPeer:
          return snapshot.grade.hasPeerContribution;
        case GradeListFilter.withoutPeer:
          return !snapshot.grade.hasPeerContribution;
      }
    }).toList();

    return SectionCard(
      title: 'Detalle por tarea',
      subtitle: 'Explora cada calificación según su origen y contexto',
      leadingIcon: Icons.list_alt_rounded,
      count: filteredSnapshots.length,
      countSuffix: 'tareas',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildGradesFilterChips(context),
          const SizedBox(height: 12),
          if (filteredSnapshots.isEmpty)
            const EmptyContentBanner(
              icon: Icons.filter_alt_off_rounded,
              message:
                  'No hay tareas para mostrar con este filtro. Prueba con otra vista.',
            )
          else
            ...filteredSnapshots.map(
              (snapshot) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _GradeTile(
                  snapshot: snapshot,
                  dateFormatter: _dateFormatter,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGradesFilterChips(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: GradeListFilter.values.map((filter) {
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

  String _formatGrade(double value) {
    final normalized = value.isNaN ? 0 : value;
    final hasDecimals = (normalized * 10).roundToDouble() % 10 != 0;
    return hasDecimals
        ? normalized.toStringAsFixed(1)
        : normalized.toStringAsFixed(0);
  }
}

class _HighlightCard extends StatelessWidget {
  const _HighlightCard({
    required this.title,
    required this.snapshot,
    required this.icon,
    required this.accentColor,
    required this.dateFormatter,
  });

  final String title;
  final StudentGradeSnapshot snapshot;
  final IconData icon;
  final Color accentColor;
  final DateFormat dateFormatter;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final grade = snapshot.grade.finalGrade;
    final dateLabel =
        dateFormatter.format(snapshot.grade.calculatedAt.toLocal());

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
                      snapshot.taskTitle,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    Text(
                      '${snapshot.courseName} • ${snapshot.learningSpaceName}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.6)),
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
                    ?.copyWith(fontWeight: FontWeight.w800, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: LinearProgressIndicator(
                    value: (grade / 5).clamp(0.0, 1.0),
                    minHeight: 8,
                    color: accentColor,
                    backgroundColor: accentColor.withValues(alpha: 0.15),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              MetaChip(
                icon: Icons.calendar_month_rounded,
                label: dateLabel,
                color: accentColor,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GradeTile extends StatelessWidget {
  const _GradeTile({
    required this.snapshot,
    required this.dateFormatter,
  });

  final StudentGradeSnapshot snapshot;
  final DateFormat dateFormatter;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final teacher = snapshot.grade.teacherComponent;
    final peer = snapshot.grade.peerComponent;
    final finalGrade = snapshot.grade.finalGrade;
    final progress = (finalGrade / 5).clamp(0.0, 1.0);
    final dateLabel =
        dateFormatter.format(snapshot.grade.calculatedAt.toLocal());
    final task = snapshot.task;
    final isGroupTask = task?.isGroupTask ?? false;
    final requiresPeer = task?.requiresPeerReview ?? false;
    final teacherRatio = task?.teacherRatio;
    final peerRatio = task?.peerRatio;

    final teacherLabel = teacherRatio != null && teacherRatio > 0
        ? 'Profesor (${teacherRatio.toStringAsFixed(0)}%)'
        : 'Profesor';
    final peerLabel = peerRatio != null && peerRatio > 0
        ? 'Peer review (${peerRatio.toStringAsFixed(0)}%)'
        : 'Peer review';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outline.withValues(alpha: 0.08)),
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
                      snapshot.taskTitle,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${snapshot.courseName} • ${snapshot.learningSpaceName}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.65)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    finalGrade.toStringAsFixed(1),
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'de 5.0',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: cs.onSurface.withValues(alpha: 0.6)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (task != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                MetaChip(
                  icon:
                      isGroupTask ? Icons.groups_rounded : Icons.person_rounded,
                  label: isGroupTask ? 'Tarea grupal' : 'Tarea individual',
                ),
                if (requiresPeer)
                  MetaChip(
                    icon: Icons.rate_review_rounded,
                    label: snapshot.grade.hasPeerContribution
                        ? 'Peer review aplicado'
                        : 'Peer review en curso',
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              color: AppTheme.goldAccent,
              backgroundColor: cs.primary.withValues(alpha: 0.1),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: InfoPill(
                  label: teacherLabel,
                  value: teacher.toStringAsFixed(1),
                  icon: Icons.school_rounded,
                  accentColor: AppTheme.successGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InfoPill(
                  label: peerLabel,
                  value: peer.toStringAsFixed(1),
                  icon: Icons.groups_2_rounded,
                  accentColor: cs.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          MetaChip(
            icon: Icons.calendar_month_rounded,
            label: dateLabel,
          ),
        ],
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 48, color: cs.error),
          const SizedBox(height: 12),
          Text(
            'No pudimos cargar tus notas',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: cs.onSurface.withValues(alpha: 0.7)),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('REINTENTAR'),
          ),
        ],
      ),
    );
  }
}

class _DashboardEmpty extends StatelessWidget {
  const _DashboardEmpty();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: EmptyContentBanner(
        icon: Icons.insights_rounded,
        message:
            'Aún no hay notas disponibles. Te avisaremos cuando tus entregas se califiquen. Sigue colaborando y vuelve pronto.',
      ),
    );
  }
}
