import '../../core/services/roble_service.dart';
import '../models/enrollment.dart';
import 'roble_crud_repository.dart';

Enrollment _enrollmentFromJson(JsonMap json) {
  return Enrollment(
    id: json['_id'] as String,
    studentId: json['student_id'] as String,
    courseId: json['course_id'] as String,
    enrolledAt: DateTime.parse(json['enrolled_at'] as String),
    isActive: (json['is_active'] as bool?) ?? true,
    status: (json['status'] as String?) ?? 'active',
  );
}

JsonMap _enrollmentToJson(Enrollment enrollment) {
  return {
    '_id': enrollment.id,
    'student_id': enrollment.studentId,
    'course_id': enrollment.courseId,
    'enrolled_at': enrollment.enrolledAt.toIso8601String(),
    'is_active': enrollment.isActive,
    'status': enrollment.status,
  };
}

class EnrollmentRepository extends RobleCrudRepository<Enrollment> {
  EnrollmentRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'enrollments',
          fromJson: _enrollmentFromJson,
          toJson: _enrollmentToJson,
          idSelector: (enrollment) => enrollment.id,
          robleService: robleService,
        );

  Future<Enrollment> createEnrollment(
    Enrollment enrollment, {
    required String accessToken,
  }) {
    return create(enrollment, accessToken: accessToken);
  }

  Future<Enrollment?> getEnrollmentById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<Enrollment>> getEnrollmentsByStudent(
    String studentId, {
    required String accessToken,
  }) {
    return list(accessToken: accessToken, filters: {'student_id': studentId});
  }

  Future<List<Enrollment>> getEnrollmentsByCourse(
    String courseId, {
    required String accessToken,
  }) {
    return list(accessToken: accessToken, filters: {'course_id': courseId});
  }

  Future<Enrollment> updateEnrollment(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteEnrollment(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }

  Future<int> getEnrollmentCountByCourse(
    String courseId, {
    required String accessToken,
  }) async {
    final enrollments = await list(
      accessToken: accessToken,
      filters: {
        'course_id': courseId,
        'is_active': 'true',
      },
    );
    return enrollments.length;
  }
}
