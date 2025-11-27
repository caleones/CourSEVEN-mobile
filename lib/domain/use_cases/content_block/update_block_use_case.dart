import '../../models/content_block.dart';
import '../../repositories/content_block_repository.dart';

class UpdateBlockUseCase {
  final ContentBlockRepository repository;
  final Future<String> Function() getAccessToken;

  UpdateBlockUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<ContentBlock> execute({
    required String blockId,
    Map<String, dynamic>? data,
    int? position,
    bool? isActive,
  }) async {
    final token = await getAccessToken();
    final updates = <String, dynamic>{};
    if (data != null) updates['data'] = data;
    if (position != null) updates['position'] = position;
    if (isActive != null) updates['is_active'] = isActive;
    if (updates.isEmpty) {
      throw Exception('No hay cambios para aplicar');
    }
    return repository.updateBlock(blockId, updates, accessToken: token);
  }
}
