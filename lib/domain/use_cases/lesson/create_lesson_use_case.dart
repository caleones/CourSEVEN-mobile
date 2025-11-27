import '../../models/lesson.dart';
import '../../repositories/lesson_repository.dart';
import '../../repositories/task_repository.dart';

class CreateLessonUseCase {
  final LessonRepository repository;
  final TaskRepository taskRepository;
  final Future<String> Function() getAccessToken;

  CreateLessonUseCase({
    required this.repository,
    required this.taskRepository,
    required this.getAccessToken,
  });

  Future<Lesson> execute({
    required String learningSpaceId,
    required String title,
    String? description,
  }) async {
    final token = await getAccessToken();
    final nextPosition = await _resolveNextPosition(
      token: token,
      learningSpaceId: learningSpaceId,
    );
    final lesson = Lesson(
      id: '',
      learningSpaceId: learningSpaceId,
      title: title.trim(),
      description: (description ?? '').trim(),
      position: nextPosition,
      createdAt: DateTime.now(),
      isActive: true,
    );
    return repository.createLesson(lesson, accessToken: token);
  }

  Future<int> _resolveNextPosition({
    required String token,
    required String learningSpaceId,
  }) async {
    final lessons = await repository.listLessons(
      accessToken: token,
      filters: {'learning_space_id': learningSpaceId},
    );
    final tasks = await taskRepository.listTasks(
      accessToken: token,
      filters: {'learning_space_id': learningSpaceId},
    );

    final highestLesson = lessons.fold<int>(0, (max, lesson) {
      return lesson.position > max ? lesson.position : max;
    });
    final highestTask = tasks.fold<int>(0, (max, task) {
      return task.position > max ? task.position : max;
    });

    final highest = highestLesson > highestTask ? highestLesson : highestTask;
    return highest + 1;
  }
}
