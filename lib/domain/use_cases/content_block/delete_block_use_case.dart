import '../../repositories/content_block_repository.dart';

class DeleteBlockUseCase {
  final ContentBlockRepository repository;
  final Future<String> Function() getAccessToken;

  DeleteBlockUseCase({
    required this.repository,
    required this.getAccessToken,
  });

  Future<bool> execute(String blockId) async {
    final token = await getAccessToken();
    return repository.deleteBlock(blockId, accessToken: token);
  }
}
