import 'package:flutter/material.dart';

class ReorderDragHandle extends StatelessWidget {
  final int index;

  const ReorderDragHandle({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ReorderableDragStartListener(
      index: index,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.drag_indicator_rounded,
            size: 18, color: scheme.onSurface.withValues(alpha: 0.7)),
      ),
    );
  }
}

class ReorderHintBanner extends StatelessWidget {
  final bool isSaving;

  const ReorderHintBanner({super.key, required this.isSaving});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: colorScheme.primary.withValues(alpha: 0.08),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.drag_indicator, color: colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isSaving
                  ? 'Guardando nuevo orden...'
                  : 'Arrastra los seis puntos para reorganizar los espacios. Usa los botones inferiores para cancelar o guardar.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class SelectionIndicator extends StatelessWidget {
  final bool visible;

  const SelectionIndicator({super.key, required this.visible});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: scheme.primary,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class ReorderableEntryList<T> extends StatelessWidget {
  final List<T> items;
  final void Function(int oldIndex, int newIndex) onReorder;
  final Widget Function(T item, int index) itemBuilder;

  const ReorderableEntryList({
    super.key,
    required this.items,
    required this.onReorder,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      buildDefaultDragHandles: false,
      onReorder: onReorder,
      proxyDecorator: (child, index, animation) {
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final scale = 1 + (0.02 * animation.value);
            return Transform.scale(scale: scale, child: child);
          },
          child: Material(
            color: Colors.transparent,
            elevation: 6,
            borderRadius: BorderRadius.circular(20),
            shadowColor: colorScheme.primary.withValues(alpha: 0.2),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: child,
            ),
          ),
        );
      },
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return Padding(
          key: ValueKey('$index-$item'),
          padding: const EdgeInsets.only(bottom: 14),
          child: itemBuilder(item, index),
        );
      },
    );
  }
}
