import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/learning_space.dart';
import '../../../domain/repositories/learning_space_repository.dart';
import '../../../domain/use_cases/learning_space/auto_recalculate_learning_space_weights_use_case.dart';
import '../../../domain/use_cases/learning_space/create_learning_space_use_case.dart';
import '../../../domain/use_cases/learning_space/delete_learning_space_use_case.dart';
import '../../../domain/use_cases/learning_space/list_learning_spaces_use_case.dart';
import '../../../domain/use_cases/learning_space/update_learning_space_weight_use_case.dart';
import '../../../domain/use_cases/learning_space/reorder_learning_space_content_use_case.dart';
import '../../../domain/use_cases/learning_space/reorder_learning_spaces_use_case.dart';
import '../../../domain/use_cases/learning_space/update_learning_space_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

class LearningSpacesState {
  final List<LearningSpace> spaces;
  final bool isLoading;
  final String? error;

  const LearningSpacesState({
    this.spaces = const [],
    this.isLoading = false,
    this.error,
  });

  LearningSpacesState copyWith({
    List<LearningSpace>? spaces,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return LearningSpacesState(
      spaces: spaces ?? this.spaces,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class LearningSpaceNotifier extends StateNotifier<LearningSpacesState> {
  final LearningSpaceRepository _repository;
  final Ref _ref;

  LearningSpaceNotifier(this._repository, this._ref)
      : super(const LearningSpacesState());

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

  Future<void> loadSpaces(String courseId) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final token = await _ensureAccessToken();
      if (token == null) {
        state = state.copyWith(
          isLoading: false,
          error: 'No pudimos validar tu sesión. Inicia sesión nuevamente.',
        );
        await _ref.read(authNotifierProvider.notifier).logout();
        return;
      }

      final spaces = await _repository.listLearningSpaces(
        accessToken: token,
        filters: {'course_id': courseId},
      );

      state = state.copyWith(spaces: spaces, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error cargando espacios: $e',
      );
    }
  }
}

final learningSpaceNotifierProvider = StateNotifierProvider.autoDispose<
    LearningSpaceNotifier, LearningSpacesState>((ref) {
  final repository = ref.watch(learningSpaceRepositoryProvider);
  return LearningSpaceNotifier(repository, ref);
});

final createLearningSpaceUseCaseProvider =
    Provider<CreateLearningSpaceUseCase>((ref) {
  return CreateLearningSpaceUseCase(
    repository: ref.watch(learningSpaceRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final autoRecalculateLearningSpaceWeightsUseCaseProvider =
    Provider<AutoRecalculateLearningSpaceWeightsUseCase>((ref) {
  return AutoRecalculateLearningSpaceWeightsUseCase(
    repository: ref.watch(learningSpaceRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final listLearningSpacesUseCaseProvider =
    Provider<ListLearningSpacesUseCase>((ref) {
  return ListLearningSpacesUseCase(
    repository: ref.watch(learningSpaceRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateLearningSpaceWeightUseCaseProvider =
    Provider<UpdateLearningSpaceWeightUseCase>((ref) {
  return UpdateLearningSpaceWeightUseCase(
    repository: ref.watch(learningSpaceRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final reorderLearningSpacesUseCaseProvider =
    Provider<ReorderLearningSpacesUseCase>((ref) {
  return ReorderLearningSpacesUseCase(
    repository: ref.watch(learningSpaceRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final reorderLearningSpaceContentUseCaseProvider =
    Provider<ReorderLearningSpaceContentUseCase>((ref) {
  return ReorderLearningSpaceContentUseCase(
    lessonRepository: ref.watch(lessonRepositoryProvider),
    taskRepository: ref.watch(taskRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateLearningSpaceUseCaseProvider =
    Provider<UpdateLearningSpaceUseCase>((ref) {
  return UpdateLearningSpaceUseCase(
    repository: ref.watch(learningSpaceRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final deleteLearningSpaceUseCaseProvider =
    Provider<DeleteLearningSpaceUseCase>((ref) {
  return DeleteLearningSpaceUseCase(
    repository: ref.watch(learningSpaceRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final learningSpacesByCourseProvider = FutureProvider.autoDispose
    .family<List<LearningSpace>, String>((ref, courseId) async {
  if (courseId.isEmpty) return const [];
  final useCase = ref.watch(listLearningSpacesUseCaseProvider);
  return await useCase.execute(courseId);
});
