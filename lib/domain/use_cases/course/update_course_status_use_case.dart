import '../../models/course.dart';
import '../../repositories/course_repository.dart';

class UpdateCourseStatusUseCase {
  final CourseRepository repository;
  final Future<String?> Function() getAccessToken;

  UpdateCourseStatusUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<Course> execute({
    required String courseId,
    required bool isActive,
  }) async {
    final token = await getAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('No pudimos validar tu sesión.');
    }

    return repository.updateCourse(
      courseId,
      {'is_active': isActive},
      accessToken: token,
    );
  }
}
