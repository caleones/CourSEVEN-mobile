import 'package:flutter/material.dart';

class PositionBadge extends StatelessWidget {
  final int position;
  final double size;
  final double radius;

  const PositionBadge({
    super.key,
    required this.position,
    this.size = 44,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Text(
        position.toString().padLeft(2, '0'),
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}

class WeightTag extends StatelessWidget {
  final String? label;
  final IconData icon;
  final Color color;
  final bool showLabel;

  const WeightTag({
    super.key,
    this.label,
    required this.icon,
    required this.color,
    this.showLabel = true,
  });

  factory WeightTag.weight({
    required double weight,
    required Color color,
    IconData icon = Icons.check_circle_rounded,
  }) {
    final normalized = weight.clamp(0, 100);
    final label = normalized.roundToDouble() == normalized
        ? normalized.toStringAsFixed(0)
        : normalized.toStringAsFixed(1);

    return WeightTag(
      label: '$label%',
      icon: icon,
      color: color,
      showLabel: true,
    );
  }

  factory WeightTag.icon({
    required IconData icon,
    required Color color,
  }) {
    return WeightTag(
      label: null,
      icon: icon,
      color: color,
      showLabel: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
        );

    return Container(
      padding: showLabel
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
          : const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
      ),
      child: showLabel
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 6),
                Text(label ?? '', style: textStyle),
              ],
            )
          : Icon(icon, color: color),
    );
  }
}
