import '../../models/task_peer_review.dart';
import '../../repositories/task_peer_review_repository.dart';

class CreateTaskPeerReviewUseCase {
  final TaskPeerReviewRepository repository;
  final Future<String> Function() getAccessToken;

  CreateTaskPeerReviewUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<TaskPeerReview> execute({
    required String taskId,
    required String reviewerId,
    required String submissionId,
    required String targetStudentId,
    PeerReviewRubric? rubric,
  }) async {
    final token = await getAccessToken();

    final effectiveRubric = rubric ?? PeerReviewRubric.standard();
    final score = effectiveRubric.weightedScore;

    final review = TaskPeerReview(
      id: '',
      taskId: taskId,
      submissionId: submissionId,
      reviewerId: reviewerId,
      targetStudentId: targetStudentId,
      rubric: effectiveRubric,
      score: score,
      createdAt: DateTime.now(),
    );

    return repository.createPeerReview(
      review,
      accessToken: token,
    );
  }
}
