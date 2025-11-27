import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/content_block.dart';
import '../../theme/app_theme.dart';
import 'content_block_markdown_editor.dart';
import 'content_block_markdown_renderer.dart';

class ContentBlockTile extends StatelessWidget {
  final ContentBlock block;
  final int displayPosition;
  final Widget? dragHandle;
  final bool isEditing;
  final String displayText;
  final String draftText;
  final bool hasDraft;
  final VoidCallback? onEdit;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onCancel;
  final ValueChanged<String>? onSave;
  final bool isSaving;
  final String? headerLabel;
  final String? typeLabel;
  final EdgeInsetsGeometry padding;

  const ContentBlockTile({
    super.key,
    required this.block,
    required this.displayPosition,
    this.dragHandle,
    required this.isEditing,
    required this.displayText,
    required this.draftText,
    this.hasDraft = false,
    this.onEdit,
    this.onChanged,
    this.onCancel,
    this.onSave,
    this.isSaving = false,
    this.headerLabel,
    this.typeLabel,
    this.padding = const EdgeInsets.all(18),
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final resolvedHeader =
        headerLabel ?? 'Bloque ${displayPosition.toString().padLeft(2, '0')}';
    final resolvedType = typeLabel ?? _defaultTypeLabel(block.type);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (dragHandle != null) ...[
                dragHandle!,
                const SizedBox(width: 12),
              ],
              ContentBlockPositionBadge(position: displayPosition),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      resolvedHeader,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      resolvedType,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                    ),
                  ],
                ),
              ),
              if (onEdit != null && !isEditing)
                IconButton(
                  tooltip: 'Editar bloque',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_rounded),
                ),
            ],
          ),
          if (hasDraft && !isEditing) ...[
            const SizedBox(height: 8),
            const ContentBlockDraftBadge(),
          ],
          const SizedBox(height: 12),
          if (isEditing)
            ContentBlockMarkdownEditor(
              initialText: draftText,
              onChanged: onChanged ?? (_) {},
              onCancel: onCancel ?? () {},
              onSave: onSave ?? (_) {},
              isSaving: isSaving,
            )
          else
            ContentBlockMarkdownRenderer(
              markdown: hasDraft ? draftText : displayText,
            ),
        ],
      ),
    );
  }

  String _defaultTypeLabel(String type) {
    switch (type) {
      case 'text':
        return 'Contenido en texto';
      case 'pdf':
        return 'Documento PDF';
      case 'video':
        return 'Video embebido';
      default:
        return type.toUpperCase();
    }
  }
}

class ContentBlockDraftBadge extends StatelessWidget {
  const ContentBlockDraftBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.tertiary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.edit_note_rounded, size: 16, color: colorScheme.tertiary),
          const SizedBox(width: 6),
          Text(
            'Borrador sin guardar',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colorScheme.tertiary,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class ContentBlockPositionBadge extends StatelessWidget {
  final int position;

  const ContentBlockPositionBadge({super.key, required this.position});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      height: 44,
      width: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        position.toString().padLeft(2, '0'),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class ContentBlockDragHandle extends StatelessWidget {
  final int index;

  const ContentBlockDragHandle({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ReorderableDragStartListener(
      index: index,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Icon(
          Icons.drag_indicator_rounded,
          color: colorScheme.onSurface.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}

class ContentBlockReorderHint extends StatelessWidget {
  final bool isSaving;
  final String savingLabel;
  final String idleLabel;

  const ContentBlockReorderHint({
    super.key,
    required this.isSaving,
    this.savingLabel = 'Guardando nuevo orden…',
    this.idleLabel = 'Arrastra los bloques para organizar el contenido.',
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: colorScheme.primary.withValues(alpha: 0.08),
      ),
      child: Row(
        children: [
          Icon(
            isSaving ? Icons.hourglass_top_rounded : Icons.swipe_rounded,
            color: colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isSaving ? savingLabel : idleLabel,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class FabActionConfig {
  final String heroTag;
  final String label;
  final IconData icon;
  final Future<void> Function()? onTap;
  final bool enabled;

  const FabActionConfig({
    required this.heroTag,
    required this.label,
    required this.icon,
    required this.onTap,
    this.enabled = true,
  });
}

class ExpandableActionsFab extends StatelessWidget {
  final bool isExpanded;
  final VoidCallback onToggle;
  final String primaryLabel;
  final List<FabActionConfig> actions;
  final String mainHeroTag;

  const ExpandableActionsFab({
    super.key,
    required this.isExpanded,
    required this.onToggle,
    required this.primaryLabel,
    required this.actions,
    this.mainHeroTag = 'content-actions-fab',
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: 16 + bottomInset, right: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final action in actions)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ExpandableFabItem(
                heroTag: action.heroTag,
                label: action.label,
                icon: action.icon,
                visible: isExpanded,
                enabled: action.enabled,
                onPressed: action.onTap,
              ),
            ),
          FloatingActionButton.extended(
            heroTag: mainHeroTag,
            onPressed: onToggle,
            backgroundColor: AppTheme.goldAccent,
            foregroundColor: AppTheme.premiumBlack,
            icon: Icon(
              isExpanded
                  ? Icons.keyboard_arrow_down_rounded
                  : Icons.keyboard_arrow_up_rounded,
            ),
            label: Text(primaryLabel),
          ),
        ],
      ),
    );
  }
}

class _ExpandableFabItem extends StatelessWidget {
  final String heroTag;
  final String label;
  final IconData icon;
  final bool visible;
  final bool enabled;
  final Future<void> Function()? onPressed;

  const _ExpandableFabItem({
    required this.heroTag,
    required this.label,
    required this.icon,
    required this.visible,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible || !enabled,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 200),
          offset: visible ? Offset.zero : const Offset(0, 0.2),
          curve: Curves.easeOutCubic,
          child: FloatingActionButton.extended(
            heroTag: heroTag,
            onPressed: !enabled || onPressed == null
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    onPressed?.call();
                  },
            backgroundColor:
                enabled ? AppTheme.goldAccent : AppTheme.mediumGrey,
            foregroundColor: AppTheme.premiumBlack,
            icon: Icon(icon),
            label: Text(label),
          ),
        ),
      ),
    );
  }
}

