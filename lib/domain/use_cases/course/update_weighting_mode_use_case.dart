import '../../models/course.dart';
import '../../repositories/course_repository.dart';

class UpdateWeightingModeUseCase {
  final CourseRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateWeightingModeUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<Course> execute({
    required String courseId,
    required String newMode,
  }) async {
    if (newMode != 'auto' && newMode != 'manual') {
      throw Exception('Modo de ponderación inválido: $newMode');
    }
    final token = await getAccessToken();
    return repository.updateCourse(
      courseId,
      {'weighting_mode': newMode},
      accessToken: token,
    );
  }
}
