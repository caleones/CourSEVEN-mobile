import '../../repositories/task_repository.dart';
import '../../models/task.dart';

class UpdateTaskWeightUseCase {
  final TaskRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateTaskWeightUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<Task> execute({
    required String taskId,
    required double newWeight,
  }) async {
    if (newWeight < 0 || newWeight > 100) {
      throw Exception('Peso inválido');
    }
    final token = await getAccessToken();
    return repository.updateTask(
      taskId,
      {'weight': newWeight},
      accessToken: token,
    );
  }
}
