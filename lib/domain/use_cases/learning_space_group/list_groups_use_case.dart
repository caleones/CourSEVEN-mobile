import '../../models/learning_space_group.dart';
import '../../repositories/learning_space_group_repository.dart';

class ListGroupsUseCase {
  final LearningSpaceGroupRepository repository;
  final Future<String> Function() getAccessToken;

  ListGroupsUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<LearningSpaceGroup>> execute({
    required String learningSpaceId,
  }) async {
    final token = await getAccessToken();

    return repository.listGroups(
      accessToken: token,
      filters: {'learning_space_id': learningSpaceId},
    );
  }
}
