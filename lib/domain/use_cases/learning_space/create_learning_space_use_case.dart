import '../../models/learning_space.dart';
import '../../repositories/learning_space_repository.dart';

class CreateLearningSpaceUseCase {
  final LearningSpaceRepository repository;
  final Future<String> Function() getAccessToken;

  CreateLearningSpaceUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<LearningSpace> execute({
    required String courseId,
    required String name,
    String? description,
    double? weight,
    int? position,
  }) async {
    final token = await getAccessToken();
    final space = LearningSpace(
      id: '',
      courseId: courseId,
      name: name.trim(),
      description: description?.trim(),
      position: position ?? 0,
      weight: weight ?? 0,
      createdAt: DateTime.now(),
      isActive: true,
    );
    return repository.createLearningSpace(space, accessToken: token);
  }
}
