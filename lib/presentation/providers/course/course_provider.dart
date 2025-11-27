import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/course.dart';
import '../../../domain/models/course_student.dart';
import '../../../domain/repositories/course_repository.dart';
import '../../../domain/use_cases/course/create_course_use_case.dart';
import '../../../domain/use_cases/course/delete_course_use_case.dart';
import '../../../domain/use_cases/course/get_course_details_use_case.dart';
import '../../../domain/use_cases/course/get_course_students_use_case.dart';
import '../../../domain/use_cases/course/update_course_status_use_case.dart';
import '../../../domain/use_cases/course/update_course_use_case.dart';
import '../../../domain/use_cases/course/update_weighting_mode_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

class CoursesState {
  final List<Course> teacherCourses;
  final bool isLoading;
  final String? error;

  const CoursesState({
    this.teacherCourses = const [],
    this.isLoading = false,
    this.error,
  });

  CoursesState copyWith({
    List<Course>? teacherCourses,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return CoursesState(
      teacherCourses: teacherCourses ?? this.teacherCourses,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class CourseNotifier extends StateNotifier<CoursesState> {
  final CourseRepository _repository;
  final Ref _ref;

  CourseNotifier(this._repository, this._ref) : super(const CoursesState());

  Future<String?> _getAccessToken() async {
    return await _ref.read(authNotifierProvider.notifier).getAccessToken();
  }

  Future<String?> _ensureAccessToken() async {
    var token = await _getAccessToken();
    if (token != null && token.isNotEmpty) {
      return token;
    }

    final rescued = await _ref
        .read(authNotifierProvider.notifier)
        .rescuePersistentSession();
    if (rescued) {
      token = await _getAccessToken();
    }
    return token;
  }

  Future<void> loadTeacherCourses(String teacherId) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final courses = await _withTokenRetry((token) async {
        return _repository.listCourses(
          accessToken: token,
          filters: {'teacher_id': teacherId},
        );
      });

      state = state.copyWith(teacherCourses: courses, isLoading: false);
    } on _SessionExpiredException {
      state = state.copyWith(
        isLoading: false,
        error: 'Tu sesión expiró. Vuelve a iniciar sesión para continuar.',
      );
      await _ref.read(authNotifierProvider.notifier).logout();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error:
            'Estamos teniendo problemas para cargar tus cursos. Intenta nuevamente.',
      );
    }
  }

  Future<Course?> getCourseById(String courseId) async {
    try {
      final token = await _ensureAccessToken();
      if (token == null) return null;

      return await _repository.getCourseById(courseId, accessToken: token);
    } catch (e) {
      state = state.copyWith(error: 'Error obteniendo curso: $e');
      return null;
    }
  }
}

class _SessionExpiredException implements Exception {
  const _SessionExpiredException();
}

extension on CourseNotifier {
  bool _isUnauthorizedError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('401') || message.contains('unauthorized');
  }

  Future<T> _withTokenRetry<T>(Future<T> Function(String token) action) async {
    final initialToken = await _ensureAccessToken();
    if (initialToken == null) {
      throw const _SessionExpiredException();
    }

    try {
      return await action(initialToken);
    } catch (error) {
      if (!_isUnauthorizedError(error)) rethrow;

      final refreshedToken = await _ref
          .read(authNotifierProvider.notifier)
          .getAccessToken(forceValidation: true);

      if (refreshedToken == null || refreshedToken.isEmpty) {
        throw const _SessionExpiredException();
      }

      try {
        return await action(refreshedToken);
      } catch (secondError) {
        if (_isUnauthorizedError(secondError)) {
          throw const _SessionExpiredException();
        }
        rethrow;
      }
    }
  }
}

final courseNotifierProvider =
    StateNotifierProvider<CourseNotifier, CoursesState>((ref) {
  final repository = ref.watch(courseRepositoryProvider);
  return CourseNotifier(repository, ref);
});

final createCourseUseCaseProvider = Provider<CreateCourseUseCase>((ref) {
  return CreateCourseUseCase(
    repository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final getCourseDetailsUseCaseProvider =
    Provider<GetCourseDetailsUseCase>((ref) {
  return GetCourseDetailsUseCase(
    repository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateWeightingModeUseCaseProvider =
    Provider<UpdateWeightingModeUseCase>((ref) {
  return UpdateWeightingModeUseCase(
    repository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateCourseUseCaseProvider = Provider<UpdateCourseUseCase>((ref) {
  return UpdateCourseUseCase(
    repository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateCourseStatusUseCaseProvider =
    Provider<UpdateCourseStatusUseCase>((ref) {
  return UpdateCourseStatusUseCase(
    repository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken();
    },
  );
});

final deleteCourseUseCaseProvider = Provider<DeleteCourseUseCase>((ref) {
  return DeleteCourseUseCase(
    repository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken();
    },
  );
});

final getCourseStudentsUseCaseProvider =
    Provider<GetCourseStudentsUseCase>((ref) {
  return GetCourseStudentsUseCase(
    enrollmentRepository: ref.watch(enrollmentRepositoryProvider),
    userRepository: ref.watch(userRepositoryProvider),
    courseRepository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final teacherCoursesProvider = Provider<List<Course>>((ref) {
  return ref.watch(courseNotifierProvider).teacherCourses;
});

final courseLoadingProvider = Provider<bool>((ref) {
  return ref.watch(courseNotifierProvider).isLoading;
});

final courseDetailsProvider =
    FutureProvider.autoDispose.family<Course?, String>((ref, courseId) async {
  if (courseId.isEmpty) return null;
  final useCase = ref.watch(getCourseDetailsUseCaseProvider);
  return await useCase.execute(courseId);
});

final courseStudentsProvider = FutureProvider.autoDispose
    .family<List<CourseStudent>, String>((ref, courseId) async {
  if (courseId.isEmpty) return [];
  final useCase = ref.watch(getCourseStudentsUseCaseProvider);
  return await useCase.execute(courseId);
});
