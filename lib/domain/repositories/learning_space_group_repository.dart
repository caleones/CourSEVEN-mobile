import '../../core/services/roble_service.dart';
import '../models/learning_space_group.dart';
import 'roble_crud_repository.dart';

class LearningSpaceGroupRepository
    extends RobleCrudRepository<LearningSpaceGroup> {
  LearningSpaceGroupRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'learning_space_groups',
          fromJson: LearningSpaceGroup.fromJson,
          toJson: (group) => group.toJson(),
          idSelector: (group) => group.id,
          robleService: robleService,
        );

  Future<LearningSpaceGroup> createGroup(
    LearningSpaceGroup group, {
    required String accessToken,
  }) {
    return create(group, accessToken: accessToken);
  }

  Future<LearningSpaceGroup?> getGroupById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<LearningSpaceGroup>> listGroups({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<LearningSpaceGroup> updateGroup(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteGroup(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
