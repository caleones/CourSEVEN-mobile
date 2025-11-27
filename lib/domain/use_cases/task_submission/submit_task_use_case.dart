import '../../models/task.dart';
import '../../models/task_submission.dart';
import '../../repositories/task_submission_repository.dart';

class SubmitTaskUseCase {
  final TaskSubmissionRepository repository;
  final Future<String> Function() getAccessToken;

  SubmitTaskUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<TaskSubmission> execute({
    required String submissionId,
    required Task task,
  }) async {
    if (task.isExpired) {
      throw Exception(
        'La tarea venció el ${task.dueDate!.toLocal()}. No puedes enviar esta entrega.',
      );
    }
    final token = await getAccessToken();
    final payload = <String, dynamic>{
      'status': 'submitted',
      'submitted_at': DateTime.now().toIso8601String(),
      'is_draft': false,
    };
    if (task.isGroupTask) {
      payload['is_editing'] = false;
      payload['who_is_editing'] = null;
    }
    return repository.updateSubmission(
      submissionId,
      payload,
      accessToken: token,
    );
  }
}
