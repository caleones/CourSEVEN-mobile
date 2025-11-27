import '../../models/task_peer_review.dart';
import '../../repositories/task_peer_review_repository.dart';

class ListPeerReviewsForSubmissionUseCase {
  final TaskPeerReviewRepository repository;
  final Future<String> Function() getAccessToken;

  ListPeerReviewsForSubmissionUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<TaskPeerReview>> execute({
    required String submissionId,
  }) async {
    final token = await getAccessToken();

    return repository.listPeerReviews(
      accessToken: token,
      filters: {'submission_id': submissionId},
    );
  }
}
