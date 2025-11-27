import '../../models/task.dart';
import '../../repositories/lesson_repository.dart';
import '../../repositories/task_repository.dart';

class CreateTaskUseCase {
  final TaskRepository repository;
  final LessonRepository lessonRepository;
  final Future<String> Function() getAccessToken;

  CreateTaskUseCase({
    required this.repository,
    required this.lessonRepository,
    required this.getAccessToken,
  });

  Future<Task> execute({
    required String learningSpaceId,
    required String title,
    String? description,
    required String type,
    double? weight,
    double teacherRatio = 100.0,
    double peerRatio = 0.0,
    DateTime? dueDate,
    String? createdBy,
    int? position,
  }) async {
    if (!TaskType.isValid(type)) throw Exception('Tipo de tarea inválido');
    if ((teacherRatio + peerRatio).toStringAsFixed(2) != '100.00') {
      throw Exception('Los ratios profesor + peer deben sumar 100');
    }
    final resolvedWeight = weight == null
        ? 0.0
        : double.parse(weight.clamp(0, 100).toStringAsFixed(2));
    final token = await getAccessToken();
    final tasksFuture = repository.listTasks(
      accessToken: token,
      filters: {'learning_space_id': learningSpaceId},
    );
    final lessonsFuture = lessonRepository.listLessons(
      accessToken: token,
      filters: {'learning_space_id': learningSpaceId},
    );
    final existingTasks = await tasksFuture;
    final existingLessons = await lessonsFuture;
    final highestTask = existingTasks.fold<int>(0, (max, task) {
      return task.position > max ? task.position : max;
    });
    final highestLesson = existingLessons.fold<int>(0, (max, lesson) {
      return lesson.position > max ? lesson.position : max;
    });
    final resolvedPosition = position ??
        (highestTask > highestLesson ? highestTask : highestLesson) + 1;
    final task = Task(
      id: '',
      learningSpaceId: learningSpaceId,
      title: title.trim(),
      description: description?.trim(),
      position: resolvedPosition,
      type: type,
      weight: resolvedWeight,
      dueDate: dueDate,
      teacherRatio: teacherRatio,
      peerRatio: peerRatio,
      createdBy: createdBy ?? 'system',
      createdAt: DateTime.now(),
      isActive: true,
    );
    return repository.createTask(task, accessToken: token);
  }
}
