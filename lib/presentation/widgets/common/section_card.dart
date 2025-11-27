import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int? count;
  final String countSuffix;
  final Widget child;
  final IconData? leadingIcon;
  final Widget? trailing;
  final bool outlined;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.count,
    this.countSuffix = 'en total',
    this.leadingIcon,
    this.trailing,
    this.outlined = true,
    this.padding = const EdgeInsets.fromLTRB(18, 18, 18, 14),
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onSurface = scheme.onSurface;

    return Container(
      width: double.infinity,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.goldAccent.withValues(
            alpha: outlined ? 0.5 : 0.15,
          ),
          width: outlined ? 1.2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (leadingIcon != null) ...[
                Icon(leadingIcon, size: 20, color: AppTheme.goldAccent),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: onSurface,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
              if (count != null) ...[
                const SizedBox(width: 8),
                _CountBadge(count: count!, suffix: countSuffix),
              ],
            ],
          ),

          if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: onSurface.withValues(alpha: 0.7),
                    height: 1.3,
                  ),
            ),
          ],

          const SizedBox(height: 14),

          child,
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  final String suffix;

  const _CountBadge({required this.count, required this.suffix});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.goldAccent,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Text(
        '$count $suffix',
        style: const TextStyle(
          color: AppTheme.premiumBlack,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
