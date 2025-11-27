import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/use_cases/task_submission/save_submission_draft_use_case.dart';
import '../../../domain/use_cases/task_submission/submit_task_use_case.dart';
import '../../../domain/use_cases/task_submission/get_submission_for_student_use_case.dart';
import '../../../domain/use_cases/task_submission/get_submission_for_group_use_case.dart';
import '../../../domain/use_cases/task_submission/update_submission_editing_state_use_case.dart';
import '../../../domain/use_cases/task_submission/delete_submission_with_blocks_use_case.dart';
import '../../../domain/use_cases/task_submission/grade_submission_use_case.dart';
import '../../../domain/use_cases/task_submission/get_course_submissions_overview_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

final saveSubmissionDraftUseCaseProvider =
    Provider<SaveSubmissionDraftUseCase>((ref) {
  return SaveSubmissionDraftUseCase(
    repository: ref.watch(taskSubmissionRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final submitTaskUseCaseProvider = Provider<SubmitTaskUseCase>((ref) {
  return SubmitTaskUseCase(
    repository: ref.watch(taskSubmissionRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final getSubmissionForStudentUseCaseProvider =
    Provider<GetSubmissionForStudentUseCase>((ref) {
  return GetSubmissionForStudentUseCase(
    repository: ref.watch(taskSubmissionRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final getSubmissionForGroupUseCaseProvider =
    Provider<GetSubmissionForGroupUseCase>((ref) {
  return GetSubmissionForGroupUseCase(
    repository: ref.watch(taskSubmissionRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateSubmissionEditingStateUseCaseProvider =
    Provider<UpdateSubmissionEditingStateUseCase>((ref) {
  return UpdateSubmissionEditingStateUseCase(
    repository: ref.watch(taskSubmissionRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final deleteSubmissionWithBlocksUseCaseProvider =
    Provider<DeleteSubmissionWithBlocksUseCase>((ref) {
  return DeleteSubmissionWithBlocksUseCase(
    submissionRepository: ref.watch(taskSubmissionRepositoryProvider),
    contentBlockRepository: ref.watch(contentBlockRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final gradeSubmissionUseCaseProvider = Provider<GradeSubmissionUseCase>((ref) {
  return GradeSubmissionUseCase(
    repository: ref.watch(taskSubmissionRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final getCourseSubmissionsOverviewUseCaseProvider =
    Provider<GetCourseSubmissionsOverviewUseCase>((ref) {
  return GetCourseSubmissionsOverviewUseCase(
    taskRepository: ref.watch(taskRepositoryProvider),
    submissionRepository: ref.watch(taskSubmissionRepositoryProvider),
    gradeRepository: ref.watch(taskStudentGradeRepositoryProvider),
    learningSpaceRepository: ref.watch(learningSpaceRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken();
    },
  );
});

final courseSubmissionsOverviewProvider =
    FutureProvider.autoDispose.family<CourseSubmissionsOverview, String>(
  (ref, courseId) async {
    final useCase = ref.watch(getCourseSubmissionsOverviewUseCaseProvider);
    return useCase.execute(courseId: courseId);
  },
);
