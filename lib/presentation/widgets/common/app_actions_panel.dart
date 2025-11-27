import 'package:flutter/material.dart';

class AppActionsPanel {
  static Future<T?> show<T>({
    required BuildContext context,
    required Widget child,
    double widthFactor = 0.8,
    String barrierLabel = 'Acciones',
    Color barrierColor = Colors.black45,
    Duration transitionDuration = const Duration(milliseconds: 250),
    BorderRadius borderRadius = const BorderRadius.only(
      topLeft: Radius.circular(24),
      bottomLeft: Radius.circular(24),
    ),
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: barrierLabel,
      barrierColor: barrierColor,
      transitionDuration: transitionDuration,
      pageBuilder: (context, _, __) {
        return Align(
          alignment: Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: widthFactor,
            child: Material(
              color: Theme.of(context).cardColor,
              elevation: 12,
              borderRadius: borderRadius,
              child: child,
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }
}
