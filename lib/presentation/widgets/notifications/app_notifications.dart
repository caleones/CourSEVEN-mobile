import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../dialogs/app_dialogs.dart';

class AppNotifications {
  static OverlayEntry? _toastEntry;
  static Timer? _toastTimer;

  static void showSuccessToast(BuildContext context, String message) {
    _toastTimer?.cancel();
    _toastEntry?.remove();

    final overlay = Overlay.of(context, rootOverlay: true);

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastOverlay(
        message: message,
        onDismissed: () {
          if (_toastEntry == entry) {
            _toastTimer?.cancel();
            _toastEntry?.remove();
            _toastEntry = null;
            _toastTimer = null;
          }
        },
      ),
    );

    overlay.insert(entry);
    _toastEntry = entry;

    _toastTimer = Timer(const Duration(seconds: 5), () {
      if (_toastEntry == entry) {
        entry.remove();
        _toastEntry = null;
        _toastTimer = null;
      }
    });
  }

  static Future<void> showFailureDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return showAppInfoDialog(
      context,
      title: title,
      message: message,
      acknowledgeLabel: 'Ok',
    );
  }
}

class _ToastOverlay extends StatefulWidget {
  final String message;
  final VoidCallback onDismissed;

  const _ToastOverlay({
    required this.message,
    required this.onDismissed,
  });

  @override
  State<_ToastOverlay> createState() => _ToastOverlayState();
}

class _ToastOverlayState extends State<_ToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(curved);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;
    final shadowColor = Theme.of(context).shadowColor.withValues(alpha: 0.35);

    return SafeArea(
      child: Stack(
        children: [
          Positioned(
            left: 16,
            right: 16,
            bottom: bottomPadding + 72,
            child: Dismissible(
              key: const ValueKey('app-success-toast'),
              direction: DismissDirection.horizontal,
              onDismissed: (_) => widget.onDismissed(),
              background: const _SwipeIndicator(isStart: true),
              secondaryBackground: const _SwipeIndicator(isStart: false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onDismissed,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF1D1D1D),
                              Color(0xFF121212),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(
                            color: AppTheme.goldAccent.withValues(alpha: 0.45),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: shadowColor,
                              blurRadius: 22,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppTheme.successGreen
                                    .withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                color: AppTheme.goldAccent,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                widget.message,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: AppTheme.premiumWhite,
                                      fontWeight: FontWeight.w600,
                                      height: 1.25,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.swipe_left_alt_rounded,
                              color: AppTheme.mediumGrey,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwipeIndicator extends StatelessWidget {
  final bool isStart;

  const _SwipeIndicator({required this.isStart});

  @override
  Widget build(BuildContext context) {
    final alignment = isStart ? Alignment.centerLeft : Alignment.centerRight;
    final icon = isStart ? Icons.arrow_back_ios_new : Icons.arrow_forward_ios;
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Container(
          width: 90,
          height: 64,
          decoration: BoxDecoration(
            color: AppTheme.premiumBlack.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            icon,
            color: AppTheme.goldAccent.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}
