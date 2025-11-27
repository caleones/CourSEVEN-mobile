import '../../repositories/lesson_repository.dart';

class DeleteLessonUseCase {
  final LessonRepository repository;
  final Future<String> Function() getAccessToken;

  DeleteLessonUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<void> execute(String lessonId) async {
    final token = await getAccessToken();
    final deleted = await repository.deleteLesson(lessonId, accessToken: token);
    if (!deleted) {
      throw Exception('No se pudo eliminar la lección');
    }
  }
}
