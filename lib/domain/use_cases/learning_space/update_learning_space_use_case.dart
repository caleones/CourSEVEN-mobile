import '../../models/learning_space.dart';
import '../../repositories/learning_space_repository.dart';

class UpdateLearningSpaceUseCase {
  final LearningSpaceRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateLearningSpaceUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<LearningSpace> execute({
    required String learningSpaceId,
    String? name,
    String? description,
    double? weight,
    bool? isActive,
    String? weightingMode,
  }) async {
    final updates = <String, dynamic>{};

    if (name != null) {
      final trimmed = name.trim();
      if (trimmed.isEmpty) {
        throw ArgumentError('El nombre no puede estar vacío');
      }
      updates['name'] = trimmed;
    }

    if (description != null) {
      updates['description'] = description.trim();
    }

    if (weight != null) {
      if (weight < 0 || weight > 100) {
        throw ArgumentError('La ponderación debe estar entre 0 y 100');
      }
      updates['weight'] = weight;
    }

    if (isActive != null) {
      updates['is_active'] = isActive;
    }

    if (weightingMode != null) {
      final normalized = weightingMode.trim().toLowerCase();
      if (normalized.isEmpty ||
          (normalized != 'auto' && normalized != 'manual')) {
        throw ArgumentError('Modo de ponderación inválido');
      }
      updates['weighting_mode'] = normalized;
    }

    if (updates.isEmpty) {
      throw ArgumentError('No hay cambios para guardar');
    }

    final token = await getAccessToken();
    return repository.updateLearningSpace(
      learningSpaceId,
      updates,
      accessToken: token,
    );
  }
}
