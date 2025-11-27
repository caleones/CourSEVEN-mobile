import '../../models/enrollment.dart';
import '../../repositories/enrollment_repository.dart';
import '../../repositories/course_repository.dart';

class EnrollToCourseParams {
  final String userId;
  final String joinCode;
  const EnrollToCourseParams({required this.userId, required this.joinCode});
}

class EnrollToCourseUseCase {
  final EnrollmentRepository _enrollmentRepository;
  final CourseRepository _courseRepository;
  final Future<String> Function() getAccessToken;

  EnrollToCourseUseCase({
    required EnrollmentRepository enrollmentRepository,
    required CourseRepository courseRepository,
    required this.getAccessToken,
  })  : _enrollmentRepository = enrollmentRepository,
        _courseRepository = courseRepository;

  Future<Enrollment> call(EnrollToCourseParams p) async {
    final token = await getAccessToken();

    final course = await _courseRepository.getCourseByJoinCode(
      p.joinCode,
      accessToken: token,
    );
    if (course == null) {
      throw Exception('Código inexistente');
    }

    if (!course.isActive) {
      throw Exception('Curso inactivo');
    }

    if (course.teacherId == p.userId) {
      throw Exception(
          'No puedes inscribirte como estudiante en tu propio curso');
    }

    final myEnrollments = await _enrollmentRepository.getEnrollmentsByStudent(
      p.userId,
      accessToken: token,
    );
    Enrollment? existing;
    for (final e in myEnrollments) {
      if (e.courseId == course.id) {
        existing = e;
        break;
      }
    }

    if (existing != null) {
      if (existing.isSuspended) {
        throw Exception(
          'Tu participación en este curso está suspendida. Contacta a tu docente.',
        );
      }
      if (existing.canAccessCourse) {
        throw Exception('Ya estás inscrito en este curso');
      }

      final reactivated = await _enrollmentRepository.updateEnrollment(
        existing.id,
        {
          'is_active': true,
          'status': 'active',
          'enrolled_at': DateTime.now().toIso8601String(),
        },
        accessToken: token,
      );
      return reactivated;
    }

    final now = DateTime.now();
    final enrollment = Enrollment(
      id: '',
      studentId: p.userId,
      courseId: course.id,
      enrolledAt: now,
      isActive: true,
      status: 'active',
    );
    final created = await _enrollmentRepository.createEnrollment(
      enrollment,
      accessToken: token,
    );
    return created;
  }
}
