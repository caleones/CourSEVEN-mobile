import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/learning_space_group.dart';
import '../../../domain/use_cases/learning_space_group/create_group_use_case.dart';
import '../../../domain/use_cases/learning_space_group/list_groups_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

final createGroupUseCaseProvider = Provider<CreateGroupUseCase>((ref) {
  return CreateGroupUseCase(
    repository: ref.watch(learningSpaceGroupRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final listGroupsUseCaseProvider = Provider<ListGroupsUseCase>((ref) {
  return ListGroupsUseCase(
    repository: ref.watch(learningSpaceGroupRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final groupsProvider = FutureProvider.autoDispose
    .family<List<LearningSpaceGroup>, String>((ref, learningSpaceId) async {
  final useCase = ref.watch(listGroupsUseCaseProvider);
  return await useCase.execute(learningSpaceId: learningSpaceId);
});
