import '../../core/services/roble_service.dart';
import '../models/content_block.dart';
import 'roble_crud_repository.dart';

class ContentBlockRepository extends RobleCrudRepository<ContentBlock> {
  ContentBlockRepository({
    RobleService? robleService,
  }) : super(
          tableName: 'content_blocks',
          fromJson: ContentBlock.fromJson,
          toJson: (block) => block.toJson(),
          idSelector: (block) => block.id,
          robleService: robleService,
        );

  Future<ContentBlock> createBlock(
    ContentBlock block, {
    required String accessToken,
  }) {
    return create(block, accessToken: accessToken);
  }

  Future<ContentBlock?> getBlockById(
    String id, {
    required String accessToken,
  }) {
    return getById(id, accessToken: accessToken);
  }

  Future<List<ContentBlock>> listBlocks({
    required String accessToken,
    Map<String, String>? filters,
  }) {
    return list(accessToken: accessToken, filters: filters);
  }

  Future<ContentBlock> updateBlock(
    String id,
    Map<String, dynamic> updates, {
    required String accessToken,
  }) {
    return update(id, updates, accessToken: accessToken);
  }

  Future<bool> deleteBlock(
    String id, {
    required String accessToken,
  }) {
    return delete(id, accessToken: accessToken);
  }
}
