import 'dart:math';

import '../../models/course.dart';
import '../../repositories/course_repository.dart';

class CreateCourseParams {
  final String name;
  final String description;
  final String teacherId;
  final String? joinCode;

  const CreateCourseParams({
    required this.name,
    required this.description,
    required this.teacherId,
    this.joinCode,
  });
}

class CreateCourseUseCase {
  final CourseRepository repository;
  final Future<String> Function() getAccessToken;
  @Deprecated('Course limits removed; kept for legacy references.')
  static const int maxCoursesPerTeacher = 0;
  final Random _random = Random();

  CreateCourseUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<Course> execute(CreateCourseParams params) async {
    final token = await getAccessToken();
    final joinCode = await _generateUniqueJoinCode(accessToken: token);

    final newCourse = Course(
      id: '',
      name: params.name.trim(),
      description: params.description.trim(),
      joinCode: joinCode,
      teacherId: params.teacherId,
      createdAt: DateTime.now(),
      isActive: true,
    );
    return repository.createCourse(newCourse, accessToken: token);
  }

  Future<String> _generateUniqueJoinCode({required String accessToken}) async {
    while (true) {
      final candidate = _generateJoinCode();
      final existing = await repository.getCourseByJoinCode(
        candidate,
        accessToken: accessToken,
      );
      if (existing == null) {
        return candidate;
      }
      // Loop continues until we find a free code; collisions are highly unlikely.
    }
  }

  String _generateJoinCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final buffer = StringBuffer();
    for (var i = 0; i < 6; i++) {
      buffer.write(alphabet[_random.nextInt(alphabet.length)]);
    }
    return buffer.toString();
  }
}
