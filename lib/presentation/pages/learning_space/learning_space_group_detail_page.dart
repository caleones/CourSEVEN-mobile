import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/course_student.dart';
import '../../../domain/models/learning_space_group.dart';
import '../../../domain/models/learning_space_group_membership.dart';
import '../../providers/auth/auth_provider.dart';
import '../../providers/course/course_provider.dart';
import '../../providers/group/group_provider.dart';
import '../../providers/membership/membership_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/student_profile_utils.dart';
import '../../widgets/bottom_navigation_dock.dart';
import '../../widgets/common/entry_card.dart';
import '../../widgets/common/hero_header_card.dart';
import '../../widgets/common/info_banner.dart';
import '../../widgets/common/info_pill.dart';
import '../../widgets/common/meta_chip.dart';
import '../../widgets/common/section_card.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../common/hero_page_scaffold.dart';

class LearningSpaceGroupDetailPage extends ConsumerStatefulWidget {
  final LearningSpaceGroup group;
  final String courseId;
  final String courseName;
  final String learningSpaceName;
  final bool isTeacherView;

  const LearningSpaceGroupDetailPage({
    super.key,
    required this.group,
    required this.courseId,
    required this.courseName,
    required this.learningSpaceName,
    required this.isTeacherView,
  });

  @override
  ConsumerState<LearningSpaceGroupDetailPage> createState() =>
      _LearningSpaceGroupDetailPageState();
}

