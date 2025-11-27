import '../../models/task_submission.dart';
import '../../repositories/task_submission_repository.dart';

class UpdateSubmissionEditingStateUseCase {
  final TaskSubmissionRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateSubmissionEditingStateUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<TaskSubmission> execute({
    required String submissionId,
    required bool isEditing,
    String? editorUserId,
  }) async {
    final token = await getAccessToken();
    final payload = <String, dynamic>{
      'is_editing': isEditing,
      'who_is_editing': isEditing ? editorUserId : null,
    };
    return repository.updateSubmission(
      submissionId,
      payload,
      accessToken: token,
    );
  }
}
