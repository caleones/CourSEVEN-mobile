import 'package:flutter/material.dart';

class InfoBanner extends StatelessWidget {
  final IconData icon;
  final Color bgColor;
  final Color fgColor;
  final String text;
  final bool outlined;
  final Color? outlineColor;

  const InfoBanner({
    super.key,
    required this.icon,
    required this.bgColor,
    required this.fgColor,
    required this.text,
    this.outlined = false,
    this.outlineColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: outlined && outlineColor != null
            ? Border.all(color: outlineColor!)
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fgColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.85),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
