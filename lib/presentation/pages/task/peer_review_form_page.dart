import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/task_peer_review.dart';

import '../common/common.dart';
import '../../widgets/common/common.dart';
import '../../theme/app_theme.dart';
import '../../providers/task_peer_review/task_peer_review_provider.dart';
import '../../widgets/dialogs/app_dialogs.dart';

class PeerReviewFormPage extends ConsumerStatefulWidget {
  const PeerReviewFormPage({
    super.key,
    required this.teammateLabel,
    required this.initialRubric,
  });

  final String teammateLabel;
  final PeerReviewRubric initialRubric;

  @override
  ConsumerState<PeerReviewFormPage> createState() => _PeerReviewFormPageState();
}

class _PeerReviewFormPageState extends ConsumerState<PeerReviewFormPage> {
  late List<PeerReviewCriterionScore> _criteria;
  late List<TextEditingController> _strengthsControllers;
  late List<TextEditingController> _improvementControllers;

  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();

    final baseCriteria = widget.initialRubric.criteria.isEmpty
        ? PeerReviewRubric.standard().criteria
        : widget.initialRubric.criteria;

    _criteria = baseCriteria.map((c) => c.copyWith()).toList();

    _strengthsControllers = _criteria
        .map((c) => TextEditingController(text: c.strengthsComment))
        .toList();

