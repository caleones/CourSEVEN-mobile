import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/use_cases/task_student_grade/calculate_final_grade_use_case.dart';
import '../../../domain/use_cases/task_student_grade/get_student_grades_overview_use_case.dart';
import '../../../domain/use_cases/task_student_grade/has_student_grades_use_case.dart';
import '../../../domain/use_cases/task_student_grade/store_student_grade_use_case.dart';
import '../../../domain/use_cases/task_student_grade/get_teacher_grades_overview_use_case.dart';
import '../../../domain/use_cases/task_student_grade/sync_student_grade_use_case.dart';
import '../task_peer_review/task_peer_review_provider.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

final calculateFinalGradeUseCaseProvider =
    Provider<CalculateFinalGradeUseCase>((ref) {
  return CalculateFinalGradeUseCase(
    taskRepository: ref.watch(taskRepositoryProvider),
    submissionRepository: ref.watch(taskSubmissionRepositoryProvider),
    calculatePeerScore: ref.watch(calculatePeerScoreUseCaseProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final storeStudentGradeUseCaseProvider =
    Provider<StoreStudentGradeUseCase>((ref) {
  return StoreStudentGradeUseCase(
    repository: ref.watch(taskStudentGradeRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final syncStudentGradeUseCaseProvider =
    Provider<SyncStudentGradeUseCase>((ref) {
  return SyncStudentGradeUseCase(
    calculateFinalGrade: ref.watch(calculateFinalGradeUseCaseProvider),
    storeStudentGrade: ref.watch(storeStudentGradeUseCaseProvider),
  );
});

final hasStudentGradesUseCaseProvider =
    Provider<HasStudentGradesUseCase>((ref) {
  return HasStudentGradesUseCase(
    repository: ref.watch(taskStudentGradeRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken();
    },
  );
});

final getStudentGradesOverviewUseCaseProvider =
    Provider<GetStudentGradesOverviewUseCase>((ref) {
  return GetStudentGradesOverviewUseCase(
    gradeRepository: ref.watch(taskStudentGradeRepositoryProvider),
    taskRepository: ref.watch(taskRepositoryProvider),
    learningSpaceRepository: ref.watch(learningSpaceRepositoryProvider),
    courseRepository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final getTeacherGradesOverviewUseCaseProvider =
    Provider<GetTeacherGradesOverviewUseCase>((ref) {
  return GetTeacherGradesOverviewUseCase(
    gradeRepository: ref.watch(taskStudentGradeRepositoryProvider),
    taskRepository: ref.watch(taskRepositoryProvider),
    learningSpaceRepository: ref.watch(learningSpaceRepositoryProvider),
    courseRepository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ?? '';
    },
  );
});


final teacherHasGradesProvider = FutureProvider.autoDispose<bool>((ref) async {
  final authState = ref.watch(authNotifierProvider);
  final teacherId = authState.user?.id;
  if (teacherId == null || teacherId.isEmpty) {
    return false;
  }
  final useCase = ref.watch(getTeacherGradesOverviewUseCaseProvider);
  try {
    final overview = await useCase.execute(teacherId: teacherId);
    return overview.hasGrades;
  } catch (_) {
    return false;
  }
});

final studentHasGradesProvider = FutureProvider.autoDispose<bool>((ref) async {
  final authState = ref.watch(authNotifierProvider);
  final studentId = authState.user?.id;
  if (studentId == null || studentId.isEmpty) {
    return false;
  }
  final useCase = ref.watch(hasStudentGradesUseCaseProvider);
  return useCase.execute(studentId: studentId);
});
