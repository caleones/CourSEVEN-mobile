import '../../core/services/roble_service.dart';
import '../models/task_peer_review.dart';
import 'roble_crud_repository.dart';

class TaskPeerReviewRepository extends RobleCrudRepository<TaskPeerReview> {
  TaskPeerReviewRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'task_peer_reviews',
          fromJson: TaskPeerReview.fromJson,
          toJson: (review) => review.toJson(),
          idSelector: (review) => review.id,
          robleService: robleService,
        );

  Future<TaskPeerReview> createPeerReview(
    TaskPeerReview review, {
    required String accessToken,
  }) {
    return create(review, accessToken: accessToken);
  }

  Future<TaskPeerReview?> getPeerReviewById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<TaskPeerReview>> listPeerReviews({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<TaskPeerReview> updatePeerReview(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deletePeerReview(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
