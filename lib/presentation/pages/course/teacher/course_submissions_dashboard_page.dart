import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../domain/models/course.dart';
import '../../../../domain/use_cases/task_submission/get_course_submissions_overview_use_case.dart';
import '../../../providers/providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/bottom_navigation_dock.dart';
import '../../common/common.dart';
import '../../../widgets/common/common.dart';
import '../../task/task_submissions_list_page.dart';

class CourseSubmissionsDashboardPage extends ConsumerStatefulWidget {
  final Course course;

  const CourseSubmissionsDashboardPage({super.key, required this.course});

  @override
  ConsumerState<CourseSubmissionsDashboardPage> createState() =>
      _CourseSubmissionsDashboardPageState();
}

class _CourseSubmissionsDashboardPageState
    extends ConsumerState<CourseSubmissionsDashboardPage> {
  bool _isLoading = true;
  String? _error;
  CourseSubmissionsOverview? _overview;

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  Future<void> _loadOverview() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      debugPrint(
          'Loading submissions overview for course \${widget.course.id}');
      final useCase = ref.read(getCourseSubmissionsOverviewUseCaseProvider);
      final result = await useCase.execute(courseId: widget.course.id);
      if (!mounted) return;
      setState(() {
        _overview = result;
        _isLoading = false;
      });
      debugPrint(
          'Loaded submissions overview: pending=\${_overview?.pendingCount}, graded=\${_overview?.gradedCount}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
      debugPrint('Error loading submissions overview: $_error');
    }
  }

  void _openSubmissionsList(SubmissionTaskOverview overview) {
    final learningSpace = overview.learningSpace;
    if (learningSpace == null) return;
    debugPrint('Opening submissions list for task \${overview.task.title}');
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TaskSubmissionsListPage(
          course: widget.course,
          learningSpace: learningSpace,
          task: overview.task,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = widget.course.name;

    Widget header = HeroHeaderCard(
      onBack: () => Navigator.of(context).maybePop(),
      subtitle: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(color: scheme.onSurface.withValues(alpha: 0.7)),
      ),
      title: 'Calificar tareas',
      description:
          'Revisa rápidamente las tareas entregadas y pendientes por calificar.',
      pillTiles: [
        InfoPill(
          label: 'Pendientes',
          value: _overview != null ? '${_overview!.pendingCount}' : '—',
          icon: Icons.pending_actions_rounded,
          accentColor: AppTheme.goldAccent,
        ),
        InfoPill(
          label: 'Calificadas',
          value: _overview != null ? '${_overview!.gradedCount}' : '—',
          icon: Icons.check_circle_rounded,
          accentColor: AppTheme.successGreen,
        ),
      ],
    );

    List<Widget> children = [];
    children.add(const SizedBox(height: 24));
    if (_isLoading) {
      children.add(const LinearProgressIndicator());
      children.add(const SizedBox(height: 12));
      children.add(Text(
        'Cargando tareas…',
        style: Theme.of(context).textTheme.bodyMedium,
      ));
    } else if (_error != null) {
      children.add(
        _DashboardError(
          message: 'No pudimos cargar las tareas. Intenta nuevamente.',
          onRetry: _loadOverview,
        ),
      );
    } else if (_overview == null || !_overview!.hasTasks) {
      children.add(const _DashboardEmpty());
    } else {
      final pending = _overview!.tasks.where((t) => t.needsGrading).toList();
      final graded = _overview!.tasks.where((t) => !t.needsGrading).toList();
      children.add(_buildTasksSection(
        context,
        title: 'Por calificar',
        subtitle: 'Tareas con entregas pendientes por nota del docente',
        tasks: pending,
        onTap: _openSubmissionsList,
      ));
      children.add(const SizedBox(height: 18));
      children.add(_buildTasksSection(
        context,
        title: 'Calificadas',
        subtitle: 'Tareas con todas las entregas calificadas',
        tasks: graded,
        onTap: null,
      ));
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

  Widget _buildTasksSection(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<SubmissionTaskOverview> tasks,
    required void Function(SubmissionTaskOverview)? onTap,
  }) {
    final count = tasks.length;
    return SectionCard(
      title: title,
      subtitle: subtitle,
      count: count,
      countSuffix: 'tareas',
      child: tasks.isEmpty
          ? const EmptyContentBanner(
              icon: Icons.inbox_rounded,
              message: 'No hay tareas en esta categoría.',
            )
          : Column(
              children: [
                for (var i = 0; i < tasks.length; i++)
                  Padding(
                    padding:
                        EdgeInsets.only(bottom: i == tasks.length - 1 ? 0 : 12),
                    child: _SubmissionTaskTile(
                      overview: tasks[i],
                      isClickable: onTap != null,
                      onTap: onTap != null ? () => onTap!(tasks[i]) : null,
                    ),
                  ),
              ],
            ),
    );
  }
}

class _SubmissionTaskTile extends StatelessWidget {
  final SubmissionTaskOverview overview;
  final bool isClickable;
  final VoidCallback? onTap;

  const _SubmissionTaskTile({
    required this.overview,
    required this.isClickable,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final task = overview.task;
    final spaceName = overview.learningSpace?.name ?? 'Espacio desconocido';
    final ungraded = overview.ungradedSubmissions;
    final total = overview.totalSubmissions;
    final ungradedLabel = ungraded > 0 ? '$ungraded sin nota' : 'Completo';
    final ungradedColor =
        ungraded > 0 ? AppTheme.goldAccent : AppTheme.successGreen;
    return InkWell(
      onTap: isClickable ? onTap : null,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: cs.outline.withValues(alpha: 0.1),
          ),
        ),
        child: Row(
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
                    task.title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    spaceName,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.6),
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
                  '$total env.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.65),
                      ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: ungradedColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    ungradedLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: ungradedColor,
                        ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _DashboardError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: onRetry,
              child: const Text('REINTENTAR'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardEmpty extends StatelessWidget {
  const _DashboardEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          Icon(
            Icons.inbox_rounded,
            size: 56,
            color:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            'No hay tareas con entregas',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
