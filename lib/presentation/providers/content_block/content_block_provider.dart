import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../../../domain/models/content_block.dart';
import '../../../domain/use_cases/content_block/add_pdf_block_use_case.dart';
import '../../../domain/use_cases/content_block/add_text_block_use_case.dart';
import '../../../domain/use_cases/content_block/add_video_block_use_case.dart';
import '../../../domain/use_cases/content_block/delete_block_use_case.dart';
import '../../../domain/use_cases/content_block/list_content_blocks_use_case.dart';
import '../../../domain/use_cases/content_block/update_block_use_case.dart';
import '../../../domain/use_cases/content_block/reorder_content_blocks_use_case.dart';
import '../auth/auth_provider.dart';
import '../common/repository_providers.dart';

final addTextBlockUseCaseProvider = Provider<AddTextBlockUseCase>((ref) {
  return AddTextBlockUseCase(
    repository: ref.watch(contentBlockRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final addPdfBlockUseCaseProvider = Provider<AddPdfBlockUseCase>((ref) {
  return AddPdfBlockUseCase(
    repository: ref.watch(contentBlockRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final addVideoBlockUseCaseProvider = Provider<AddVideoBlockUseCase>((ref) {
  return AddVideoBlockUseCase(
    repository: ref.watch(contentBlockRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final updateBlockUseCaseProvider = Provider<UpdateBlockUseCase>((ref) {
  return UpdateBlockUseCase(
    repository: ref.watch(contentBlockRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final deleteBlockUseCaseProvider = Provider<DeleteBlockUseCase>((ref) {
  return DeleteBlockUseCase(
    repository: ref.watch(contentBlockRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final listContentBlocksUseCaseProvider =
    Provider<ListContentBlocksUseCase>((ref) {
  return ListContentBlocksUseCase(
    repository: ref.watch(contentBlockRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final reorderContentBlocksUseCaseProvider =
    Provider<ReorderContentBlocksUseCase>((ref) {
  return ReorderContentBlocksUseCase(
    repository: ref.watch(contentBlockRepositoryProvider),
    getAccessToken: () async {
      return await ref.read(authNotifierProvider.notifier).getAccessToken() ??
          '';
    },
  );
});

final contentBlocksByOwnerProvider = FutureProvider.autoDispose
    .family<List<ContentBlock>, ContentBlockOwnerArgs>((ref, args) async {
  final useCase = ref.watch(listContentBlocksUseCaseProvider);
  return useCase.execute(
    ownerType: args.ownerType,
    ownerId: args.ownerId,
  );
});

@immutable
class ContentBlockOwnerArgs {
  final String ownerType;
  final String ownerId;

  const ContentBlockOwnerArgs({required this.ownerType, required this.ownerId});

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ContentBlockOwnerArgs &&
        other.ownerType == ownerType &&
        other.ownerId == ownerId;
  }

  @override
  int get hashCode => Object.hash(ownerType, ownerId);
}
