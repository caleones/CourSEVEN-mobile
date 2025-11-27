import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/enrollment.dart';
import '../../../domain/models/course.dart';
import '../../../domain/models/user.dart';
import '../../../domain/repositories/enrollment_repository.dart';
import '../../../domain/repositories/course_repository.dart';
import '../../../domain/repositories/user_repository.dart';
import '../../../domain/use_cases/enrollment/enroll_to_course_use_case.dart';
import '../../../domain/use_cases/enrollment/get_my_enrollments_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

class EnrollmentsState {
  final List<Enrollment> enrollments;
  final Map<String, Course> coursesCache;
  final Map<String, User> usersCache;
  final bool isLoading;
  final String? error;

  const EnrollmentsState({
    this.enrollments = const [],
    this.coursesCache = const {},
    this.usersCache = const {},
    this.isLoading = false,
    this.error,
  });

  EnrollmentsState copyWith({
    List<Enrollment>? enrollments,
    Map<String, Course>? coursesCache,
    Map<String, User>? usersCache,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return EnrollmentsState(
      enrollments: enrollments ?? this.enrollments,
      coursesCache: coursesCache ?? this.coursesCache,
      usersCache: usersCache ?? this.usersCache,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class EnrollmentNotifier extends StateNotifier<EnrollmentsState> {
  final EnrollmentRepository _enrollmentRepo;
  final CourseRepository _courseRepo;
  final UserRepository _userRepo;
  final Ref _ref;

  EnrollmentNotifier(
    this._enrollmentRepo,
    this._courseRepo,
    this._userRepo,
    this._ref,
  ) : super(const EnrollmentsState());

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

  Future<void> loadMyEnrollments(String userId) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await _withTokenRetry((token) async {
        final enrollments = await _enrollmentRepo.getEnrollmentsByStudent(
          userId,
          accessToken: token,
        );

        final coursesCache = Map<String, Course>.from(state.coursesCache);
        final usersCache = Map<String, User>.from(state.usersCache);

        for (final enrollment in enrollments) {
          if (!coursesCache.containsKey(enrollment.courseId)) {
            final course = await _courseRepo.getCourseById(
              enrollment.courseId,
              accessToken: token,
            );
            if (course != null) coursesCache[enrollment.courseId] = course;
          }

          final course = coursesCache[enrollment.courseId];
          if (course != null && !usersCache.containsKey(course.teacherId)) {
            final user = await _userRepo.getUserById(
              course.teacherId,
              accessToken: token,
            );
            if (user != null) usersCache[course.teacherId] = user;
          }
        }

        state = state.copyWith(
          enrollments: enrollments,
          coursesCache: coursesCache,
          usersCache: usersCache,
          isLoading: false,
        );
      });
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
            'No pudimos actualizar tus cursos inscritos. Intenta nuevamente.',
      );
    }
  }

  Future<int> getEnrollmentCount(String courseId) async {
    try {
      final token = await _ensureAccessToken();
      if (token == null) return 0;

      return await _enrollmentRepo.getEnrollmentCountByCourse(
        courseId,
        accessToken: token,
      );
    } catch (e) {
      return 0;
    }
  }

  Course? getCourse(String courseId) {
    return state.coursesCache[courseId];
  }

  User? getUser(String userId) {
    return state.usersCache[userId];
  }
}

class _SessionExpiredException implements Exception {
  const _SessionExpiredException();
}

extension on EnrollmentNotifier {
  bool _isUnauthorizedError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('401') || message.contains('unauthorized');
  }

  Future<T> _withTokenRetry<T>(
    Future<T> Function(String token) action,
  ) async {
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

final enrollmentNotifierProvider =
    StateNotifierProvider<EnrollmentNotifier, EnrollmentsState>((ref) {
  final enrollmentRepo = ref.watch(enrollmentRepositoryProvider);
  final courseRepo = ref.watch(courseRepositoryProvider);
  final userRepo = ref.watch(userRepositoryProvider);
  return EnrollmentNotifier(enrollmentRepo, courseRepo, userRepo, ref);
});

final enrollToCourseUseCaseProvider = Provider<EnrollToCourseUseCase>((ref) {
  return EnrollToCourseUseCase(
    enrollmentRepository: ref.watch(enrollmentRepositoryProvider),
    courseRepository: ref.watch(courseRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final getMyEnrollmentsUseCaseProvider =
    Provider<GetMyEnrollmentsUseCase>((ref) {
  return GetMyEnrollmentsUseCase(
    enrollmentRepository: ref.watch(enrollmentRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final myEnrollmentsProvider = Provider<List<Enrollment>>((ref) {
  return ref.watch(enrollmentNotifierProvider).enrollments;
});

final enrollmentLoadingProvider = Provider<bool>((ref) {
  return ref.watch(enrollmentNotifierProvider).isLoading;
});

final enrollmentCountProvider =
    FutureProvider.autoDispose.family<int, String>((ref, courseId) async {
  if (courseId.isEmpty) return 0;
  return await ref
      .read(enrollmentNotifierProvider.notifier)
      .getEnrollmentCount(courseId);
});
