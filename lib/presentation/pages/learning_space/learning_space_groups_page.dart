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
import '../../widgets/common/entry_card.dart';
import '../../widgets/common/hero_header_card.dart';
import '../../widgets/common/info_banner.dart';
import '../../widgets/common/meta_chip.dart';
import '../../widgets/common/section_card.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../common/hero_page_scaffold.dart';
import 'learning_space_group_create_page.dart';
import 'learning_space_group_detail_page.dart';

class LearningSpaceGroupsPage extends ConsumerStatefulWidget {
  final String learningSpaceId;
  final String learningSpaceName;
  final String courseName;
  final String courseId;
  final bool isTeacherView;

  const LearningSpaceGroupsPage({
    super.key,
    required this.learningSpaceId,
    required this.learningSpaceName,
    required this.courseName,
    required this.courseId,
    required this.isTeacherView,
  });

  @override
  ConsumerState<LearningSpaceGroupsPage> createState() =>
      _LearningSpaceGroupsPageState();
}

class _LearningSpaceGroupsPageState
    extends ConsumerState<LearningSpaceGroupsPage> {
  String? _joiningGroupId;

  Future<void> _refreshGroups() async {
    final futures = <Future<dynamic>>[
      ref.refresh(groupsProvider(widget.learningSpaceId).future),
    ];

    List<CourseStudent>? studentsSnapshot;
    if (!widget.isTeacherView) {
      final studentsAsync = ref.read(courseStudentsProvider(widget.courseId));
      studentsSnapshot = studentsAsync.maybeWhen(
        data: (data) => data,
        orElse: () => null,
      );
      futures.add(ref.refresh(courseStudentsProvider(widget.courseId).future));
    }

    final currentUser = ref.read(currentUserProvider);
    final activeCourseStudent = findActiveCourseStudent(
      user: currentUser,
      courseStudents: studentsSnapshot,
    );
    final resolvedStudentId = activeCourseStudent?.enrollment.studentId.trim();
    if (resolvedStudentId != null && resolvedStudentId.isNotEmpty) {
      futures.add(
        ref.refresh(studentMembershipsProvider(resolvedStudentId).future),
      );
    }

    await Future.wait(futures);
  }

  Future<void> _openCreateGroup() async {
    final created = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LearningSpaceGroupCreatePage(
          learningSpaceId: widget.learningSpaceId,
          learningSpaceName: widget.learningSpaceName,
          courseName: widget.courseName,
        ),
      ),
    );

    if (created != null) {
      await _refreshGroups();
    }
  }

  Future<void> _openGroupDetail(LearningSpaceGroup group) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LearningSpaceGroupDetailPage(
          group: group,
          courseId: widget.courseId,
          courseName: widget.courseName,
          learningSpaceName: widget.learningSpaceName,
          isTeacherView: widget.isTeacherView,
        ),
      ),
    );
  }

  Future<void> _joinGroup(LearningSpaceGroup group) async {
    final currentUser = ref.read(currentUserProvider);
    final studentsAsync = widget.isTeacherView
        ? null
        : ref.read(courseStudentsProvider(widget.courseId));
    final studentsSnapshot = studentsAsync?.maybeWhen(
      data: (data) => data,
      orElse: () => null,
    );
    final activeCourseStudent = findActiveCourseStudent(
      user: currentUser,
      courseStudents: studentsSnapshot,
    );
    final studentId = activeCourseStudent?.enrollment.studentId.trim();

    if (studentId == null || studentId.isEmpty) {
      final message = (studentsAsync?.isLoading ?? false)
          ? 'Estamos cargando tu perfil de estudiante para este curso. Intenta nuevamente en unos segundos.'
          : 'Necesitas una inscripción activa en este curso para unirte a un grupo.';
      await AppNotifications.showFailureDialog(
        context,
        title: 'No pudimos continuar',
        message: message,
      );
      return;
    }

    setState(() => _joiningGroupId = group.id);
    try {
      final joinUseCase = ref.read(joinGroupUseCaseProvider);
      await joinUseCase.execute(groupId: group.id, studentId: studentId);
      ref.invalidate(groupMembershipsProvider(group.id));
      ref.invalidate(studentMembershipsProvider(studentId));
      if (!mounted) return;
      await _refreshGroups();
      if (!mounted) return;
      AppNotifications.showSuccessToast(
        context,
        'Te uniste al grupo. Revisa el detalle para conocer a tu equipo.',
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
        setState(() => _joiningGroupId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(groupsProvider(widget.learningSpaceId));
    final currentUser = ref.watch(currentUserProvider);

    final courseStudentsAsync = widget.isTeacherView
        ? const AsyncData<List<CourseStudent>>(<CourseStudent>[])
        : ref.watch(courseStudentsProvider(widget.courseId));
    final courseStudents = courseStudentsAsync.maybeWhen(
      data: (data) => data,
      orElse: () => null,
    );

    final activeCourseStudent = findActiveCourseStudent(
      user: currentUser,
      courseStudents: courseStudents,
    );
    final resolvedStudentId = activeCourseStudent?.enrollment.studentId.trim();
    final hasStudentProfile =
        resolvedStudentId != null && resolvedStudentId.isNotEmpty;
    final userInactive = currentUser != null && !currentUser.isActiveUser;
    final profileStudentId = resolvedStudentId ?? '';

    final AsyncValue<List<LearningSpaceGroupMembership>>
        studentMembershipsAsync = hasStudentProfile
            ? ref.watch(studentMembershipsProvider(profileStudentId))
            : const AsyncValue.data(<LearningSpaceGroupMembership>[]);

    final bool isStudentProfileLoading = !widget.isTeacherView &&
        !hasStudentProfile &&
        !userInactive &&
        courseStudentsAsync.isLoading;
    final bool studentProfileError = !widget.isTeacherView &&
        !hasStudentProfile &&
        !userInactive &&
        courseStudentsAsync.hasError;

    final count = groupsAsync.maybeWhen<int?>(
      data: (groups) => groups.isEmpty ? null : groups.length,
      orElse: () => null,
    );

    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: widget.isTeacherView
          ? FloatingActionButton.extended(
              onPressed: _openCreateGroup,
              icon: const Icon(Icons.group_add_rounded),
              label: const Text('CREAR GRUPO'),
              backgroundColor: AppTheme.goldAccent,
              foregroundColor: AppTheme.premiumBlack,
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: SafeArea(
        child: HeroPageScaffold(
          onRefresh: _refreshGroups,
          scrollThreshold: 140,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            onMenuTap: null,
            subtitle: Text(
              widget.courseName,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
            title: widget.learningSpaceName,
            description: widget.isTeacherView
                ? 'Crea y administra equipos colaborativos para este espacio.'
                : 'Encuentra un grupo activo y coordina tus tareas con tu equipo.',
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: 'Equipos',
              leadingIcon: Icons.groups_rounded,
              count: count,
              countSuffix: 'grupos',
              child: groupsAsync.when(
                loading: () => const _GroupsLoader(),
                error: (_, __) => _GroupsError(onRetry: _refreshGroups),
                data: (groups) {
                  if (groups.isEmpty) {
                    return _EmptyGroupsHint(
                      isTeacherView: widget.isTeacherView,
                    );
                  }

                  final membershipList = studentMembershipsAsync.value ??
                      const <LearningSpaceGroupMembership>[];
                  final groupIds = groups.map((g) => g.id).toSet();
                  final membershipIdsInSpace = membershipList
                      .map((m) => m.groupId)
                      .where(groupIds.contains)
                      .toSet();
                  final hasMembershipInSpace = membershipIdsInSpace.isNotEmpty;

                  return Column(
                    children: [
                      if (!widget.isTeacherView &&
                          hasStudentProfile &&
                          studentMembershipsAsync.hasError)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _MembershipStateBanner(
                            onRetry: hasStudentProfile
                                ? () => ref.refresh(
                                    studentMembershipsProvider(profileStudentId)
                                        .future)
                                : null,
                          ),
                        ),
                      if (!widget.isTeacherView &&
                          !hasStudentProfile &&
                          !isStudentProfileLoading)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _StudentProfileBanner(
                            hasError: studentProfileError,
                            userInactive: userInactive,
                          ),
                        ),
                      for (var i = 0; i < groups.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _GroupEntryCard(
                            group: groups[i],
                            position: i + 1,
                            onTap: () => _openGroupDetail(groups[i]),
                            isTeacherView: widget.isTeacherView,
                            isMember:
                                membershipIdsInSpace.contains(groups[i].id),
                            lockedByOtherGroup:
                                !membershipIdsInSpace.contains(groups[i].id) &&
                                    hasMembershipInSpace,
                            isJoining: _joiningGroupId == groups[i].id,
                            canShowJoinAction: !widget.isTeacherView,
                            studentHasProfile: hasStudentProfile,
                            isStudentMembershipLoading:
                                studentMembershipsAsync.isLoading,
                            isStudentProfileLoading: isStudentProfileLoading,
                            studentProfileError: studentProfileError,
                            userInactive: userInactive,
                            onJoin: widget.isTeacherView
                                ? null
                                : () => _joinGroup(groups[i]),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupEntryCard extends ConsumerWidget {
  final LearningSpaceGroup group;
  final int position;
  final VoidCallback? onTap;
  final bool isTeacherView;
  final bool isMember;
  final bool lockedByOtherGroup;
  final bool isJoining;
  final bool canShowJoinAction;
  final bool studentHasProfile;
  final bool isStudentMembershipLoading;
  final bool isStudentProfileLoading;
  final bool studentProfileError;
  final bool userInactive;
  final Future<void> Function()? onJoin;

  const _GroupEntryCard({
    required this.group,
    required this.position,
    this.onTap,
    required this.isTeacherView,
    required this.isMember,
    required this.lockedByOtherGroup,
    required this.isJoining,
    required this.canShowJoinAction,
    required this.studentHasProfile,
    required this.isStudentMembershipLoading,
    required this.isStudentProfileLoading,
    required this.studentProfileError,
    required this.userInactive,
    this.onJoin,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membershipsAsync = ref.watch(groupMembershipsProvider(group.id));

    final memberCount = membershipsAsync.value?.length ?? 0;
    final hasMemberData = membershipsAsync.hasValue;

    final sizeLabel = group.maxMembers == 0
        ? 'Sin límite de integrantes'
        : 'Máx. ${group.maxMembers} integrantes';
    final memberLabel = hasMemberData
        ? (memberCount == 1 ? '1 integrante' : '$memberCount integrantes')
        : null;

    final isGroupActive = group.isActive;
    final hasCapacity =
        hasMemberData ? group.canAcceptMembers(memberCount) : true;
    final membershipLoadFailed = membershipsAsync.hasError;

    final String? blockerMessage;
    if (!studentHasProfile && canShowJoinAction) {
      if (isStudentProfileLoading) {
        blockerMessage = null;
      } else if (studentProfileError) {
        blockerMessage =
            'No pudimos confirmar tu perfil. Desliza hacia abajo para reintentar.';
      } else if (userInactive) {
        blockerMessage =
            'Tu inscripción en este curso no está activa. Consulta con soporte académico.';
      } else {
        blockerMessage =
            'No encontramos un perfil de estudiante activo en este curso.';
      }
    } else if (!isGroupActive) {
      blockerMessage = 'Este grupo está suspendido temporalmente.';
    } else if (!hasCapacity && hasMemberData) {
      blockerMessage = 'Este grupo alcanzó el límite de integrantes.';
    } else if (lockedByOtherGroup) {
      blockerMessage = null;
    } else if (membershipLoadFailed) {
      blockerMessage =
          'No pudimos obtener la disponibilidad del grupo. Intenta más tarde.';
    } else {
      blockerMessage = null;
    }

    final chips = <Widget>[
      MetaChip(
        icon: Icons.people_outline,
        label: sizeLabel,
      ),
      if (memberLabel != null)
        MetaChip(
          icon: Icons.person,
          label: memberLabel,
        ),
      MetaChip(
        icon: Icons.calendar_month_rounded,
        label: 'Creado ${_formatDate(group.createdAt)}',
      ),
    ];

    final trailing = isMember
        ? const Icon(Icons.verified_rounded, color: AppTheme.successGreen)
        : const Icon(Icons.chevron_right_rounded, color: AppTheme.goldAccent);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EntryCard(
          position: position,
          title: group.name,
          subtitle: isTeacherView ? 'Grupo del espacio' : 'Equipo colaborativo',
          trailing: trailing,
          chips: chips,
          showShadow: true,
          onTap: onTap,
        ),
        if (membershipsAsync.isLoading)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  'Actualizando disponibilidad…',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        if (isMember)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: InfoBanner(
              icon: Icons.verified_rounded,
              bgColor: AppTheme.successGreen.withValues(alpha: 0.12),
              fgColor: AppTheme.successGreen,
              text: 'Ya eres integrante de este grupo.',
            ),
          )
        else if (!isTeacherView && blockerMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: InfoBanner(
              icon: Icons.info_rounded,
              bgColor: Theme.of(context)
                  .colorScheme
                  .tertiaryContainer
                  .withValues(alpha: 0.25),
              fgColor: Theme.of(context).colorScheme.tertiary,
              text: blockerMessage,
            ),
          ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }
}

class _MembershipStateBanner extends StatelessWidget {
  final Future<void> Function()? onRetry;

  const _MembershipStateBanner({this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoBanner(
          icon: Icons.warning_amber_rounded,
          bgColor: Colors.orangeAccent.withValues(alpha: 0.12),
          fgColor: Colors.orangeAccent,
          text:
              'No pudimos verificar tus membresías. Algunos botones pueden mostrar información desactualizada.',
        ),
        if (onRetry != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => onRetry?.call(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('REINTENTAR'),
              ),
            ),
          ),
      ],
    );
  }
}

class _StudentProfileBanner extends StatelessWidget {
  final bool hasError;
  final bool userInactive;

  const _StudentProfileBanner({
    required this.hasError,
    required this.userInactive,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final message = userInactive
        ? 'Tu cuenta está inactiva. Comunícate con tu docente o soporte académico.'
        : hasError
            ? 'No pudimos validar tu perfil. Desliza hacia abajo para reintentar.'
            : 'No encontramos una inscripción activa en este curso.';

    return InfoBanner(
      icon: userInactive ? Icons.block_rounded : Icons.info_outline_rounded,
      bgColor: colorScheme.primary.withValues(alpha: 0.08),
      fgColor: colorScheme.primary,
      text: message,
    );
  }
}

class _GroupsLoader extends StatelessWidget {
  const _GroupsLoader();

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
        Expanded(
          child: Text(
            'Estamos trayendo los grupos más recientes…',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _GroupsError extends StatelessWidget {
  final Future<void> Function() onRetry;

  const _GroupsError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.error_outline, color: scheme.error),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'No pudimos cargar los grupos. Intenta nuevamente.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: scheme.error),
          ),
        ),
        TextButton(
          onPressed: onRetry,
          child: const Text('Reintentar'),
        ),
      ],
    );
  }
}

class _EmptyGroupsHint extends StatelessWidget {
  final bool isTeacherView;

  const _EmptyGroupsHint({required this.isTeacherView});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline, color: AppTheme.goldAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isTeacherView
                  ? 'Aún no hay grupos creados. Usa el botón "CREAR GRUPO" para armar equipos colaborativos.'
                  : 'Aún no hay grupos creados en este espacio. Tu docente los activará pronto.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.75),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
