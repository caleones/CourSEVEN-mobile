import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/use_cases/task_peer_review/create_task_peer_review_use_case.dart';
import '../../../domain/use_cases/task_peer_review/update_task_peer_review_use_case.dart';
import '../../../domain/use_cases/task_peer_review/list_peer_reviews_for_submission_use_case.dart';
import '../../../domain/use_cases/task_peer_review/calculate_peer_score_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

final createTaskPeerReviewUseCaseProvider =
    Provider<CreateTaskPeerReviewUseCase>((ref) {
  return CreateTaskPeerReviewUseCase(
    repository: ref.watch(taskPeerReviewRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateTaskPeerReviewUseCaseProvider =
    Provider<UpdateTaskPeerReviewUseCase>((ref) {
  return UpdateTaskPeerReviewUseCase(
    repository: ref.watch(taskPeerReviewRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final listPeerReviewsForSubmissionUseCaseProvider =
    Provider<ListPeerReviewsForSubmissionUseCase>((ref) {
  return ListPeerReviewsForSubmissionUseCase(
    repository: ref.watch(taskPeerReviewRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final calculatePeerScoreUseCaseProvider =
    Provider<CalculatePeerScoreUseCase>((ref) {
  return CalculatePeerScoreUseCase(
    repository: ref.watch(taskPeerReviewRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});