    _improvementControllers = _criteria
        .map((c) => TextEditingController(text: c.improvementComment))
        .toList();
  }

  @override
  void dispose() {
    for (final c in _strengthsControllers) {
      c.dispose();
    }
    for (final c in _improvementControllers) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _hasCriteria => _criteria.isNotEmpty;
  bool get _isLastStep => _currentIndex >= _criteria.length - 1;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    if (!_hasCriteria) {
      return _buildEmptyState(context);
    }

    final colorScheme = Theme.of(context).colorScheme;
    final total = _criteria.length;
    final current = _criteria[_currentIndex];

    final strengthsController = _strengthsControllers[_currentIndex];
    final improvementController = _improvementControllers[_currentIndex];

    final completedCount = _criteria.where((c) => _isCriterionValid(c)).length;
    final completionProgress = total == 0 ? 0.0 : completedCount / total;

    final currentScoreLabel = current.score.toStringAsFixed(1);
    final overallScore = PeerReviewRubric(criteria: _criteria).weightedScore;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: HeroPageScaffold(
          onRefresh: () async {},
          scrollThreshold: 140,
          padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            title: 'Revisar a ${widget.teammateLabel}',
            subtitle: const Text('Rúbrica de evaluación entre pares'),
            description:
                'Evalúa a tu compañero criterio por criterio. El wizard te guiará con ejemplos y te mostrará cómo va quedando tu evaluación general.',
            pillTiles: [
              InfoPill(
                label: 'Criterios',
                value: '$total',
                icon: Icons.list_alt_rounded,
              ),
              InfoPill(
                label: 'Paso',
                value: '${_currentIndex + 1} de $total',
                icon: Icons.flag_rounded,
              ),
            ],
          ),
          children: [
            const SizedBox(height: 16),
            InfoBanner(
              icon: Icons.info_outline_rounded,
              bgColor: colorScheme.primary.withValues(alpha: 0.06),
              fgColor: colorScheme.primary,
              text:
                  'Tu feedback será visible para tu compañero. Sé específico, respetuoso y orientado a la mejora. Piensa en ejemplos concretos, no solo en opiniones generales.',
            ),
            const SizedBox(height: 20),

            // Resumen dinámico de la rúbrica (se actualiza mientras escribe)
            _buildRubricSummary(context, completedCount, total, overallScore),

            const SizedBox(height: 20),

            // Progreso y estado del criterio actual
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Paso ${_currentIndex + 1} de $total',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                Text(
                  'Puntaje actual: $currentScoreLabel / '
                  '${PeerReviewCriterionScore.maxScore.toStringAsFixed(1)}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: completionProgress),
            const SizedBox(height: 4),
            Text(
              '$completedCount de $total criterios completos. '
              'Completa puntaje y comentarios en cada criterio para cerrar tu review.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
            const SizedBox(height: 16),

            const SizedBox(height: 20),

            // Card del criterio actual
            SectionCard(
              title: current.label,
              subtitle: current.longDescription.isNotEmpty
                  ? current.longDescription
                  : current.description,
              leadingIcon: Icons.rate_review_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Peso del criterio
                  Text(
                    'Peso de este criterio en la rúbrica: '
                    '${(current.weight * 100).toStringAsFixed(0)}%',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                  ),
                  const SizedBox(height: 16),

                  // Sección de puntaje
                  Text(
                    'Puntaje',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Arrastra el control para asignar un puntaje de 0 a '
                    '${PeerReviewCriterionScore.maxScore.toStringAsFixed(1)}. '
                    'Piensa en el comportamiento real de tu compañero en el trabajo en equipo.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                  ),
                  const SizedBox(height: 8),
                  Slider(
                    min: 0,
                    max: PeerReviewCriterionScore.maxScore,
                    divisions: 20,
                    label: currentScoreLabel,
                    value: current.score
                        .clamp(0, PeerReviewCriterionScore.maxScore),
                    onChanged: (value) =>
                        _updateCriterionScore(_currentIndex, value),
                  ),
                  const SizedBox(height: 4),
                  _ScoreInterpretation(
                    label: _scoreBandLabel(current.score),
                    description: _scoreBandDescription(current.score),
                  ),

                  const SizedBox(height: 20),

                  // Fortalezas
                  Text(
                    'Fortalezas',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Describe con ejemplos qué hizo bien tu compañero en este criterio. '
                    'Evita frases genéricas como “trabajó bien”; menciona acciones concretas.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                  ),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: strengthsController,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (value) =>
                        _updateStrengthsComment(_currentIndex, value),
                    decoration: const InputDecoration(
                      hintText:
                          'Ejemplo: “Siempre propuso ideas nuevas y ayudó a organizar las tareas del equipo”.',
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Oportunidades de mejora
                  Text(
                    'Oportunidades de mejora',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Explica qué podría mejorar tu compañero en este criterio y cómo. '
                    'Formula sugerencias concretas y respetuosas.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                  ),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: improvementController,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (value) =>
                        _updateImprovementComment(_currentIndex, value),
                    decoration: const InputDecoration(
                      hintText:
                          'Ejemplo: “Sería útil que entregara sus aportes antes de la fecha límite para no retrasar al equipo”.',
                    ),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      if (_currentIndex > 0)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _goToPreviousStep,
                            child: const Text('ANTERIOR'),
                          ),
                        ),
                      if (_currentIndex > 0) const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _handlePrimaryAction,
                          icon: Icon(
                            _isLastStep
                                ? Icons.save_rounded
                                : Icons.arrow_forward_rounded,
                          ),
                          label: Text(
                            _isLastStep
                                ? 'GUARDAR REVIEW'
                                : 'SIGUIENTE CRITERIO',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.goldAccent,
                            foregroundColor: AppTheme.premiumBlack,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: HeroPageScaffold(
          onRefresh: () async {},
          scrollThreshold: 140,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            title: 'Revisar a ${widget.teammateLabel}',
            subtitle: const Text('Rúbrica de evaluación entre pares'),
            description:
                'Aún no hay criterios configurados para esta rúbrica de peer review.',
          ),
          children: const [
            SizedBox(height: 24),
            EmptyContentBanner(
              message:
                  'No hay criterios configurados para la rúbrica de peer review.',
              icon: Icons.rate_review_outlined,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRubricSummary(
    BuildContext context,
    int completedCount,
    int total,
    double overallScore,
  ) {
    final cs = Theme.of(context).colorScheme;

    return SectionCard(
      title: 'Resumen de esta revisión',
      leadingIcon: Icons.insights_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Esta vista se actualiza a medida que avanzas por los criterios.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurface.withValues(alpha: 0.7),
                ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Criterios completos',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              Text(
                '$completedCount de $total',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: total == 0 ? 0 : completedCount / total,
          ),
          const SizedBox(height: 10),
          Text(
            overallScore > 0
                ? 'Puntaje estimado de esta review: '
                    '${overallScore.toStringAsFixed(1)} / '
                    '${PeerReviewCriterionScore.maxScore.toStringAsFixed(1)}.'
                : 'Cuando asignes puntaje y comentarios, aquí verás una estimación del puntaje total de tu review.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurface.withValues(alpha: 0.8),
                ),
          ),
        ],
      ),
    );
  }

  void _updateCriterionScore(int index, double value) {
    setState(() {
      _criteria[index] = _criteria[index].copyWith(
        score: value.clamp(0, PeerReviewCriterionScore.maxScore),
      );
    });
  }

  void _updateStrengthsComment(int index, String value) {
    setState(() {
      _criteria[index] = _criteria[index].copyWith(
        strengthsComment: value,
      );
    });
  }

  void _updateImprovementComment(int index, String value) {
    setState(() {
      _criteria[index] = _criteria[index].copyWith(
        improvementComment: value,
      );
    });
  }

  bool _isCriterionValid(PeerReviewCriterionScore criterion) {
    if (criterion.score <= 0) return false;
    if (criterion.strengthsComment.trim().length < 8) return false;
    if (criterion.improvementComment.trim().length < 8) return false;
    return true;
  }

  void _goToNextStep() {
    if (_currentIndex < _criteria.length - 1) {
      setState(() {
        _currentIndex += 1;
      });
    }
  }

  void _goToPreviousStep() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex -= 1;
      });
    }
  }

  Future<void> _handlePrimaryAction() async {
    final current = _criteria[_currentIndex];
    if (!_isCriterionValid(current)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Completa el puntaje y escribe comentarios claros en fortalezas y oportunidades de mejora para continuar.',
          ),
        ),
      );
      return;
    }

    if (_isLastStep) {
      await _confirmAndSubmit();
    } else {
      _goToNextStep();
    }
  }

  Future<void> _confirmAndSubmit() async {
    final total = _criteria.length;
    final completed = _criteria.where((c) => _isCriterionValid(c)).length;
    final rubric = PeerReviewRubric(criteria: _criteria);
    final overallScore = rubric.weightedScore;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: const Text('Confirmar peer review'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Estás a punto de guardar tu evaluación para '
                '${widget.teammateLabel}.',
              ),
              const SizedBox(height: 12),
              Text(
                'Criterios completos: $completed de $total.',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Puntaje estimado de esta review: '
                '${overallScore.toStringAsFixed(1)} / '
                '${PeerReviewCriterionScore.maxScore.toStringAsFixed(1)}.',
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                'Recuerda que esta evaluación contribuye al componente de peer review en la nota final de la tarea.',
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withValues(alpha: 0.7),
                    ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('REVISAR'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('GUARDAR'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      final validationUseCase = ref.read(validatePeerReviewUseCaseProvider);
      try {
        final result = await validationUseCase.execute(
          rubric: rubric,
          reviewerLabel: null,
          targetLabel: widget.teammateLabel,
          taskTitle: null,
        );
        if (!result.isValid) {
          await showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor:
                Theme.of(context).colorScheme.surface.withOpacity(0.95),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            builder: (ctx) {
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  24,
                  20,
                  24 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Revisa tu evaluación',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      result.message,
                      style: Theme.of(ctx).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.goldAccent,
                          foregroundColor: AppTheme.premiumBlack,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                        ),
                        child: const Text('CORREGIR'),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
          setState(() {
            _currentIndex = 0;
          });
          return;
        }
        _submit();
      } catch (e) {
        if (!mounted) return;
        await showAppInfoDialog(
          context,
          title: 'Error de validación',
          message:
              'Ocurrió un error al validar tu revisión: $e. Intenta nuevamente.',
        );
      }
    }
  }

  void _submit() {
    Navigator.of(context).pop(PeerReviewRubric(criteria: _criteria));
  }

  String _scoreBandLabel(double score) {
    if (score >= 4.5) return 'Desempeño sobresaliente';
    if (score >= 3.5) return 'Buen desempeño';
    if (score >= 2.5) return 'En desarrollo';
    if (score >= 1.0) return 'Bajo desempeño';
    if (score > 0) return 'Muy por debajo de lo esperado';
    return 'Sin puntaje asignado todavía';
  }

  String _scoreBandDescription(double score) {
    if (score >= 4.5) {
      return 'Tu compañero supera lo esperado en este criterio. Reconoce ejemplos concretos que muestren ese nivel de desempeño.';
    }
    if (score >= 3.5) {
      return 'Tu compañero cumple bien con lo esperado. Refuerza qué está funcionando y si hay pequeños ajustes que podrían mejorar aún más.';
    }
    if (score >= 2.5) {
      return 'Tu compañero está cerca de lo esperado, pero aún hay aspectos importantes por mejorar. Señala cuáles son y cómo podría trabajarlos.';
    }
    if (score >= 1.0) {
      return 'Hay varios aspectos por mejorar en este criterio. Describe situaciones específicas y ofrece sugerencias claras para avanzar.';
    }
    if (score > 0) {
      return 'El puntaje es muy bajo. Asegúrate de justificarlo con ejemplos concretos y un tono respetuoso.';
    }
    return 'Aún no has asignado puntaje. Mueve el control deslizante para empezar a evaluar este criterio.';
  }
}

class _ScoreInterpretation extends StatelessWidget {
  final String label;
  final String description;

  const _ScoreInterpretation({
    required this.label,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: cs.surfaceContainerHighest.withValues(alpha: 0.22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.stacked_line_chart_rounded,
            size: 20,
            color: cs.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.8),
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
