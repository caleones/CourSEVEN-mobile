import '../../core/services/roble_service.dart';
import '../models/learning_space_group_membership.dart';
import 'roble_crud_repository.dart';

class LearningSpaceGroupMembershipRepository
    extends RobleCrudRepository<LearningSpaceGroupMembership> {
  LearningSpaceGroupMembershipRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'learning_space_group_memberships',
          fromJson: LearningSpaceGroupMembership.fromJson,
          toJson: (membership) => membership.toJson(),
          idSelector: (membership) => membership.id,
          robleService: robleService,
        );

  Future<LearningSpaceGroupMembership> createMembership(
    LearningSpaceGroupMembership membership, {
    required String accessToken,
  }) {
    return create(membership, accessToken: accessToken);
  }

  Future<LearningSpaceGroupMembership?> getMembershipById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<LearningSpaceGroupMembership>> listMemberships({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<LearningSpaceGroupMembership> updateMembership(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteMembership(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
