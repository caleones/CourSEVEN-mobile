import '../../repositories/content_block_repository.dart';
import '../../repositories/task_submission_repository.dart';

class DeleteSubmissionWithBlocksUseCase {
  final TaskSubmissionRepository submissionRepository;
  final ContentBlockRepository contentBlockRepository;
  final Future<String> Function() getAccessToken;

  DeleteSubmissionWithBlocksUseCase({
    required this.submissionRepository,
    required this.contentBlockRepository,
    required this.getAccessToken,
  });

  Future<void> execute({required String submissionId}) async {
    final token = await getAccessToken();
    final blocks = await contentBlockRepository.list(
      accessToken: token,
      filters: {
        'owner_type': 'task_submission',
        'owner_id': submissionId,
      },
    );
    for (final block in blocks) {
      try {
        await contentBlockRepository.delete(block.id, accessToken: token);
      } catch (_) {
      }
    }
    await submissionRepository.delete(submissionId, accessToken: token);
  }
}
