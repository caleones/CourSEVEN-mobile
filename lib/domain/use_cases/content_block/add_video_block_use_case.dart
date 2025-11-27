import '../../models/content_block.dart';
import '../../repositories/content_block_repository.dart';

class AddVideoBlockUseCase {
  final ContentBlockRepository repository;
  final Future<String> Function() getAccessToken;

  AddVideoBlockUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<ContentBlock> execute({
    required String ownerType,
    required String ownerId,
    required String youtubeId,
    required String youtubeUrl,
    int? position,
  }) async {
    final token = await getAccessToken();
    final block = ContentBlock(
      id: '',
      ownerType: ownerType,
      ownerId: ownerId,
      type: 'video',
      position: position ?? 0,
      data: {'youtube_id': youtubeId, 'youtube_url': youtubeUrl},
      createdAt: DateTime.now(),
      isActive: true,
    );
    return repository.createBlock(block, accessToken: token);
  }
}
