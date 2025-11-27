import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/learning_space.dart';
import '../../../domain/models/learning_space_group_membership.dart';
import '../../../domain/models/task.dart';
import '../../../domain/models/task_peer_review.dart';
import '../../../domain/models/task_submission.dart';
import '../../providers/membership/membership_provider.dart';
import '../../providers/task_peer_review/task_peer_review_provider.dart';
import '../../providers/task_student_grade/task_student_grade_provider.dart';
import '../../theme/app_theme.dart';

import '../common/common.dart';

import '../../widgets/common/common.dart';
import '../../widgets/notifications/app_notifications.dart';

import 'peer_review_form_page.dart';

class TaskPeerReviewWizardPage extends ConsumerStatefulWidget {
  const TaskPeerReviewWizardPage({
    super.key,
    required this.task,
    required this.learningSpace,
    required this.submission,
    required this.reviewerId,
  });

  final Task task;
  final LearningSpace learningSpace;
  final TaskSubmission submission;
  final String reviewerId;

  @override
  ConsumerState<TaskPeerReviewWizardPage> createState() =>
      _TaskPeerReviewWizardPageState();
}

class _TaskPeerReviewWizardPageState
    extends ConsumerState<TaskPeerReviewWizardPage> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasChanges = false;
  String? _error;
  List<LearningSpaceGroupMembership> _members = const [];
  List<TaskPeerReview> _reviews = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final groupId = widget.submission.groupId;
    if (groupId == null || groupId.isEmpty) {
      setState(() {
        _error = 'Esta entrega no pertenece a un equipo.';
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final membershipsUseCase = ref.read(listGroupMembersUseCaseProvider);
      final reviewsUseCase =
          ref.read(listPeerReviewsForSubmissionUseCaseProvider);

      final members = await membershipsUseCase.execute(groupId: groupId);
      final reviews =
          await reviewsUseCase.execute(submissionId: widget.submission.id);

      if (!mounted) return;
      setState(() {
        _members = members.where((m) => m.isActive).toList();
        _reviews = reviews;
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

  List<LearningSpaceGroupMembership> get _teammates => _members
      .where((member) => member.studentId != widget.reviewerId)
      .toList();

  int get _completedReviewsCount => _teammates
      .where((member) => _existingReviewFor(member.studentId) != null)
      .length;

  TaskPeerReview? _existingReviewFor(String studentId) {
    try {
      return _reviews.firstWhere(
        (review) =>
            review.targetStudentId == studentId &&
            review.reviewerId == widget.reviewerId,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _openForm(LearningSpaceGroupMembership member) async {
    final existing = _existingReviewFor(member.studentId);
    final rubric = existing?.rubric ?? PeerReviewRubric.standard();

    final updatedRubric = await Navigator.push<PeerReviewRubric>(
      context,
      MaterialPageRoute(
        builder: (context) => PeerReviewFormPage(
          teammateLabel: member.studentId,
          initialRubric: rubric,
        ),
      ),
    );

    // Si el estudiante sale sin terminar, no se guarda nada.
    if (updatedRubric == null) return;

    // Si llega una rúbrica es porque terminó el wizard y confirmó guardar.
    await _persistReview(member.studentId, updatedRubric, existing);
  }

  Future<void> _persistReview(
    String targetStudentId,
    PeerReviewRubric rubric,
    TaskPeerReview? existing,
  ) async {
    if (_isSaving) return;

    setState(() => _isSaving = true);
    try {
      if (existing == null) {
        final createUseCase = ref.read(createTaskPeerReviewUseCaseProvider);
        await createUseCase.execute(
          taskId: widget.task.id,
          reviewerId: widget.reviewerId,
          submissionId: widget.submission.id,
          targetStudentId: targetStudentId,
          rubric: rubric,
        );
      } else {
        final updateUseCase = ref.read(updateTaskPeerReviewUseCaseProvider);
        await updateUseCase.execute(
          reviewId: existing.id,
          rubric: rubric,
        );
      }

      await _refreshReviews();
      await _syncGradesForGroup();
      if (!mounted) return;

      setState(() => _hasChanges = true);
      AppNotifications.showSuccessToast(
        context,
        'Peer review guardado para $targetStudentId.',
      );
    } catch (e) {
      if (!mounted) return;
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo guardar la review',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _refreshReviews() async {
    final reviewsUseCase =
        ref.read(listPeerReviewsForSubmissionUseCaseProvider);
    final refreshed =
        await reviewsUseCase.execute(submissionId: widget.submission.id);

    if (!mounted) return;
    setState(() => _reviews = refreshed);
  }

  Future<void> _syncGradesForGroup() async {
    final groupId = widget.submission.groupId;
    if (groupId == null || groupId.isEmpty) {
      return;
    }

    final syncUseCase = ref.read(syncStudentGradeUseCaseProvider);
    final activeMembers = _members.where((m) => m.isActive).toList();

    for (final membership in activeMembers) {
      try {
        await syncUseCase.execute(
          taskId: widget.task.id,
          studentId: membership.studentId,
          groupId: groupId,
        );
      } catch (_) {}
    }
  }

  Future<void> _handleExit() async {
    if (!mounted) return;
    Navigator.of(context).pop(_hasChanges);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final peerRatioLabel = widget.task.peerRatio.toStringAsFixed(0);
    final teammatesCount = _teammates.length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleExit();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: HeroPageScaffold(
            onRefresh: _load,
            scrollThreshold: 140,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            header: HeroHeaderCard(
              onBack: _handleExit,
              onMenuTap: null,
              subtitle: Text(
                widget.learningSpace.name,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.7),
                    ),
              ),
              title: 'Peer review del equipo',
              description:
                  'Evalúa a tus compañeros para la tarea "${widget.task.title}".',
              pillTiles: [
                InfoPill(
                  label: 'Peer review',
                  value: '$peerRatioLabel%',
                  icon: Icons.groups_rounded,
                ),
                InfoPill(
                  label: 'Compañeros',
                  value: '$teammatesCount',
                  icon: Icons.people_alt_outlined,
                ),
              ],
            ),
            children: [
              const SizedBox(height: 24),
              const SectionCard(
                title: 'Antes de empezar',
                leadingIcon: Icons.info_outline,
                child: _WizardIntro(),
              ),
              const SizedBox(height: 14),
              _buildProgressSection(context),
              const SizedBox(height: 14),
              _buildTeammatesSection(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressSection(BuildContext context) {
    if (_isLoading || _error != null || _teammates.isEmpty) {
      return const SizedBox.shrink();
    }

    final completed = _completedReviewsCount;
    final total = _teammates.length;
    final progress = total == 0 ? 0.0 : completed / total;
    final scheme = Theme.of(context).colorScheme;

    return SectionCard(
      title: 'Progreso de tus evaluaciones',
      leadingIcon: Icons.assessment_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(value: progress),
          const SizedBox(height: 8),
          Text(
            '$completed de $total compañeros evaluados',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            completed < total
                ? 'Completa las evaluaciones pendientes para aprovechar todo el porcentaje de peer review.'
                : 'Has completado todas las evaluaciones de tu equipo.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.7),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeammatesSection(BuildContext context) {
    const subtitle =
        'Completa una revisión por cada integrante activo de tu equipo.';

    if (_isLoading) {
      return const SectionCard(
        title: 'Integrantes del equipo',
        subtitle: subtitle,
        leadingIcon: Icons.groups_rounded,
        child: _InlineLoader(label: 'Cargando integrantes…'),
      );
    }

    if (_error != null) {
      return SectionCard(
        title: 'Integrantes del equipo',
        subtitle: subtitle,
        leadingIcon: Icons.groups_rounded,
        child: _InlineError(
          message: 'No pudimos cargar el equipo.',
          details: _error!,
          onRetry: _load,
        ),
      );
    }

    if (_teammates.isEmpty) {
      return const SectionCard(
        title: 'Integrantes del equipo',
        subtitle: subtitle,
        leadingIcon: Icons.groups_rounded,
        count: 0,
        countSuffix: 'compañeros',
        child: _EmptyContentHint(
          message: 'No encontramos integrantes activos en tu equipo.',
        ),
      );
    }

    return SectionCard(
      title: 'Integrantes del equipo',
      subtitle: subtitle,
      leadingIcon: Icons.groups_rounded,
      count: _teammates.length,
      countSuffix: 'compañeros',
      child: Column(
        children: [
          if (_isSaving) ...[
            const LinearProgressIndicator(minHeight: 4),
            const SizedBox(height: 12),
          ],
          for (int i = 0; i < _teammates.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Builder(
                builder: (context) {
                  final member = _teammates[i];
                  final isCompleted =
                      _existingReviewFor(member.studentId) != null;

                  return _PeerReviewTeammateCard(
                    position: i + 1,
                    memberId: member.studentId,
                    isCompleted: isCompleted,
                    // Si ya está completado o estamos guardando, no se puede volver a abrir.
                    onTap: (!_isSaving && !isCompleted)
                        ? () => _openForm(member)
                        : null,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _WizardIntro extends StatelessWidget {
  const _WizardIntro();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final page =
        context.findAncestorStateOfType<_TaskPeerReviewWizardPageState>();
    final task = page?.widget.task;
    final space = page?.widget.learningSpace;

    final taskTitle = task?.title ?? '';
    final learningSpaceName = space?.name ?? '';
    final peerRatio = task?.peerRatio ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Revisa a tu equipo',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          'La tarea "$taskTitle" en "$learningSpaceName" asigna ${peerRatio.toStringAsFixed(0)}% de la nota a las evaluaciones por pares.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        Text(
          'Evalúa la colaboración de cada compañero con criterios estándar. Las notas se promedian para generar la contribución de peer review.',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: cs.onSurface.withValues(alpha: 0.7)),
        ),
      ],
    );
  }
}

class _PeerReviewTeammateCard extends StatelessWidget {
  const _PeerReviewTeammateCard({
    required this.position,
    required this.memberId,
    required this.isCompleted,
    this.onTap,
  });

  final int position;
  final String memberId;
  final bool isCompleted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final statusColor = isCompleted ? AppTheme.successGreen : cs.primary;
    final statusIcon = isCompleted
        ? Icons.check_circle_rounded
        : Icons.pending_actions_rounded;
    final statusLabel =
        isCompleted ? 'Revisión enviada' : 'Pendiente';

    return EntryCard(
      position: position,
      title: memberId,
      subtitle: statusLabel,
      trailing: Icon(statusIcon, color: statusColor),
      chips: const [],
      onTap: onTap,
      showShadow: true,
    );
  }
}

class _InlineLoader extends StatelessWidget {
  final String label;
  const _InlineLoader({required this.label});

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

class _InlineError extends StatelessWidget {
  final String message;
  final String details;
  final Future<void> Function() onRetry;

  const _InlineError({
    required this.message,
    required this.details,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.error_outline, color: cs.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: cs.error),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          details,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.65),
              ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('REINTENTAR'),
          ),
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
