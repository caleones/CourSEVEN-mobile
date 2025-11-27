import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../domain/models/course.dart';
import '../../../../domain/use_cases/task_peer_review/get_course_peer_reviews_overview_use_case.dart';
import '../../../providers/providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/bottom_navigation_dock.dart';
import '../../common/common.dart';
import '../../../widgets/common/common.dart';
import '../../task/peer_review_detail_page.dart';

class CoursePeerReviewsPage extends ConsumerStatefulWidget {
  final Course course;
  const CoursePeerReviewsPage({super.key, required this.course});

  @override
  ConsumerState<CoursePeerReviewsPage> createState() =>
      _CoursePeerReviewsPageState();
}

class _CoursePeerReviewsPageState
    extends ConsumerState<CoursePeerReviewsPage> {
  bool _isLoading = true;
  String? _error;
  CoursePeerReviewsOverview? _overview;
  final DateFormat _dateFmt = DateFormat('d MMM yyyy', 'es');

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
      debugPrint('Loading peer reviews overview for course \${widget.course.id}');
      final useCase = ref.read(getCoursePeerReviewsOverviewUseCaseProvider);
      final result = await useCase.execute(courseId: widget.course.id);
      if (!mounted) return;
      setState(() {
        _overview = result;
        _isLoading = false;
      });
      debugPrint('Loaded peer reviews overview: total=\${_overview?.totalReviews}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
      debugPrint('Error loading peer reviews overview: \$_error');
    }
  }

  void _openDetail(PeerReviewAggregate aggregate) {
    debugPrint('Opening peer review detail for review \${aggregate.review.id}');
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PeerReviewDetailPage(
          aggregate: aggregate,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = widget.course.name;
    final total = _overview?.totalReviews ?? 0;

    final header = HeroHeaderCard(
      onBack: () => Navigator.of(context).maybePop(),
      subtitle: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(color: scheme.onSurface.withValues(alpha: 0.7)),
      ),
      title: 'Coevaluaciones',
      description:
          'Revisa todas las evaluaciones entre pares realizadas en tu curso.',
      pillTiles: [
        InfoPill(
          label: 'Total',
          value: _overview != null ? '$total' : '—',
          icon: Icons.reviews_rounded,
          accentColor: AppTheme.goldAccent,
        ),
      ],
    );

    List<Widget> children = [];
    children.add(const SizedBox(height: 24));
    if (_isLoading) {
      children.add(const LinearProgressIndicator());
      children.add(const SizedBox(height: 12));
      children.add(
        Text(
          'Cargando coevaluaciones…',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    } else if (_error != null) {
      children.add(
        _DashboardError(
          message: 'No pudimos cargar las coevaluaciones. Intenta nuevamente.',
          onRetry: _loadOverview,
        ),
      );
    } else if (_overview == null || !_overview!.hasReviews) {
      children.add(const _DashboardEmpty());
    } else {
      children.add(
        SectionCard(
          title: 'Evaluaciones entre pares',
          subtitle:
              'Listado de todas las coevaluaciones realizadas en este curso',
          count: _overview!.aggregates.length,
          countSuffix: 'coevaluaciones',
          child: Column(
            children: [
              for (var i = 0; i < _overview!.aggregates.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                      bottom: i == _overview!.aggregates.length - 1 ? 0 : 12),
                  child: _PeerReviewTile(
                    aggregate: _overview!.aggregates[i],
                    dateFormat: _dateFmt,
                    onTap: _openDetail,
                  ),
                ),
            ],
          ),
        ),
      );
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
}

class _PeerReviewTile extends StatelessWidget {
  final PeerReviewAggregate aggregate;
  final DateFormat dateFormat;
  final void Function(PeerReviewAggregate) onTap;

  const _PeerReviewTile({
    required this.aggregate,
    required this.dateFormat,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final task = aggregate.task;
    final spaceName = aggregate.learningSpace?.name ?? 'Espacio desconocido';
    final reviewerName = aggregate.reviewer.firstName.isNotEmpty
        ? '${aggregate.reviewer.firstName} ${aggregate.reviewer.lastName}'.trim()
        : aggregate.reviewer.username;
    final targetName = aggregate.target.firstName.isNotEmpty
        ? '${aggregate.target.firstName} ${aggregate.target.lastName}'.trim()
        : aggregate.target.username;
    final dateLabel = dateFormat.format(aggregate.review.createdAt.toLocal());
    final score = aggregate.review.score;
    return InkWell(
      onTap: () => onTap(aggregate),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.groups_rounded,
                  color: cs.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$reviewerName → $targetName',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${task.title} • $spaceName',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(
                              color:
                                  cs.onSurface.withValues(alpha: 0.6),
                            ),
                      ),
                      Text(
                        'Realizada el $dateLabel',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(
                              color:
                                  cs.onSurface.withValues(alpha: 0.45),
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  score.toStringAsFixed(1),
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.goldAccent),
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
            color: Theme.of(context)
                .colorScheme
                .onSurface
                .withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            'No hay coevaluaciones disponibles',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}