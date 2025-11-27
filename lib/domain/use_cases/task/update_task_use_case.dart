import '../../models/task.dart';
import '../../repositories/task_repository.dart';

class UpdateTaskUseCase {
  final TaskRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateTaskUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<Task> execute({
    required String taskId,
    String? title,
    String? description,
    DateTime? dueDate,
    double? weight,
    String? type,
    double? teacherRatio,
    double? peerRatio,
    bool? isActive,
  }) async {
    final updates = <String, dynamic>{};
    if (title != null) updates['title'] = title.trim();
    if (description != null) updates['description'] = description.trim();
    if (dueDate != null) updates['due_date'] = dueDate.toIso8601String();
    if (weight != null) updates['weight'] = weight;
    if (type != null) updates['type'] = type;
    if (teacherRatio != null) updates['teacher_ratio'] = teacherRatio;
    if (peerRatio != null) updates['peer_ratio'] = peerRatio;
    if (isActive != null) updates['is_active'] = isActive;

    if (updates.isEmpty) {
      throw Exception('No hay cambios para guardar en la tarea.');
    }

    final token = await getAccessToken();
    return repository.updateTask(taskId, updates, accessToken: token);
  }
}
