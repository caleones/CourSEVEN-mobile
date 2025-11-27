import 'package:flutter/material.dart';

import '../../../domain/models/content_block.dart';
import '../../theme/app_theme.dart';
import 'content_block_markdown_renderer.dart';
import 'content_block_utils.dart';

enum ContentRenderingMode { block, continuous }

class ContentBlockContinuousList extends StatelessWidget {
  final List<ContentBlock> blocks;
  final double spacing;
  final bool showPositionBadge;
  final bool showTypeChip;

  const ContentBlockContinuousList({
    super.key,
    required this.blocks,
    this.spacing = 28,
    this.showPositionBadge = false,
    this.showTypeChip = false,
  });

  @override
  Widget build(BuildContext context) {
    if (blocks.isEmpty) {
      return const SizedBox.shrink();
    }
    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      children.add(
        _ContinuousBlockItem(
          block: blocks[i],
          position: i + 1,
          showPositionBadge: showPositionBadge,
          showTypeChip: showTypeChip,
        ),
      );
      if (i < blocks.length - 1) {
        children.add(SizedBox(height: spacing));
      }
    }
    return Column(children: children);
  }
}

class _ContinuousBlockItem extends StatelessWidget {
  final ContentBlock block;
  final int position;
  final bool showPositionBadge;
  final bool showTypeChip;

  const _ContinuousBlockItem({
    required this.block,
    required this.position,
    required this.showPositionBadge,
    required this.showTypeChip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final metadata = <Widget>[];
    if (showPositionBadge) {
      metadata.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colorScheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            'Bloque ${position.toString().padLeft(2, '0')}',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: colorScheme.primary,
            ),
          ),
        ),
      );
    }

    if (showTypeChip) {
      metadata.add(
        Container(
          margin: const EdgeInsets.only(left: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.premiumBlack.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            _blockTypeLabel(block.type),
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppTheme.premiumBlack,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final metadataRow = metadata.isEmpty
        ? null
        : Row(
            children: metadata,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (metadataRow != null) metadataRow,
        if (metadataRow != null) const SizedBox(height: 10),
        ContentBlockMarkdownRenderer(
          markdown: readBlockMarkdown(block),
          placeholder: 'No hay contenido en este bloque.',
        ),
      ],
    );
  }

  String _blockTypeLabel(String type) {
    switch (type) {
      case 'text':
        return 'Texto';
      case 'pdf':
        return 'PDF';
      case 'video':
        return 'Video';
      default:
        return type.toUpperCase();
    }
  }
}


class ContentBlockContinuousCard extends StatelessWidget {
  final List<ContentBlock> blocks;
  final EdgeInsetsGeometry padding;
  final bool showPositionBadge;
  final bool showTypeChip;

  const ContentBlockContinuousCard({
    super.key,
    required this.blocks,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 24),
    this.showPositionBadge = false,
    this.showTypeChip = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ContentBlockContinuousList(
        blocks: blocks,
        showPositionBadge: showPositionBadge,
        showTypeChip: showTypeChip,
      ),
    );
  }
}
