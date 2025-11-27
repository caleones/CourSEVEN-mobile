import '../../repositories/learning_space_group_membership_repository.dart';

class LeaveGroupUseCase {
  final LearningSpaceGroupMembershipRepository repository;
  final Future<String> Function() getAccessToken;

  LeaveGroupUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<bool> execute({
    required String groupId,
    required String studentId,
  }) async {
    final token = await getAccessToken();

    final memberships = await repository.listMemberships(
      accessToken: token,
      filters: {
        'group_id': groupId,
        'student_id': studentId,
      },
    );

    if (memberships.isEmpty) {
      throw ArgumentError('Student is not a member of this group');
    }

    final membership = memberships.first;
    return repository.deleteMembership(membership.id, accessToken: token);
  }
}
