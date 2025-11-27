import '../../models/lesson.dart';
import '../../repositories/lesson_repository.dart';

class ListLessonsUseCase {
  final LessonRepository repository;
  final Future<String> Function() getAccessToken;

  ListLessonsUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<Lesson>> execute(String learningSpaceId) async {
    final token = await getAccessToken();
    final lessons = await repository.listLessons(
      accessToken: token,
      filters: {'learning_space_id': learningSpaceId},
    );
    lessons.sort((a, b) => a.position.compareTo(b.position));
    return lessons;
  }
}
