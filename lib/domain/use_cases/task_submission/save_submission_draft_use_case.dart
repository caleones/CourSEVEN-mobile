import '../../models/task_submission.dart';
import '../../repositories/task_submission_repository.dart';

class SaveSubmissionDraftUseCase {
  final TaskSubmissionRepository repository;
  final Future<String> Function() getAccessToken;

  SaveSubmissionDraftUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<TaskSubmission> execute({
    required String taskId,
    String? studentId,
    String? groupId,
    String? existingSubmissionId,
  }) async {
    final token = await getAccessToken();
    if (existingSubmissionId != null) {
      final payload = <String, dynamic>{
        'status': TaskSubmissionStatus.draft,
        'is_draft': true,
      };
      return repository.updateSubmission(
        existingSubmissionId,
        payload,
        accessToken: token,
      );
    }
    final submission = TaskSubmission(
      id: '',
      taskId: taskId,
      studentId: studentId,
      groupId: groupId,
      status: TaskSubmissionStatus.draft,
      submittedAt: null,
      isDraft: true,
      isEditing: false,
      whoIsEditing: null,
      teacherGrade: null,
      teacherFeedback: null,
      createdAt: DateTime.now(),
      isActive: true,
    );
    return repository.createSubmission(submission, accessToken: token);
  }
}
