import '../../models/content_block.dart';
import '../../repositories/content_block_repository.dart';

class ReorderContentBlocksUseCase {
  final ContentBlockRepository repository;
  final Future<String> Function() getAccessToken;

  ReorderContentBlocksUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<ContentBlock>> execute({
    required List<String> orderedBlockIds,
  }) async {
    final token = await getAccessToken();
    final updated = <ContentBlock>[];
    for (var i = 0; i < orderedBlockIds.length; i++) {
      final id = orderedBlockIds[i];
      final position = i + 1;
      final block = await repository.updateBlock(
        id,
        {'position': position},
        accessToken: token,
      );
      updated.add(block);
    }
    updated.sort((a, b) => a.position.compareTo(b.position));
    return updated;
  }
}
