import '../../repositories/task_repository.dart';

class DeleteTaskUseCase {
  final TaskRepository repository;
  final Future<String> Function() getAccessToken;

  DeleteTaskUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<void> execute(String taskId) async {
    final token = await getAccessToken();
    await repository.deleteTask(taskId, accessToken: token);
  }
}
