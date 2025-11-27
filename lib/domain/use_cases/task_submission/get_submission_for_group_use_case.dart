import '../../models/task_submission.dart';
import '../../repositories/task_submission_repository.dart';

class GetSubmissionForGroupUseCase {
  final TaskSubmissionRepository repository;
  final Future<String> Function() getAccessToken;

  GetSubmissionForGroupUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<TaskSubmission?> execute({
    required String taskId,
    required String groupId,
  }) async {
    final token = await getAccessToken();
    final submissions = await repository.list(
      accessToken: token,
      filters: {
        'task_id': taskId,
        'group_id': groupId,
      },
    );
    if (submissions.isEmpty) return null;
    return submissions.first;
  }
}
