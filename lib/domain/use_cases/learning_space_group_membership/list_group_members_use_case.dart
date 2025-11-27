import '../../models/learning_space_group_membership.dart';
import '../../repositories/learning_space_group_membership_repository.dart';

class ListGroupMembersUseCase {
  final LearningSpaceGroupMembershipRepository repository;
  final Future<String> Function() getAccessToken;

  ListGroupMembersUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<LearningSpaceGroupMembership>> execute({
    required String groupId,
  }) async {
    final token = await getAccessToken();

    return repository.listMemberships(
      accessToken: token,
      filters: {'group_id': groupId},
    );
  }
}
