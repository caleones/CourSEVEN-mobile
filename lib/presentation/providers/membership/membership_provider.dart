import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/learning_space_group_membership.dart';
import '../../../domain/use_cases/learning_space_group_membership/join_group_use_case.dart';
import '../../../domain/use_cases/learning_space_group_membership/leave_group_use_case.dart';
import '../../../domain/use_cases/learning_space_group_membership/list_group_members_use_case.dart';
import '../../../domain/use_cases/learning_space_group_membership/list_student_memberships_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

final joinGroupUseCaseProvider = Provider<JoinGroupUseCase>((ref) {
  return JoinGroupUseCase(
    membershipRepository:
        ref.watch(learningSpaceGroupMembershipRepositoryProvider),
    groupRepository: ref.watch(learningSpaceGroupRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final leaveGroupUseCaseProvider = Provider<LeaveGroupUseCase>((ref) {
  return LeaveGroupUseCase(
    repository: ref.watch(learningSpaceGroupMembershipRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final listGroupMembersUseCaseProvider =
    Provider<ListGroupMembersUseCase>((ref) {
  return ListGroupMembersUseCase(
    repository: ref.watch(learningSpaceGroupMembershipRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final groupMembershipsProvider = FutureProvider.autoDispose
    .family<List<LearningSpaceGroupMembership>, String>((ref, groupId) async {
  if (groupId.isEmpty) return const [];
  final useCase = ref.watch(listGroupMembersUseCaseProvider);
  return await useCase.execute(groupId: groupId);
});

final listStudentMembershipsUseCaseProvider =
    Provider<ListStudentMembershipsUseCase>((ref) {
  return ListStudentMembershipsUseCase(
    repository: ref.watch(learningSpaceGroupMembershipRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final studentMembershipsProvider = FutureProvider.autoDispose
    .family<List<LearningSpaceGroupMembership>, String>((ref, studentId) async {
  if (studentId.isEmpty) return const [];
  final useCase = ref.watch(listStudentMembershipsUseCaseProvider);
  return await useCase.execute(studentId: studentId);
});
