import '../../core/services/roble_service.dart';
import '../models/learning_space.dart';
import 'roble_crud_repository.dart';

class LearningSpaceRepository extends RobleCrudRepository<LearningSpace> {
  LearningSpaceRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'learning_spaces',
          fromJson: LearningSpace.fromJson,
          toJson: (space) => space.toJson(),
          idSelector: (space) => space.id,
          robleService: robleService,
        );

  Future<LearningSpace> createLearningSpace(
    LearningSpace space, {
    required String accessToken,
  }) {
    return create(space, accessToken: accessToken);
  }

  Future<LearningSpace?> getLearningSpaceById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<LearningSpace>> listLearningSpaces({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<LearningSpace> updateLearningSpace(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteLearningSpace(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
