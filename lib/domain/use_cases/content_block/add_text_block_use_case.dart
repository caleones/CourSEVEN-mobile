import '../../models/content_block.dart';
import '../../repositories/content_block_repository.dart';

class AddTextBlockUseCase {
  final ContentBlockRepository repository;
  final Future<String> Function() getAccessToken;

  AddTextBlockUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<ContentBlock> execute({
    required String ownerType,
    required String ownerId,
    String content = '',
    int? position,
  }) async {
    final token = await getAccessToken();
    final existing = await repository.listBlocks(
      accessToken: token,
      filters: {
        'owner_type': ownerType,
        'owner_id': ownerId,
      },
    );
    final highestPosition = existing.fold<int>(0, (max, block) {
      return block.position > max ? block.position : max;
    });
    final resolvedPosition = position ?? (highestPosition + 1);
    final block = ContentBlock(
      id: '',
      ownerType: ownerType,
      ownerId: ownerId,
      type: 'text',
      position: resolvedPosition,
      data: _defaultMarkdownData(content),
      createdAt: DateTime.now(),
      isActive: true,
    );
    return repository.createBlock(block, accessToken: token);
  }
}

Map<String, dynamic> _defaultMarkdownData(String content) {
  return {'markdown': content};
}
