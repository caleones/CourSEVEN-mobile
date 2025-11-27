import '../../models/lesson.dart';
import '../../repositories/lesson_repository.dart';

class UpdateLessonUseCase {
  final LessonRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateLessonUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<Lesson> execute({
    required String lessonId,
    String? title,
    String? description,
    bool? isActive,
  }) async {
    final updates = <String, dynamic>{};
    if (title != null) updates['title'] = title.trim();
    if (description != null) updates['description'] = description.trim();
    if (isActive != null) updates['is_active'] = isActive;
    if (updates.isEmpty) {
      throw Exception('No hay cambios para guardar');
    }
    final token = await getAccessToken();
    return repository.updateLesson(lessonId, updates, accessToken: token);
  }
}
