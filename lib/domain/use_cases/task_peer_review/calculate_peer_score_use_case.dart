import '../../repositories/task_peer_review_repository.dart';

class CalculatePeerScoreUseCase {
  final TaskPeerReviewRepository repository;
  final Future<String> Function() getAccessToken;

  CalculatePeerScoreUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  /// Calcula el promedio de los peer reviews para una entrega
  Future<double> execute({
    required String submissionId,
  }) async {
    final token = await getAccessToken();

    final reviews = await repository.listPeerReviews(
      accessToken: token,
      filters: {'submission_id': submissionId},
    );

    if (reviews.isEmpty) return 0.0;

    final sum = reviews.fold(0.0, (acc, review) => acc + review.score);
    return sum / reviews.length;
  }
}
