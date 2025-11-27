import '../../models/learning_space.dart';
import '../../repositories/learning_space_repository.dart';

class ListLearningSpacesUseCase {
  final LearningSpaceRepository repository;
  final Future<String> Function() getAccessToken;

  ListLearningSpacesUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<LearningSpace>> execute(String courseId) async {
    final token = await getAccessToken();
    final spaces = await repository.listLearningSpaces(
      accessToken: token,
      filters: {'course_id': courseId},
    );
    spaces.sort((a, b) => a.position.compareTo(b.position));
    return spaces;
  }
}
