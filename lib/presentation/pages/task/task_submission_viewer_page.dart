import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../domain/models/course.dart';
import '../../../domain/models/learning_space.dart';
import '../../../domain/models/task.dart';
import '../../../domain/models/task_submission.dart';
import '../../providers/content_block/content_block_provider.dart';
import '../../providers/membership/membership_provider.dart';
import '../../providers/task_submission/task_submission_provider.dart';
import '../../providers/task_student_grade/task_student_grade_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/bottom_navigation_dock.dart';
import '../../widgets/content_block/content_block_continuous_list.dart';
import '../common/common.dart';
import '../../widgets/common/common.dart';

const _ownerType = 'task_submission';
const double _maxTeacherGrade = 5.0;
final _dateFormatter = DateFormat('d MMM yyyy', 'es');

class TaskSubmissionViewerPage extends ConsumerStatefulWidget {
  const TaskSubmissionViewerPage({
    super.key,
    required this.submission,
    required this.task,
    required this.course,
    required this.learningSpace,
    this.isTeacherView = false,
  });

  final TaskSubmission submission;
  final Task task;
  final Course course;
  final LearningSpace learningSpace;
  final bool isTeacherView;

  @override
  ConsumerState<TaskSubmissionViewerPage> createState() =>
      _TaskSubmissionViewerPageState();
}

