import '../../models/content_block.dart';
import '../../repositories/content_block_repository.dart';

class ListContentBlocksUseCase {
  final ContentBlockRepository repository;
  final Future<String> Function() getAccessToken;

  ListContentBlocksUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<List<ContentBlock>> execute({
    required String ownerType,
    required String ownerId,
  }) async {
    final token = await getAccessToken();
    final blocks = await repository.listBlocks(
      accessToken: token,
      filters: {
        'owner_type': ownerType,
        'owner_id': ownerId,
      },
    );
    blocks.sort((a, b) => a.position.compareTo(b.position));
    return blocks;
  }
}
