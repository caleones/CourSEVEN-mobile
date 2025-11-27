import 'course.dart';
import 'enrollment.dart';
import 'user.dart';

class CourseStudent {
  final Enrollment enrollment;
  final User user;
  final Course? course;

  const CourseStudent({
    required this.enrollment,
    required this.user,
    this.course,
  });

  String get fullName => user.fullName;

  String get email => user.email;

  DateTime get enrolledAt => enrollment.enrolledAt;

  bool get canAccessCourse =>
      (course?.isActive ?? true) && enrollment.canAccessCourse;

  bool get isActive => canAccessCourse;

  bool get isSuspended => enrollment.isSuspended;
}
