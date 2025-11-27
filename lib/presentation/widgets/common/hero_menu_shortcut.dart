import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class HeroMenuShortcut extends StatelessWidget {
  final bool visible;
  final VoidCallback onTap;
  final IconData icon;

  final Color? backgroundColor;
  final Color? iconColor;
  final double elevation;
  final double size;
  final EdgeInsets margin;

  const HeroMenuShortcut({
    super.key,
    required this.visible,
    required this.onTap,
    this.icon = Icons.menu_rounded,
    this.backgroundColor,
    this.iconColor,
    this.elevation = 8,
    this.size = 48,
    this.margin = const EdgeInsets.only(top: 12, right: 20),
  });

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    final bg = backgroundColor ?? AppTheme.goldAccent;
    final fg = iconColor ?? AppTheme.premiumBlack;

    return Positioned(
      top: topPadding + margin.top,
      right: margin.right,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 220),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            scale: visible ? 1 : 0.85,
            child: Material(
              elevation: elevation,
              color: bg,
              shape: const CircleBorder(),
              shadowColor: Colors.black.withValues(alpha: 0.35),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Icon(icon, color: fg, size: 26),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
