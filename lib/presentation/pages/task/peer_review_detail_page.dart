import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/task_peer_review.dart';
import '../../../domain/use_cases/task_peer_review/get_course_peer_reviews_overview_use_case.dart';
import '../../theme/app_theme.dart';
import '../common/common.dart';
import '../../widgets/common/common.dart';

class PeerReviewDetailPage extends StatelessWidget {
  final PeerReviewAggregate aggregate;

  const PeerReviewDetailPage({super.key, required this.aggregate});

  @override
  Widget build(BuildContext context) {
    final review = aggregate.review;
    final task = aggregate.task;
    final space = aggregate.learningSpace;
    final reviewer = aggregate.reviewer;
    final target = aggregate.target;
    final cs = Theme.of(context).colorScheme;
    final dateLabel = DateFormat('d MMM yyyy', 'es').format(review.createdAt.toLocal());
    final reviewerName = reviewer.firstName.isNotEmpty
        ? '${reviewer.firstName} ${reviewer.lastName}'.trim()
        : reviewer.username;
    final targetName = target.firstName.isNotEmpty
        ? '${target.firstName} ${target.lastName}'.trim()
        : target.username;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: HeroPageScaffold(
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            subtitle: Text(
              '${task.title} • ${space?.name ?? 'Espacio desconocido'}',
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: cs.onSurface.withValues(alpha: 0.7)),
            ),
            title: 'Detalle de coevaluación',
            description: 'Evaluación de $reviewerName a $targetName',
            pillTiles: [
              InfoPill(
                label: 'Score',
                value: review.score.toStringAsFixed(1),
                icon: Icons.star_rate_rounded,
                accentColor: AppTheme.goldAccent,
              ),
              InfoPill(
                label: 'Fecha',
                value: dateLabel,
                icon: Icons.event_rounded,
                accentColor: cs.secondary,
              ),
            ],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: 'Criterios de la rúbrica',
              subtitle: 'Puntajes y comentarios proporcionados',
              count: review.rubric.criteria.length,
              countSuffix: 'criterios',
              child: Column(
                children: [
                  for (var i = 0; i < review.rubric.criteria.length; i++)
                    Padding(
                      padding: EdgeInsets.only(
                          bottom:
                              i == review.rubric.criteria.length - 1 ? 0 : 16),
                      child: _CriterionTile(
                        criterion: review.rubric.criteria[i],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CriterionTile extends StatelessWidget {
  final PeerReviewCriterionScore criterion;

  const _CriterionTile({required this.criterion});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final score = criterion.score;
    final scoreLabel = score.toStringAsFixed(1);
    final label = criterion.label.isNotEmpty ? criterion.label : criterion.id;
    final strengths = criterion.strengthsComment;
    final improvements = criterion.improvementComment;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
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
                Icons.checklist_rounded,
                color: cs.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                scoreLabel,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.goldAccent),
              ),
            ],
          ),
          if (strengths.isNotEmpty || improvements.isNotEmpty)
            const SizedBox(height: 12),
          if (strengths.isNotEmpty)
            _CommentBlock(
              icon: Icons.thumb_up_alt_rounded,
              color: AppTheme.successGreen,
              title: 'Fortalezas',
              text: strengths,
            ),
          if (strengths.isNotEmpty && improvements.isNotEmpty)
            const SizedBox(height: 8),
          if (improvements.isNotEmpty)
            _CommentBlock(
              icon: Icons.upgrade_rounded,
              color: cs.primary,
              title: 'A mejorar',
              text: improvements,
            ),
        ],
      ),
    );
  }
}

class _CommentBlock extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String text;

  const _CommentBlock({
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                text,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color:
                          Theme.of(context).colorScheme.onSurface.withValues(
                                alpha: 0.8,
                              ),
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}