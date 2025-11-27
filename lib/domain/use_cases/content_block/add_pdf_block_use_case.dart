import '../../models/content_block.dart';
import '../../repositories/content_block_repository.dart';

class AddPdfBlockUseCase {
  final ContentBlockRepository repository;
  final Future<String> Function() getAccessToken;

  AddPdfBlockUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<ContentBlock> execute({
    required String ownerType,
    required String ownerId,
    required String url,
    required String fileName,
    int? position,
  }) async {
    final token = await getAccessToken();
    final block = ContentBlock(
      id: '',
      ownerType: ownerType,
      ownerId: ownerId,
      type: 'pdf',
      position: position ?? 0,
      data: {'url': url, 'file_name': fileName},
      createdAt: DateTime.now(),
      isActive: true,
    );
    return repository.createBlock(block, accessToken: token);
  }
}
