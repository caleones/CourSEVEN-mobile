import '../../models/learning_space_group.dart';
import '../../repositories/learning_space_group_repository.dart';

class CreateGroupUseCase {
  final LearningSpaceGroupRepository repository;
  final Future<String> Function() getAccessToken;

  CreateGroupUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<LearningSpaceGroup> execute({
    required String learningSpaceId,
    required String name,
    required String createdBy,
    int? maxMembers,
    String? description,
  }) async {
    final token = await getAccessToken();

    if (name.trim().isEmpty) {
      throw ArgumentError('Group name cannot be empty');
    }

    if (maxMembers != null && maxMembers < 0) {
      throw ArgumentError('Max members cannot be negative');
    }

    final group = LearningSpaceGroup(
      id: '',
      learningSpaceId: learningSpaceId,
      name: name.trim(),
      description: description,
      maxMembers: maxMembers ?? 0,
      createdAt: DateTime.now(),
      createdBy: createdBy,
      isActive: true,
    );

    return repository.createGroup(group, accessToken: token);
  }
}