class _TaskSubmissionViewerPageState
    extends ConsumerState<TaskSubmissionViewerPage> {
  late TaskSubmission _submission;
  late ContentBlockOwnerArgs _ownerArgs;
  late double _teacherGradeDraft;
  late TextEditingController _feedbackController;
  bool _isSavingGrade = false;
  bool _hasGradeChanges = false;
  List<String>? _cachedGroupMemberIds;

  bool get _isTeacherView => widget.isTeacherView;
  bool get _isTeacherGradeLocked => _submission.teacherGrade != null;

  @override
  void initState() {
    super.initState();
    _submission = widget.submission;
    _ownerArgs = ContentBlockOwnerArgs(
      ownerType: _ownerType,
      ownerId: widget.submission.id,
    );
    _teacherGradeDraft = widget.submission.teacherGrade ?? 0;
    _feedbackController = TextEditingController(
      text: widget.submission.teacherFeedback ?? '',
    );
    _feedbackController.addListener(_handleFeedbackChanged);
  }

  @override
  void dispose() {
    _feedbackController.removeListener(_handleFeedbackChanged);
    _feedbackController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: HeroPageScaffold(
          scrollThreshold: 140,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            onMenuTap: null,
            subtitle: Text(
              widget.learningSpace.name,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.7),
                  ),
            ),
            title: widget.task.title,
            description: (widget.task.description?.trim().isEmpty ?? true)
                ? null
                : widget.task.description,
            pillTiles: [
              InfoPill(
                icon: Icons.school_rounded,
                label: 'Curso',
                value: widget.course.name,
              ),
              InfoPill(
                icon: Icons.event_rounded,
                label: 'Fecha límite',
                value: _formatDate(widget.task.dueDate),
              ),
              InfoPill(
                icon: Icons.percent_rounded,
                label: 'Ponderación',
                value: '${widget.task.weight.toStringAsFixed(0)}%',
              ),
              InfoPill(
                icon: _submission.isSubmitted
                    ? Icons.check_circle_rounded
                    : Icons.edit_rounded,
                label: 'Estado',
                value: _submission.isSubmitted ? 'Enviada' : 'Borrador',
              ),
            ],
          ),
          children: [
            const SizedBox(height: 24),
            _SubmissionBanner(submission: _submission),
            if (_isTeacherView) ...[
              const SizedBox(height: 16),
              _TeacherGradingPanel(
                task: widget.task,
                submission: _submission,
                gradeValue: _teacherGradeDraft,
                onGradeChanged: _handleGradeChanged,
                feedbackController: _feedbackController,
                onSave: _handleSaveGrade,
                isSaving: _isSavingGrade,
                hasChanges: _hasGradeChanges,
                isLocked: _isTeacherGradeLocked,
              ),
            ] else if (_hasVisibleTeacherSummary) ...[
              const SizedBox(height: 16),
              _StudentGradeSummaryCard(
                teacherGrade: _submission.teacherGrade,
                teacherFeedback: _submission.teacherFeedback,
                teacherRatio: widget.task.teacherRatio,
                peerRatio: widget.task.peerRatio,
              ),
            ],
            const SizedBox(height: 20),
            _buildBlocksSection(),
          ],
        ),
      ),
      bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
    );
  }

  Widget _buildBlocksSection() {
    final submissionBlocksProvider = contentBlocksByOwnerProvider(_ownerArgs);
    final blocksAsync = ref.watch(submissionBlocksProvider);

    final subtitle = _isTeacherView
        ? 'Revisa el contenido enviado en esta entrega.'
        : 'Este es el contenido que enviaste para esta tarea.';

    return blocksAsync.when(
      data: (blocks) {
        if (blocks.isEmpty) {
          return SectionCard(
            title: 'Contenido de la entrega',
            subtitle: subtitle,
            count: 0,
            countSuffix: 'bloques',
            leadingIcon: Icons.description_rounded,
            child: const EmptyContentBanner(
              message: 'La entrega no contiene bloques visibles todavía.',
              icon: Icons.description_outlined,
            ),
          );
        }
        return SectionCard(
          title: 'Contenido de la entrega',
          subtitle: subtitle,
          count: blocks.length,
          countSuffix: 'bloques',
          leadingIcon: Icons.description_rounded,
          child: ContentBlockContinuousCard(
            blocks: blocks,
            showPositionBadge: false,
            showTypeChip: false,
          ),
        );
      },
      loading: () => SectionCard(
        title: 'Contenido de la entrega',
        subtitle: subtitle,
        leadingIcon: Icons.description_rounded,
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
      error: (error, stack) => SectionCard(
        title: 'Contenido de la entrega',
        subtitle: subtitle,
        leadingIcon: Icons.description_rounded,
        child: _SectionError(
          message: 'No pudimos cargar la entrega. Intenta nuevamente.',
          onRetry: () => ref.refresh(submissionBlocksProvider),
        ),
      ),
    );
  }

  bool get _hasVisibleTeacherSummary {
    final grade = _submission.teacherGrade;
    final feedback = _submission.teacherFeedback;
    return grade != null || (feedback?.trim().isNotEmpty ?? false);
  }

  void _handleGradeChanged(double value) {
    final normalized = double.parse(value.toStringAsFixed(2));
    setState(() {
      _teacherGradeDraft = normalized;
      _hasGradeChanges = _computeDirtyFlag(
        grade: normalized,
        feedback: _feedbackController.text,
      );
    });
  }

  void _handleFeedbackChanged() {
    final dirty = _computeDirtyFlag(
      grade: _teacherGradeDraft,
      feedback: _feedbackController.text,
    );
    if (_hasGradeChanges != dirty && mounted) {
      setState(() => _hasGradeChanges = dirty);
    }
  }

  bool _computeDirtyFlag({required double grade, required String feedback}) {
    final storedGrade = _submission.teacherGrade ?? 0;
    final storedFeedback = (_submission.teacherFeedback ?? '').trim();
    return (storedGrade - grade).abs() > 0.01 ||
        storedFeedback != feedback.trim();
  }

  Future<void> _handleSaveGrade() async {
    if (_isSavingGrade || !_submission.isSubmitted) return;
    if (_teacherGradeDraft <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Asigna una nota mayor a 0 para guardar la calificación.',
            ),
          ),
        );
      }
      return;
    }

    setState(() => _isSavingGrade = true);

    try {
      final gradeUseCase = ref.read(gradeSubmissionUseCaseProvider);
      final updated = await gradeUseCase.execute(
        submissionId: _submission.id,
        teacherGrade: _teacherGradeDraft,
        teacherFeedback: _feedbackController.text.trim().isEmpty
            ? null
            : _feedbackController.text.trim(),
      );

      final studentIds = await _resolveSubmissionStudentIds();
      if (studentIds.isNotEmpty) {
        final syncUseCase = ref.read(syncStudentGradeUseCaseProvider);
        for (final studentId in studentIds) {
          await syncUseCase.execute(
            taskId: widget.task.id,
            studentId: studentId,
            groupId: _submission.groupId,
            professorGrade: updated.teacherGrade,
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _submission = updated;
        _teacherGradeDraft = updated.teacherGrade ?? _teacherGradeDraft;
        _hasGradeChanges = false;
      });
      _replaceFeedbackText(updated.teacherFeedback ?? '');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Calificación guardada y sincronizada.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo guardar la calificación: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingGrade = false);
      }
    }
  }

  Future<List<String>> _resolveSubmissionStudentIds() async {
    if (_submission.studentId != null && _submission.studentId!.isNotEmpty) {
      return [_submission.studentId!];
    }
    final groupId = _submission.groupId;
    if (groupId == null || groupId.isEmpty) {
      return const [];
    }
    if (_cachedGroupMemberIds != null) {
      return _cachedGroupMemberIds!;
    }
    final membersUseCase = ref.read(listGroupMembersUseCaseProvider);
    final memberships = await membersUseCase.execute(groupId: groupId);
    final ids = memberships
        .where((member) => member.isActive && member.studentId.isNotEmpty)
        .map((member) => member.studentId)
        .toList();
    _cachedGroupMemberIds = ids;
    return ids;
  }

  void _replaceFeedbackText(String value) {
    _feedbackController
      ..removeListener(_handleFeedbackChanged)
      ..text = value
      ..selection = TextSelection.collapsed(offset: value.length)
      ..addListener(_handleFeedbackChanged);
  }
}

class _SubmissionBanner extends StatelessWidget {
  const _SubmissionBanner({
    required this.submission,
  });

  final TaskSubmission submission;

