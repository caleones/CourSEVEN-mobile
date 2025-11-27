import 'package:flutter/material.dart';

class HeroHeaderCard extends StatelessWidget {
  const HeroHeaderCard({
    super.key,
    this.onBack,
    this.onMenuTap,
    this.subtitle,
    required this.title,
    this.description,
    this.contentBelowDescription,
    this.pillTiles = const [],
    this.contentBelowPills,
    this.firstTileFullWidthIfOdd = true,
    this.pillSpacing = 12,
    this.pillRunSpacing = 12,
    this.containerPadding = const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
    this.borderRadius = 24,
    this.backTooltip = 'Volver',
    this.menuTooltip = 'Opciones',
    this.backIcon = Icons.arrow_back_ios_new_rounded,
    this.menuIcon = Icons.menu_rounded,
    this.backBackground,
    this.menuBackground,
  });

  final VoidCallback? onBack;
  final VoidCallback? onMenuTap;

  final Widget? subtitle;

  final String title;
  final String? description;

  final Widget? contentBelowDescription;

  final List<Widget> pillTiles;

  final Widget? contentBelowPills;

  final bool firstTileFullWidthIfOdd;

  final double pillSpacing;
  final double pillRunSpacing;

  final EdgeInsets containerPadding;
  final double borderRadius;

  final String backTooltip;
  final String menuTooltip;
  final IconData backIcon;
  final IconData menuIcon;
  final Color? backBackground;
  final Color? menuBackground;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasDescription = (description ?? '').trim().isNotEmpty;

    return Container(
      padding: containerPadding,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          
          Row(
            children: [
              if (onBack != null)
                _HeroCircleButton(
                  icon: backIcon,
                  tooltip: backTooltip,
                  onTap: onBack!,
                  background: backBackground ??
                      colorScheme.primary.withValues(alpha: 0.08),
                ),
              if (onBack != null) const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (subtitle != null) ...[
                      subtitle!,
                      const SizedBox(height: 4),
                    ],
                    Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),

              if (onMenuTap != null) const SizedBox(width: 12),
              if (onMenuTap != null)
                _HeroCircleButton(
                  icon: menuIcon,
                  tooltip: menuTooltip,
                  onTap: onMenuTap!,
                  background: menuBackground ??
                      colorScheme.primary.withValues(alpha: 0.08),
                ),
            ],
          ),

          if (hasDescription) ...[
            const SizedBox(height: 12),
            Text(
              description!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
          ],

          if (contentBelowDescription != null) ...[
            const SizedBox(height: 16),
            contentBelowDescription!,
          ],

          if (pillTiles.isNotEmpty) ...[
            const SizedBox(height: 18),
            TwoColumnPillGrid(
              tiles: pillTiles,
              spacing: pillSpacing,
              runSpacing: pillRunSpacing,
              firstTileFullWidthIfOdd: firstTileFullWidthIfOdd,
            ),
          ],

          if (contentBelowPills != null) ...[
            const SizedBox(height: 16),
            contentBelowPills!,
          ],
        ],
      ),
    );
  }
}

class _HeroCircleButton extends StatelessWidget {
  const _HeroCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.background,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      shape: const CircleBorder(),
      child: IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        onPressed: onTap,
      ),
    );
  }
}

class TwoColumnPillGrid extends StatelessWidget {
  const TwoColumnPillGrid({
    super.key,
    required this.tiles,
    this.spacing = 12,
    this.runSpacing = 12,
    this.firstTileFullWidthIfOdd = true,
  });

  final List<Widget> tiles;
  final double spacing;
  final double runSpacing;
  final bool firstTileFullWidthIfOdd;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final maxW = c.maxWidth;
        final tileW = (maxW - spacing) / 2;

        final isOdd = tiles.length.isOdd;
        final useFullFirst = isOdd && firstTileFullWidthIfOdd;

        final children = <Widget>[];

        if (useFullFirst) {
          children.add(SizedBox(width: maxW, child: tiles.first));
          for (final t in tiles.skip(1)) {
            children.add(SizedBox(width: tileW, child: t));
          }
        } else {
          for (final t in tiles) {
            children.add(SizedBox(width: tileW, child: t));
          }
        }

        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: children,
        );
      },
    );
  }
}
