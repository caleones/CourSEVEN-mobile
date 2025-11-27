import 'package:flutter/material.dart';

typedef FloatingShortcutBuilder = Widget Function(
  BuildContext context,
  bool visible,
);

class HeroPageScaffold extends StatefulWidget {
  const HeroPageScaffold({
    super.key,
    required this.header,
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 140),
    this.onRefresh,
    this.scrollThreshold = 140,
    this.floatingShortcutBuilder,
    this.physics = const AlwaysScrollableScrollPhysics(),
  });

  final Widget header;

  final List<Widget> children;

  final EdgeInsets padding;

  final Future<void> Function()? onRefresh;

  final double scrollThreshold;

  final FloatingShortcutBuilder? floatingShortcutBuilder;

  final ScrollPhysics physics;

  @override
  State<HeroPageScaffold> createState() => _HeroPageScaffoldState();
}

class _HeroPageScaffoldState extends State<HeroPageScaffold> {
  late final ScrollController _controller;
  bool _showShortcut = false;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController()..addListener(_onScroll);
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final shouldShow = _controller.offset > widget.scrollThreshold;
    if (shouldShow != _showShortcut) {
      setState(() => _showShortcut = shouldShow);
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      controller: _controller,
      physics: widget.physics,
      padding: widget.padding,
      children: [
        widget.header,
        ...widget.children,
      ],
    );

    final scrollable = widget.onRefresh == null
        ? list
        : RefreshIndicator(
            onRefresh: widget.onRefresh!,
            child: list,
          );

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: scrollable),
        if (widget.floatingShortcutBuilder != null)
          widget.floatingShortcutBuilder!(context, _showShortcut),
      ],
    );
  }
}
