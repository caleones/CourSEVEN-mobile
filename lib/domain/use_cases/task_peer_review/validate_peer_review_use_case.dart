import '../../models/peer_review_health_check_result.dart';
import '../../models/task_peer_review.dart';
import '../../../core/services/ai_service.dart';

class ValidatePeerReviewUseCase {
  final AiService aiService;

  ValidatePeerReviewUseCase({required this.aiService});

  Future<PeerReviewHealthCheckResult> execute({
    required PeerReviewRubric rubric,
    String? reviewerLabel,
    String? targetLabel,
    String? taskTitle,
  }) async {
    return aiService.validatePeerReview(
      rubric: rubric,
      reviewerLabel: reviewerLabel,
      targetLabel: targetLabel,
      taskTitle: taskTitle,
    );
  }
}