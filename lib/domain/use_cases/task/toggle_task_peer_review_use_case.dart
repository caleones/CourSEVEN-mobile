import '../../repositories/task_repository.dart';
import '../../models/task.dart';

class ToggleTaskPeerReviewUseCase {
  final TaskRepository repository;
  final Future<String> Function() getAccessToken;

  ToggleTaskPeerReviewUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<Task> execute({
    required String taskId,
    required bool enablePeerReview,
  }) async {
    final token = await getAccessToken();
    // Ajusta ratios: si se habilita peer review se requiere peerRatio > 0.
    final updates = <String, dynamic>{};
    if (enablePeerReview) {
      updates['peer_ratio'] = 20.0; // Valor inicial sugerido
      updates['teacher_ratio'] = 80.0;
    } else {
      updates['peer_ratio'] = 0.0;
      updates['teacher_ratio'] = 100.0;
    }
    return repository.updateTask(taskId, updates, accessToken: token);
  }
}
