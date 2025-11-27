import '../../models/learning_space_group_membership.dart';
import '../../repositories/learning_space_group_membership_repository.dart';

class ListStudentMembershipsUseCase {
  final LearningSpaceGroupMembershipRepository repository;
  final Future<String> Function() getAccessToken;

  ListStudentMembershipsUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<LearningSpaceGroupMembership>> execute({
    required String studentId,
  }) async {
    final token = await getAccessToken();
    return repository.listMemberships(
      accessToken: token,
      filters: {'student_id': studentId},
    );
  }
}