class _LearningSpaceGroupDetailPageState
    extends ConsumerState<LearningSpaceGroupDetailPage> {
  bool _isJoining = false;

  Future<void> _refresh() async {
    final studentsAsync = ref.read(courseStudentsProvider(widget.courseId));
    final studentsSnapshot = studentsAsync.maybeWhen(
      data: (data) => data,
      orElse: () => null,
    );
    final currentUser = ref.read(currentUserProvider);
    final resolvedStudentId = resolveStudentIdFromCourse(
      user: currentUser,
      courseStudents: studentsSnapshot,
    );

    ref.invalidate(groupMembershipsProvider(widget.group.id));
    ref.invalidate(courseStudentsProvider(widget.courseId));
    if (resolvedStudentId != null && resolvedStudentId.isNotEmpty) {
      ref.invalidate(studentMembershipsProvider(resolvedStudentId));
    }

    await Future.wait([
      ref.read(groupMembershipsProvider(widget.group.id).future),
      ref.read(courseStudentsProvider(widget.courseId).future),
      if (resolvedStudentId != null && resolvedStudentId.isNotEmpty)
        ref.read(studentMembershipsProvider(resolvedStudentId).future),
    ]);
  }

  Future<void> _handleJoinGroup() async {
    final currentUser = ref.read(currentUserProvider);
    final studentsAsync = ref.read(courseStudentsProvider(widget.courseId));
    final studentsSnapshot = studentsAsync.maybeWhen(
      data: (data) => data,
      orElse: () => null,
    );
    final studentId = resolveStudentIdFromCourse(
      user: currentUser,
      courseStudents: studentsSnapshot,
    );

    if (studentId == null || studentId.isEmpty) {
      await AppNotifications.showFailureDialog(
        context,
        title: 'No pudimos continuar',
        message: studentsAsync.isLoading
            ? 'Estamos cargando tu perfil de estudiante. Intenta nuevamente en unos segundos.'
            : 'No identificamos tu perfil de estudiante para este curso.',
      );
      return;
    }

    setState(() => _isJoining = true);
    try {
      final joinUseCase = ref.read(joinGroupUseCaseProvider);
      await joinUseCase.execute(
        groupId: widget.group.id,
        studentId: studentId,
      );
      if (!mounted) return;
      ref.invalidate(studentMembershipsProvider(studentId));
      await _refresh();
      if (!mounted) return;
      AppNotifications.showSuccessToast(
        context,
        'Te uniste correctamente al grupo.',
      );
    } catch (e) {
      if (!mounted) return;
      await AppNotifications.showFailureDialog(
        context,
        title: 'No pudimos unirte',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isJoining = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final membershipsAsync =
        ref.watch(groupMembershipsProvider(widget.group.id));
    final studentsAsync = ref.watch(courseStudentsProvider(widget.courseId));
    final groupsInSpaceAsync =
        ref.watch(groupsProvider(widget.group.learningSpaceId));

    final students = studentsAsync.value ?? const <CourseStudent>[];
    final currentUser = ref.watch(currentUserProvider);

    final currentStudentId = resolveStudentIdFromCourse(
      user: currentUser,
      courseStudents: students,
    );

    AsyncValue<List<LearningSpaceGroupMembership>>? studentMembershipsAsync;
    var studentMemberships = const <LearningSpaceGroupMembership>[];
    if (!widget.isTeacherView &&
        currentStudentId != null &&
        currentStudentId.isNotEmpty) {
      studentMembershipsAsync =
          ref.watch(studentMembershipsProvider(currentStudentId));
      studentMemberships = studentMembershipsAsync?.value ??
          const <LearningSpaceGroupMembership>[];
    }

    final memberships =
        membershipsAsync.value ?? const <LearningSpaceGroupMembership>[];
    final members = _mapMembers(memberships, students);

    final isMember = currentStudentId != null &&
        currentStudentId.isNotEmpty &&
        memberships.any((m) => m.studentId == currentStudentId);

    final hasCapacity = widget.group.canAcceptMembers(memberships.length);

    final groupIdsInSpace =
        groupsInSpaceAsync.value?.map((g) => g.id).toSet() ?? <String>{};

    final isLockedByOtherGroup = !widget.isTeacherView &&
        currentStudentId != null &&
        currentStudentId.isNotEmpty &&
        studentMemberships.any(
          (membership) =>
              membership.isActive &&
              membership.groupId != widget.group.id &&
              groupIdsInSpace.contains(membership.groupId),
        );

    final membershipDataLoading =
        (studentMembershipsAsync?.isLoading ?? false) ||
            groupsInSpaceAsync.isLoading;

    final canJoin = !widget.isTeacherView &&
        widget.group.isActive &&
        hasCapacity &&
        !isMember &&
        currentStudentId != null &&
        currentStudentId.isNotEmpty &&
        !isLockedByOtherGroup &&
        !membershipDataLoading;

    final showRestriction = !widget.group.isActive || !hasCapacity;

    final scheme = Theme.of(context).colorScheme;
    final description = widget.group.description?.trim();
    final pills = <Widget>[
      InfoPill(
        label: 'Integrantes',
        value: '${memberships.length}',
        icon: Icons.people_alt_outlined,
      ),
      InfoPill(
        label: 'Cupos',
        value:
            widget.group.hasCapacityLimit ? '${widget.group.maxMembers}' : '∞',
        icon: Icons.lock_clock,
      ),
      InfoPill(
        label: 'Creado',
        value: _formatDate(widget.group.createdAt),
        icon: Icons.calendar_month_rounded,
      ),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
      body: SafeArea(
        child: HeroPageScaffold(
          onRefresh: _refresh,
          scrollThreshold: 140,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            onMenuTap: null,
            subtitle: Text(
              '${widget.courseName} · ${widget.learningSpaceName}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
            title: widget.group.name,
            description: (description != null && description.isNotEmpty)
                ? description
                : 'Usa este grupo para coordinar tareas colaborativas.',
            pillTiles: pills,
          ),
          children: [
            const SizedBox(height: 24),
            _MembersSection(
              members: members,
              isLoading: membershipsAsync.isLoading || studentsAsync.isLoading,
              isTeacherView: widget.isTeacherView,
              isMember: isMember,
              canJoin: canJoin,
              isJoining: _isJoining,
              onJoin: canJoin ? _handleJoinGroup : null,
              showRestriction: showRestriction,
              isGroupActive: widget.group.isActive,
              hasCapacity: hasCapacity,
              isLockedByOtherGroup: isLockedByOtherGroup,
              totalMembers: memberships.length,
            ),
          ],
        ),
      ),
    );
  }

  List<_GroupMemberViewModel> _mapMembers(
    List<LearningSpaceGroupMembership> memberships,
    List<CourseStudent> students,
  ) {
    final mapped = <_GroupMemberViewModel>[];
    for (final membership in memberships) {
      final student = _findStudent(students, membership.studentId);
      mapped.add(
        _GroupMemberViewModel(
          name: student?.fullName ?? 'Estudiante ${membership.studentId}',
          email: student?.email ?? 'ID ${membership.studentId}',
          joinedAt: membership.joinedAt,
        ),
      );
    }
    mapped.sort((a, b) => a.name.compareTo(b.name));
    return mapped;
  }

  CourseStudent? _findStudent(List<CourseStudent> students, String studentId) {
    for (final student in students) {
      if (student.enrollment.studentId == studentId) {
        return student;
      }
    }
    return null;
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }
}

class _MembersSection extends StatelessWidget {
  final List<_GroupMemberViewModel> members;
  final bool isLoading;
  final bool isTeacherView;
  final bool isMember;
  final bool canJoin;
  final bool isJoining;
  final VoidCallback? onJoin;
  final bool showRestriction;
  final bool isGroupActive;
  final bool hasCapacity;
  final bool isLockedByOtherGroup;
  final int totalMembers;

  const _MembersSection({
    required this.members,
    required this.isLoading,
    required this.isTeacherView,
    required this.isMember,
    required this.canJoin,
    required this.isJoining,
    required this.onJoin,
    required this.showRestriction,
    required this.isGroupActive,
    required this.hasCapacity,
    required this.isLockedByOtherGroup,
    required this.totalMembers,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final actions = <Widget>[];

    if (isMember) {
      actions.add(
        InfoBanner(
          icon: Icons.verified_rounded,
          bgColor: AppTheme.successGreen.withValues(alpha: 0.12),
          fgColor: AppTheme.successGreen,
          text: 'Ya eres miembro de este grupo.',
        ),
      );
      if (showRestriction) {
        final color = isGroupActive ? Colors.orangeAccent : Colors.grey;
        final message = !isGroupActive
            ? 'Este grupo está suspendido temporalmente.'
            : 'Este grupo alcanzó el límite de integrantes disponibles.';
        actions.add(
          InfoBanner(
            icon: Icons.info_rounded,
            bgColor: color.withValues(alpha: 0.12),
            fgColor: color,
            text: message,
          ),
        );
      }
    } else if (canJoin && onJoin != null) {
      actions.add(
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: isJoining ? null : onJoin,
            icon: isJoining
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.group_add_rounded),
            label: Text(isJoining ? 'UNIENDO…' : 'UNIRME AL GRUPO'),
          ),
        ),
      );
    } else if (showRestriction) {
      final color = isGroupActive ? Colors.orangeAccent : Colors.grey;
      final message = !isGroupActive
          ? 'Este grupo está suspendido temporalmente.'
          : 'Este grupo alcanzó el límite de integrantes disponibles.';
      actions.add(
        InfoBanner(
          icon: Icons.info_rounded,
          bgColor: color.withValues(alpha: 0.12),
          fgColor: color,
          text: message,
        ),
      );
    } else if (!isTeacherView && !isLockedByOtherGroup) {
      actions.add(
        InfoBanner(
          icon: Icons.info_outline,
          bgColor: scheme.primary.withValues(alpha: 0.08),
          fgColor: scheme.primary,
          text:
              'Espera a que tu docente habilite los cupos o actualiza la lista desde el menú deslizando hacia abajo.',
        ),
      );
    }

    return SectionCard(
      title: 'Integrantes del grupo',
      leadingIcon: Icons.people_alt_rounded,
      count: totalMembers,
      countSuffix: 'integrantes',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (actions.isNotEmpty) ...[
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              actions[i],
            ],
            const SizedBox(height: 16),
          ],
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            )
          else if (members.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.2),
              ),
              child: Text(
                isTeacherView
                    ? 'Aún no hay integrantes en este grupo. Invita a tus estudiantes a unirse.'
                    : 'Aún no hay integrantes en este grupo. Únete para activar este equipo.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.8),
                    ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < members.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: EntryCard(
                      position: i + 1,
                      title: members[i].name,
                      subtitle: members[i].email,
                      trailing: MetaChip(
                        icon: Icons.event,
                        label: members[i].joinedLabel,
                      ),
                      chips: const [],
                      showShadow: false,
                      onTap: null,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _GroupMemberViewModel {
  final String name;
  final String email;
  final DateTime joinedAt;

  _GroupMemberViewModel({
    required this.name,
    required this.email,
    required this.joinedAt,
  });

  String get joinedLabel {
    final local = joinedAt.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }
}
