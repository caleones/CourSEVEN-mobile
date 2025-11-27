import '../../domain/models/course_student.dart';
import '../../domain/models/user.dart';

CourseStudent? findActiveCourseStudent({
  required User? user,
  required List<CourseStudent>? courseStudents,
}) {
  if (user == null || !(user.isActiveUser)) return null;
  if (courseStudents == null || courseStudents.isEmpty) return null;

  final normalizedEmail = user.email.trim().toLowerCase();
  for (final courseStudent in courseStudents) {
    if (!courseStudent.isActive) continue;
    if (!courseStudent.enrollment.isActiveEnrollment) continue;
    if (!courseStudent.user.isActiveUser) continue;

    final matchesUser = courseStudent.user.id == user.id;
    final matchesEmail = normalizedEmail.isNotEmpty &&
        courseStudent.user.email.trim().toLowerCase() == normalizedEmail;

    if (matchesUser || matchesEmail) {
      final studentId = courseStudent.enrollment.studentId.trim();
      if (studentId.isNotEmpty) {
        return courseStudent;
      }
    }
  }
  return null;
}

String? resolveStudentIdFromCourse({
  required User? user,
  required List<CourseStudent>? courseStudents,
}) {
  final courseStudent =
      findActiveCourseStudent(user: user, courseStudents: courseStudents);
  if (courseStudent == null) return null;
  final trimmed = courseStudent.enrollment.studentId.trim();
  return trimmed.isEmpty ? null : trimmed;
}
