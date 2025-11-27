import '../../repositories/lesson_repository.dart';
import '../../repositories/task_repository.dart';

enum LearningSpaceContentType { lesson, task }

class LearningSpaceContentOrder {
  final String id;
  final LearningSpaceContentType type;

  const LearningSpaceContentOrder({
    required this.id,
    required this.type,
  });
}

class ReorderLearningSpaceContentUseCase {
  final LessonRepository lessonRepository;
  final TaskRepository taskRepository;
  final Future<String> Function() getAccessToken;

  ReorderLearningSpaceContentUseCase({
    required this.lessonRepository,
    required this.taskRepository,
    required this.getAccessToken,
  });

  Future<void> execute(List<LearningSpaceContentOrder> orderedItems) async {
    if (orderedItems.isEmpty) return;
    final token = await getAccessToken();
    if (token.isEmpty) {
      throw Exception('No se pudo autenticar la operación.');
    }

    final updates = <Future>[];
    for (var i = 0; i < orderedItems.length; i++) {
      final descriptor = orderedItems[i];
      final position = i + 1;
      switch (descriptor.type) {
        case LearningSpaceContentType.lesson:
          updates.add(
            lessonRepository.updateLesson(
              descriptor.id,
              {'position': position},
              accessToken: token,
            ),
          );
          break;
        case LearningSpaceContentType.task:
          updates.add(
            taskRepository.updateTask(
              descriptor.id,
              {'position': position},
              accessToken: token,
            ),
          );
          break;
      }
    }

    await Future.wait(updates);
  }
}
