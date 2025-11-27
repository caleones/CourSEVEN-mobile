import '../../repositories/task_repository.dart';

class AutoRecalculateTaskWeightsUseCase {
  final TaskRepository repository;
  final Future<String> Function() getAccessToken;

  AutoRecalculateTaskWeightsUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<void> execute({required String learningSpaceId}) async {
    final token = await getAccessToken();
    if (token.isEmpty) {
      throw Exception('Sesión inválida.');
    }

    final tasks = await repository.listTasks(
      accessToken: token,
      filters: {'learning_space_id': learningSpaceId},
    );

    if (tasks.isEmpty) {
      return;
    }

    tasks.sort((a, b) => a.position.compareTo(b.position));

    final total = tasks.length;
    final baseShare = double.parse((100 / total).toStringAsFixed(2));
    var accumulated = 0.0;

    final updates = <Future>[];
    for (var i = 0; i < tasks.length; i++) {
      final isLast = i == tasks.length - 1;
      final targetWeight = isLast
          ? double.parse((100 - accumulated).toStringAsFixed(2))
          : baseShare;
      accumulated += targetWeight;

      if ((tasks[i].weight - targetWeight).abs() <= 0.01) {
        continue;
      }

      updates.add(
        repository.updateTask(
          tasks[i].id,
          {'weight': targetWeight},
          accessToken: token,
        ),
      );
    }

    if (updates.isEmpty) {
      return;
    }

    await Future.wait(updates);
  }
}
