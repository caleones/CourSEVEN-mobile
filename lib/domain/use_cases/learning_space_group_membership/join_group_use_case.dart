import '../../models/learning_space_group_membership.dart';
import '../../repositories/learning_space_group_repository.dart';
import '../../repositories/learning_space_group_membership_repository.dart';

class JoinGroupUseCase {
  final LearningSpaceGroupMembershipRepository membershipRepository;
  final LearningSpaceGroupRepository groupRepository;
  final Future<String> Function() getAccessToken;

  JoinGroupUseCase({
    required this.membershipRepository,
    required this.groupRepository,
    required this.getAccessToken,
  });

  Future<LearningSpaceGroupMembership> execute({
    required String groupId,
    required String studentId,
  }) async {
    final token = await getAccessToken();

    // Verificar capacidad del grupo
    final group =
        await groupRepository.getGroupById(groupId, accessToken: token);
    if (group == null) {
      throw ArgumentError('Group not found');
    }

    // Verificar si ya es miembro
    final existing = await membershipRepository.listMemberships(
      accessToken: token,
      filters: {
        'group_id': groupId,
        'student_id': studentId,
      },
    );

    if (existing.isNotEmpty) {
      throw ArgumentError('Student is already a member of this group');
    }

    // Verificar capacidad si está definida
    if (group.hasCapacityLimit) {
      final currentMembers = await membershipRepository.listMemberships(
        accessToken: token,
        filters: {'group_id': groupId},
      );

      if (!group.canAcceptMembers(currentMembers.length)) {
        throw ArgumentError('Group is at full capacity');
      }
    }

    final membership = LearningSpaceGroupMembership(
      id: '',
      groupId: groupId,
      studentId: studentId,
      joinedAt: DateTime.now(),
      isActive: true,
    );

    return membershipRepository.createMembership(membership,
        accessToken: token);
  }
}