  @override
  Widget build(BuildContext context) {
    final isSubmitted = submission.isSubmitted;
    final color = isSubmitted
        ? AppTheme.successGreen
        : Theme.of(context).colorScheme.primary;
    final title = isSubmitted ? 'Entrega registrada' : 'Borrador activo';
    final subtitle = isSubmitted
        ? (submission.submittedAt == null
            ? 'La entrega está bajo revisión.'
            : 'Enviada el ${_formatDate(submission.submittedAt)} y bajo revisión.')
        : 'Continúa editando y envía tu trabajo cuando estés listo.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSubmitted ? Icons.check_circle_outline : Icons.edit,
            size: 32,
            color: color,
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
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  const _SectionError({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: colorScheme.onSurface.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onRetry,
              child: const Text('Reintentar'),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime? date) {
  if (date == null) return 'Sin límite';
  return _dateFormatter.format(date.toLocal());
}

class _TeacherGradingPanel extends StatelessWidget {
  const _TeacherGradingPanel({
    required this.task,
    required this.submission,
    required this.gradeValue,
    required this.onGradeChanged,
    required this.feedbackController,
    required this.onSave,
    required this.isSaving,
    required this.hasChanges,
    required this.isLocked,
  });

  final Task task;
  final TaskSubmission submission;
  final double gradeValue;
  final ValueChanged<double> onGradeChanged;
  final TextEditingController feedbackController;
  final VoidCallback onSave;
  final bool isSaving;
  final bool hasChanges;
  final bool isLocked;

  bool get _canSubmit => submission.isSubmitted && !isLocked;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final alreadyGraded = isLocked;
    final notYetSubmitted = !submission.isSubmitted;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.grade_rounded, color: AppTheme.goldAccent),
              const SizedBox(width: 8),
              Text(
                'Calificación del profesor',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (alreadyGraded)
            const _TeacherInfoBanner(
              message:
                  'Esta entrega ya fue calificada. Puedes revisar la nota registrada, pero no puedes modificarla.',
            )
          else if (notYetSubmitted)
            const _TeacherInfoBanner(
              message:
                  'La entrega todavía no ha sido enviada. Espera a que el estudiante envíe el trabajo para calificar.',
            ),
          if (alreadyGraded || notYetSubmitted) const SizedBox(height: 12),
          Text(
            'Nota (0 a $_maxTeacherGrade)',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          Slider(
            value: gradeValue.clamp(0, _maxTeacherGrade),
            min: 0,
            max: _maxTeacherGrade,
            divisions: 20,
            label: gradeValue.toStringAsFixed(1),
            onChanged: _canSubmit ? onGradeChanged : null,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _TeacherRatioBadge(
                label: 'Profesor',
                value: task.teacherRatio,
                color: AppTheme.goldAccent,
              ),
              _TeacherRatioBadge(
                label: 'Peer review',
                value: task.peerRatio,
                color: colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: feedbackController,
            minLines: 3,
            maxLines: 6,
            enabled: _canSubmit,
            decoration: const InputDecoration(
              labelText: 'Retroalimentación',
              alignLabelWithHint: true,
              hintText: 'Comparte comentarios específicos sobre la entrega.',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: !_canSubmit || isSaving || !hasChanges ? null : onSave,
            icon: isSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_rounded),
            label: Text(
              alreadyGraded
                  ? 'CALIFICACIÓN ENVIADA'
                  : isSaving
                      ? 'GUARDANDO…'
                      : hasChanges
                          ? 'GUARDAR CALIFICACIÓN'
                          : 'SIN CAMBIOS',
            ),
          ),
        ],
      ),
    );
  }
}

class _TeacherInfoBanner extends StatelessWidget {
  const _TeacherInfoBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}

class _TeacherRatioBadge extends StatelessWidget {
  const _TeacherRatioBadge({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: color.withValues(alpha: 0.15),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.percent_rounded, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            '$label ${value.toStringAsFixed(0)}%',
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _StudentGradeSummaryCard extends StatelessWidget {
  const _StudentGradeSummaryCard({
    required this.teacherGrade,
    required this.teacherFeedback,
    required this.teacherRatio,
    required this.peerRatio,
  });

  final double? teacherGrade;
  final String? teacherFeedback;
  final double teacherRatio;
  final double peerRatio;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_rounded,
                  color: AppTheme.goldAccent),
              const SizedBox(width: 8),
              Text(
                'Retroalimentación del docente',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _TeacherRatioBadge(
                label: 'Profesor',
                value: teacherRatio,
                color: AppTheme.goldAccent,
              ),
              const SizedBox(width: 8),
              _TeacherRatioBadge(
                label: 'Peer',
                value: peerRatio,
                color: colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (teacherGrade != null)
            Text(
              'Nota: ${teacherGrade!.toStringAsFixed(1)} / $_maxTeacherGrade',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          if (teacherFeedback != null && teacherFeedback!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                teacherFeedback!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
        ],
      ),
    );
  }
}
