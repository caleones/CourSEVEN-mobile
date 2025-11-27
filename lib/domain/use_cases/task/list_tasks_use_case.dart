import '../../models/task.dart';
import '../../repositories/task_repository.dart';

class ListTasksUseCase {
  final TaskRepository repository;
  final Future<String> Function() getAccessToken;

  ListTasksUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<Task>> execute(String learningSpaceId) async {
    final token = await getAccessToken();
    final tasks = await repository.listTasks(
      accessToken: token,
      filters: {'learning_space_id': learningSpaceId},
    );
    tasks.sort((a, b) {
      final positionComparison = a.position.compareTo(b.position);
      if (positionComparison != 0) return positionComparison;
      return a.createdAt.compareTo(b.createdAt);
    });
    return tasks;
  }
}
