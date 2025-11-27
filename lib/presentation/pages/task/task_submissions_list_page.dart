import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/course.dart';
import '../../../domain/models/learning_space.dart';
import '../../../domain/models/task.dart';
import '../../../domain/models/task_submission.dart';
import '../../providers/common/repository_providers.dart';
import '../../providers/auth/auth_provider.dart';
import '../../widgets/bottom_navigation_dock.dart';
import 'task_submission_viewer_page.dart';

import '../common/common.dart';

import '../../widgets/common/common.dart';

class TaskSubmissionsListPage extends ConsumerStatefulWidget {
  final Course course;
  final LearningSpace learningSpace;
  final Task task;

  const TaskSubmissionsListPage({
    super.key,
    required this.course,
    required this.learningSpace,
    required this.task,
  });

  @override
  ConsumerState<TaskSubmissionsListPage> createState() =>
      _TaskSubmissionsListPageState();
}

class _TaskSubmissionsListPageState
    extends ConsumerState<TaskSubmissionsListPage> {
  bool _isLoading = true;
  String? _error;
  List<TaskSubmission> _submissions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = ref.read(taskSubmissionRepositoryProvider);
      final token =
          await ref.read(authNotifierProvider.notifier).getAccessToken() ?? '';
      final list = await repo.listSubmissions(
        accessToken: token,
        filters: {'task_id': widget.task.id},
      );
      list.sort((a, b) {
        final aDate = a.submittedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.submittedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
      if (!mounted) return;
      setState(() {
        _submissions =
            list.where((s) => s.submittedAt != null && s.isSubmitted).toList();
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

  Future<void> _openViewer(TaskSubmission submission) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TaskSubmissionViewerPage(
          submission: submission,
          task: widget.task,
          course: widget.course,
          learningSpace: widget.learningSpace,
          isTeacherView: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final totalCount =
        (!_isLoading && _error == null) ? _submissions.length : null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
      body: SafeArea(
        child: HeroPageScaffold(
          onRefresh: _load,
          scrollThreshold: 140,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            onMenuTap: null,
            subtitle: Text(
              widget.course.name,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
            title: 'Entregas de "${widget.task.title}"',
            description: widget.learningSpace.name,
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: 'Entregas enviadas',
              subtitle: 'Listado de entregas enviadas (excluye borradores).',
              count: totalCount,
              countSuffix: 'entregas',
              child: _buildSectionContent(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionContent() {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_error != null) {
      return _SectionError(
        message: 'No pudimos cargar las entregas. Intenta nuevamente.',
        onRetry: _load,
      );
    }

    if (_submissions.isEmpty) {
      return const _EmptyBanner(
        message: 'Aún no hay entregas enviadas para esta tarea.',
      );
    }

    return Column(
      children: [
        for (var i = 0; i < _submissions.length; i++) ...[
          _SubmissionEntry(
            submission: _submissions[i],
            position: i + 1,
            onOpen: () => _openViewer(_submissions[i]),
          ),
          if (i != _submissions.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _SubmissionEntry extends StatelessWidget {
  final TaskSubmission submission;
  final int position;
  final VoidCallback onOpen;

  const _SubmissionEntry({
    required this.submission,
    required this.position,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ownerLabel = submission.groupId != null ? 'Equipo' : 'Estudiante';
    final submittedAt = submission.submittedAt;
    final dateText =
        submittedAt == null ? '—' : _formatDate(submittedAt.toLocal());

    return EntryCard(
      position: position,
      title: '$ownerLabel: ${submission.ownerId}',
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: cs.onSurface.withValues(alpha: 0.5),
      ),
      chips: [
        MetaChip(
          icon: Icons.schedule_rounded,
          label: 'Enviada: $dateText',
        ),
      ],
      onTap: onOpen,
    );
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }
}

class _EmptyBanner extends StatelessWidget {
  final String message;

  const _EmptyBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Icon(Icons.inbox_outlined, color: cs.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.8),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _SectionError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.error.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline, color: cs.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: cs.error,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('REINTENTAR'),
            ),
          ),
        ],
      ),
    );
  }
}
