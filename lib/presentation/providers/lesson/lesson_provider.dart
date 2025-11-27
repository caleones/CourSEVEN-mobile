import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/lesson.dart';
import '../../../domain/use_cases/lesson/create_lesson_use_case.dart';
import '../../../domain/use_cases/lesson/delete_lesson_use_case.dart';
import '../../../domain/use_cases/lesson/list_lessons_use_case.dart';
import '../../../domain/use_cases/lesson/update_lesson_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

final createLessonUseCaseProvider = Provider<CreateLessonUseCase>((ref) {
  return CreateLessonUseCase(
    repository: ref.watch(lessonRepositoryProvider),
    taskRepository: ref.watch(taskRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final listLessonsUseCaseProvider = Provider<ListLessonsUseCase>((ref) {
  return ListLessonsUseCase(
    repository: ref.watch(lessonRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateLessonUseCaseProvider = Provider<UpdateLessonUseCase>((ref) {
  return UpdateLessonUseCase(
    repository: ref.watch(lessonRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final deleteLessonUseCaseProvider = Provider<DeleteLessonUseCase>((ref) {
  return DeleteLessonUseCase(
    repository: ref.watch(lessonRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final lessonsProvider = FutureProvider.autoDispose
    .family<List<Lesson>, String>((ref, learningSpaceId) async {
  final useCase = ref.watch(listLessonsUseCaseProvider);
  return await useCase.execute(learningSpaceId);
});
