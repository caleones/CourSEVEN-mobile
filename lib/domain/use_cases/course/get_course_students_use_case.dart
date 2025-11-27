import '../../models/course.dart';
import '../../models/course_student.dart';
import '../../models/enrollment.dart';
import '../../models/user.dart';
import '../../repositories/course_repository.dart';
import '../../repositories/enrollment_repository.dart';
import '../../repositories/user_repository.dart';

class GetCourseStudentsUseCase {
  final EnrollmentRepository enrollmentRepository;
  final UserRepository userRepository;
  final CourseRepository courseRepository;
  final Future<String?> Function() getAccessToken;

  GetCourseStudentsUseCase({
    required this.enrollmentRepository,
    required this.userRepository,
    required this.courseRepository,
    required this.getAccessToken,
  });

  Future<List<CourseStudent>> execute(String courseId) async {
    if (courseId.isEmpty) {
      throw ArgumentError('courseId no puede ser vacío');
    }

    final token = await getAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('No se pudo obtener el token de acceso.');
    }

    final enrollments = await enrollmentRepository.getEnrollmentsByCourse(
      courseId,
      accessToken: token,
    );

    if (enrollments.isEmpty) {
      return const [];
    }

    final Course? course = await courseRepository.getCourseById(
      courseId,
      accessToken: token,
    );

    final students = <CourseStudent>[];
    for (final Enrollment enrollment in enrollments) {
      final User? user = await userRepository.getUserById(
        enrollment.studentId,
        accessToken: token,
      );
      if (user != null) {
        students.add(
          CourseStudent(
            enrollment: enrollment,
            user: user,
            course: course,
          ),
        );
      }
    }

    students.sort((a, b) => a.fullName.compareTo(b.fullName));
    return students;
  }
}
