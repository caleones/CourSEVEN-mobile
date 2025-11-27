import '../../models/task_submission.dart';
import '../../repositories/task_submission_repository.dart';

class GetSubmissionForStudentUseCase {
  final TaskSubmissionRepository repository;
  final Future<String> Function() getAccessToken;

  GetSubmissionForStudentUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<TaskSubmission?> execute({
    required String taskId,
    required String studentId,
  }) async {
    final token = await getAccessToken();
    final submissions = await repository.list(
      accessToken: token,
      filters: {
        'task_id': taskId,
        'student_id': studentId,
      },
    );
    if (submissions.isEmpty) return null;
    return submissions.first;
  }
}
