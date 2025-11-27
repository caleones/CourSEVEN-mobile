import '../../models/course.dart';
import '../../repositories/course_repository.dart';

class UpdateCourseParams {
  final String courseId;
  final String name;
  final String description;
  final String? joinCode;
  final String? weightingMode;

  const UpdateCourseParams({
    required this.courseId,
    required this.name,
    required this.description,
    this.joinCode,
    this.weightingMode,
  });
}

class UpdateCourseUseCase {
  final CourseRepository repository;
  final Future<String?> Function() getAccessToken;

  UpdateCourseUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<Course> execute(UpdateCourseParams params) async {
    if (params.name.trim().length < 3) {
      throw Exception('El nombre debe tener al menos 3 caracteres.');
    }
    if (params.description.trim().isEmpty) {
      throw Exception('La descripción no puede estar vacía.');
    }

    final token = await getAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('No se pudo obtener el token de acceso.');
    }

    final payload = <String, dynamic>{
      'name': params.name.trim(),
      'description': params.description.trim(),
    };

    if (params.joinCode != null) {
      final cleaned = params.joinCode!.trim();
      if (cleaned.isEmpty) {
        payload['join_code'] = null;
      } else {
        payload['join_code'] = cleaned.toUpperCase();
      }
    }

    if (params.weightingMode != null) {
      final mode = params.weightingMode!.trim().toLowerCase();
      if (mode.isNotEmpty) {
        payload['weighting_mode'] = mode;
      }
    }

    return repository.updateCourse(
      params.courseId,
      payload,
      accessToken: token,
    );
  }
}
