import '../../models/course.dart';
import '../../repositories/course_repository.dart';

class GetCourseDetailsUseCase {
  final CourseRepository repository;
  final Future<String> Function() getAccessToken;

  GetCourseDetailsUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<Course?> execute(String courseId) async {
    final token = await getAccessToken();
    return repository.getCourseById(courseId, accessToken: token);
  }
}
