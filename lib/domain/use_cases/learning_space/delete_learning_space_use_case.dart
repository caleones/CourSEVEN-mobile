import '../../repositories/learning_space_repository.dart';

class DeleteLearningSpaceUseCase {
  final LearningSpaceRepository repository;
  final Future<String> Function() getAccessToken;

  DeleteLearningSpaceUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<void> execute(String learningSpaceId) async {
    final token = await getAccessToken();
    if (token.isEmpty) {
      throw Exception('No pudimos validar tu sesión.');
    }

    final deleted = await repository.deleteLearningSpace(
      learningSpaceId,
      accessToken: token,
    );

    if (!deleted) {
      throw Exception('No pudimos eliminar este espacio.');
    }
  }
}
