import '../../repositories/course_repository.dart';

class DeleteCourseUseCase {
  final CourseRepository repository;
  final Future<String?> Function() getAccessToken;

  DeleteCourseUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<void> execute(String courseId) async {
    final token = await getAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('No pudimos validar tu sesión.');
    }

    final deleted = await repository.deleteCourse(courseId, accessToken: token);
    if (!deleted) {
      throw Exception('No pudimos eliminar el curso. Intenta más tarde.');
    }
  }
}
