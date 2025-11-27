import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:courseven/domain/models/course_student.dart';
import 'package:courseven/presentation/providers/providers.dart';
import 'package:courseven/presentation/theme/app_theme.dart';

import '../common/common.dart';

import '../../widgets/common/common.dart';

class CourseStudentsPage extends ConsumerWidget {
  final String courseId;
  final String courseName;

  const CourseStudentsPage({
    super.key,
    required this.courseId,
    required this.courseName,
  });

  Future<void> _handleRefresh(WidgetRef ref) {
    return ref.refresh(courseStudentsProvider(courseId).future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studentsAsync = ref.watch(courseStudentsProvider(courseId));
    final totalStudents = studentsAsync.maybeWhen<int?>(
      data: (students) => students.isEmpty ? null : students.length,
      orElse: () => null,
    );

    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: HeroPageScaffold(
          onRefresh: () => _handleRefresh(ref),
          scrollThreshold: 140,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            onMenuTap: null,
            subtitle: Text(
              courseName,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
            title: 'Estudiantes del curso',
            description:
                'Consulta quiénes están inscritos y cuándo se unieron al curso.',
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: 'Estudiantes inscritos',
              subtitle: 'Listado oficial con fecha de ingreso',
              count: totalStudents,
              countSuffix: 'inscritos',
              child: studentsAsync.when(
                data: (students) {
                  if (students.isEmpty) {
                    return InfoBanner(
                      icon: Icons.people_outline,
                      bgColor: AppTheme.goldAccent.withValues(alpha: 0.12),
                      fgColor: AppTheme.goldAccent,
                      text:
                          'Cuando compartas el código del curso y los estudiantes se unan, aparecerán aquí con su fecha de inscripción.',
                    );
                  }

                  return Column(
                    children: [
                      for (var i = 0; i < students.length; i++) ...[
                        _StudentCard(
                          student: students[i],
                          position: i + 1,
                        ),
                        if (i != students.length - 1)
                          const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
                loading: () => const _StudentsLoader(),
                error: (error, stack) => _StudentsError(
                  message: error.toString(),
                  onRetry: () => _handleRefresh(ref),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const SectionCard(
              title: 'Antes de compartir',
              leadingIcon: Icons.info_outline,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GuidelineRow(
                    icon: Icons.numbers,
                    title: 'Código único',
                    message:
                        'El curso tiene un código exclusivo. Compártelo solo cuando estés listo.',
                  ),
                  SizedBox(height: 12),
                  GuidelineRow(
                    icon: Icons.notifications_active_outlined,
                    title: 'Inscripción inmediata',
                    message:
                        'Apenas un estudiante use el código, lo verás reflejado aquí.',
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

class _StudentCard extends StatelessWidget {
  final CourseStudent student;
  final int position;

  const _StudentCard({
    required this.student,
    required this.position,
  });

  @override
  Widget build(BuildContext context) {
    final status = _studentStatus(student);

    return EntryCard(
      position: position,
      title: student.fullName,
      subtitle:
          '${student.email} • Se unió el ${_formatDate(student.enrolledAt)}',
      trailing: _StatusPill(label: status.label, color: status.color),
      chips: [
        MetaChip(
          icon: Icons.person,
          label: student.isSuspended
              ? 'Suspendido'
              : student.canAccessCourse
                  ? 'Activo'
                  : 'En pausa',
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final y = local.year.toString();
    return '$d/$m/$y';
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

class _StudentStatus {
  final String label;
  final Color color;

  const _StudentStatus(this.label, this.color);
}

_StudentStatus _studentStatus(CourseStudent student) {
  if (student.isSuspended) {
    return const _StudentStatus('Acceso suspendido', Colors.redAccent);
  }
  if (!student.canAccessCourse) {
    return const _StudentStatus('En pausa', Colors.orangeAccent);
  }
  return const _StudentStatus('Acceso activo', AppTheme.successGreen);
}

class _StudentsLoader extends StatelessWidget {
  const _StudentsLoader();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(),
        SizedBox(height: 12),
        Text('Estamos trayendo la lista más reciente...'),
      ],
    );
  }
}

class _StudentsError extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _StudentsError({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: Colors.redAccent),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Reintentar'),
        ),
      ],
    );
  }
}
