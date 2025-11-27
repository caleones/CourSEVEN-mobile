import '../../models/task_peer_review.dart';
import '../../repositories/task_peer_review_repository.dart';

class UpdateTaskPeerReviewUseCase {
  final TaskPeerReviewRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateTaskPeerReviewUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<TaskPeerReview> execute({
    required String reviewId,
    PeerReviewRubric? rubric,
    Map<String, double>? criterionScores,
  }) async {
    final token = await getAccessToken();

    final existing = await repository.getPeerReviewById(
      reviewId,
      accessToken: token,
    );

    if (existing == null) {
      throw ArgumentError('Peer review not found for id $reviewId');
    }

    if (rubric == null &&
        (criterionScores == null || criterionScores.isEmpty)) {
      throw ArgumentError('Provide a rubric or criterion scores to update');
    }

    final sanitizedScores = _sanitizeScores(criterionScores);

    PeerReviewRubric effectiveRubric = rubric ?? existing.rubric;
    if (sanitizedScores.isNotEmpty) {
      effectiveRubric = effectiveRubric.applyScoreUpdates(sanitizedScores);
    }

    final updates = <String, dynamic>{
      'rubric_scores': effectiveRubric.toJson(),
      'score': effectiveRubric.weightedScore,
    };

    return repository.updatePeerReview(
      reviewId,
      updates,
      accessToken: token,
    );
  }

  Map<String, double> _sanitizeScores(Map<String, double>? scores) {
    if (scores == null) return const <String, double>{};

    final sanitized = <String, double>{};
    for (final entry in scores.entries) {
      final value = entry.value;
      if (value.isNaN) {
        throw ArgumentError('Score for ${entry.key} cannot be NaN');
      }
      if (value < 0) {
        throw ArgumentError('Score for ${entry.key} cannot be negative');
      }
      if (value > PeerReviewCriterionScore.maxScore) {
        throw ArgumentError(
          'Score for ${entry.key} cannot exceed ${PeerReviewCriterionScore.maxScore}',
        );
      }
      sanitized[entry.key] = value;
    }

    return sanitized;
  }
}
