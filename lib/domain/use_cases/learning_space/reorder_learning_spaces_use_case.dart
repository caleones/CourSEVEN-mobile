import '../../repositories/learning_space_repository.dart';
import '../../models/learning_space.dart';

class ReorderLearningSpacesUseCase {
  final LearningSpaceRepository repository;
  final Future<String> Function() getAccessToken;

  ReorderLearningSpacesUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<LearningSpace>> execute(List<String> orderedIds) async {
    final token = await getAccessToken();
    final updated = <LearningSpace>[];
    for (var i = 0; i < orderedIds.length; i++) {
      final id = orderedIds[i];
      final position = i + 1;
      final space = await repository.updateLearningSpace(
        id,
        {'position': position},
        accessToken: token,
      );
      updated.add(space);
    }
    updated.sort((a, b) => a.position.compareTo(b.position));
    return updated;
  }
}
