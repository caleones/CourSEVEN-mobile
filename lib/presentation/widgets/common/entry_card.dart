import 'package:flutter/material.dart';
import 'content_badges.dart';
import '../../widgets/common/reorder_widgets.dart';

class EntryCard extends StatelessWidget {
  final int position;
  final String title;
  final String? subtitle;

  final Widget? dragHandle;
  final Widget? trailing;

  final bool compactTrailing;

  final double trailingMaxWidth;

  final List<Widget>? chips;

  final bool selectable;
  final bool selected;
  final bool showShadow;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const EntryCard({
    super.key,
    required this.position,
    required this.title,
    this.subtitle,
    this.dragHandle,
    this.trailing,
    this.chips,
    this.selectable = false,
    this.selected = false,
    this.showShadow = false,
    this.onTap,
    this.onLongPress,
    this.compactTrailing = true,
    this.trailingMaxWidth = 80,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final radius = BorderRadius.circular(20);

    final baseBg = scheme.surfaceContainerHighest.withValues(alpha: 0.28);

    final bgColor = selectable && selected
        ? scheme.primary.withValues(alpha: 0.08)
        : baseBg;

    final borderColor =
        selected ? scheme.primary : scheme.primary.withValues(alpha: 0.10);

    final effectiveTrailing = trailing == null
        ? null
        : (compactTrailing
            ? ConstrainedBox(
                constraints: BoxConstraints(maxWidth: trailingMaxWidth),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topRight,
                  child: trailing!,
                ),
              )
            : trailing);

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: radius,
        border: Border.all(color: borderColor, width: selected ? 2 : 1),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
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
              if (selectable) ...[
                SelectionIndicator(visible: selected),
                const SizedBox(width: 12),
              ],
              PositionBadge(position: position),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(
                              color: scheme.onSurface.withValues(alpha: 0.65),
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              if (effectiveTrailing != null) ...[
                const SizedBox(width: 8),
                effectiveTrailing,
              ],
            ],
          ),
          if (chips != null && chips!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: chips!,
            ),
          ],
        ],
      ),
    );

    if (onTap == null && onLongPress == null) return card;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        onLongPress: onLongPress,
        child: card,
      ),
    );
  }
}
