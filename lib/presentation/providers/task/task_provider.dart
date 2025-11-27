import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/task.dart';
import '../../../domain/use_cases/task/auto_recalculate_task_weights_use_case.dart';
import '../../../domain/use_cases/task/create_task_use_case.dart';
import '../../../domain/use_cases/task/delete_task_use_case.dart';
import '../../../domain/use_cases/task/list_tasks_use_case.dart';
import '../../../domain/use_cases/task/toggle_task_peer_review_use_case.dart';
import '../../../domain/use_cases/task/update_task_use_case.dart';
import '../../../domain/use_cases/task/update_task_weight_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

final createTaskUseCaseProvider = Provider<CreateTaskUseCase>((ref) {
  return CreateTaskUseCase(
    repository: ref.watch(taskRepositoryProvider),
    lessonRepository: ref.watch(lessonRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final listTasksUseCaseProvider = Provider<ListTasksUseCase>((ref) {
  return ListTasksUseCase(
    repository: ref.watch(taskRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateTaskWeightUseCaseProvider =
    Provider<UpdateTaskWeightUseCase>((ref) {
  return UpdateTaskWeightUseCase(
    repository: ref.watch(taskRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final toggleTaskPeerReviewUseCaseProvider =
    Provider<ToggleTaskPeerReviewUseCase>((ref) {
  return ToggleTaskPeerReviewUseCase(
    repository: ref.watch(taskRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final autoRecalculateTaskWeightsUseCaseProvider =
    Provider<AutoRecalculateTaskWeightsUseCase>((ref) {
  return AutoRecalculateTaskWeightsUseCase(
    repository: ref.watch(taskRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateTaskUseCaseProvider = Provider<UpdateTaskUseCase>((ref) {
  return UpdateTaskUseCase(
    repository: ref.watch(taskRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final deleteTaskUseCaseProvider = Provider<DeleteTaskUseCase>((ref) {
  return DeleteTaskUseCase(
    repository: ref.watch(taskRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final tasksProvider = FutureProvider.autoDispose
    .family<List<Task>, String>((ref, learningSpaceId) async {
  final useCase = ref.watch(listTasksUseCaseProvider);
  return await useCase.execute(learningSpaceId);
});
