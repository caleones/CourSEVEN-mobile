import '../../models/learning_space.dart';
import '../../repositories/learning_space_repository.dart';

class UpdateLearningSpaceWeightUseCase {
  final LearningSpaceRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateLearningSpaceWeightUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<LearningSpace> execute({
    required String learningSpaceId,
    required double newWeight,
  }) async {
    if (newWeight < 0 || newWeight > 100) {
      throw Exception('Peso inválido: $newWeight');
    }
    final token = await getAccessToken();
    return repository.updateLearningSpace(
      learningSpaceId,
      {'weight': newWeight},
      accessToken: token,
    );
  }
}
