import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class AppDialogAction<T> {
  const AppDialogAction({
    required this.label,
    required this.value,
    this.isPrimary = false,
    this.destructive = false,
    this.enabled = true,
    this.icon,
  });

  final String label;
  final T value;
  final bool isPrimary;
  final bool destructive;
  final bool enabled;
  final IconData? icon;
}

Future<T?> showAppDialog<T>({
  required BuildContext context,
  required String title,
  String? message,
  Widget? content,
  bool barrierDismissible = true,
  List<AppDialogAction<T>> actions = const [],
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final colorScheme = theme.colorScheme;
      final textTheme = theme.textTheme;

      final String? dialogMessage = message;
      final hasBody = (dialogMessage != null && dialogMessage.isNotEmpty) ||
          content != null;

      return AlertDialog(
        backgroundColor: colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: colorScheme.onSurface,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(height: 1.35),
        title: Text(title),
        content: hasBody
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (dialogMessage != null && dialogMessage.isNotEmpty) ...[
                    Text(dialogMessage),
                  ],
                  if (dialogMessage != null &&
                      dialogMessage.isNotEmpty &&
                      content != null)
                    const SizedBox(height: 12),
                  if (content != null) content,
                ],
              )
            : null,
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        actions:
            actions.map((action) => _AppDialogButton(action: action)).toList(),
      );
    },
  );
}

class _AppDialogButton<T> extends StatelessWidget {
  const _AppDialogButton({required this.action});

  final AppDialogAction<T> action;

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    final onPressed =
        action.enabled ? () => navigator.pop<T>(action.value) : null;

    final label = action.label.toUpperCase();
    final icon = action.icon;

    final buttonChild = icon == null
        ? Text(label)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 6),
              Text(label),
            ],
          );

    if (action.isPrimary) {
      final backgroundColor =
          action.destructive ? colorScheme.error : AppTheme.goldAccent;
      final foregroundColor =
          action.destructive ? colorScheme.onError : AppTheme.premiumBlack;

      return FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          disabledBackgroundColor:
              colorScheme.onSurfaceVariant.withValues(alpha: 0.08),
          disabledForegroundColor:
              colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
        child: buttonChild,
      );
    }

    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor:
            action.destructive ? colorScheme.error : colorScheme.primary,
      ),
      child: buttonChild,
    );
  }
}

Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  Widget? content,
  required String confirmLabel,
  String cancelLabel = 'Cancelar',
  bool destructive = false,
  bool barrierDismissible = true,
}) async {
  final result = await showAppDialog<bool>(
    context: context,
    title: title,
    message: message,
    content: content,
    barrierDismissible: barrierDismissible,
    actions: [
      AppDialogAction<bool>(
        label: cancelLabel,
        value: false,
      ),
      AppDialogAction<bool>(
        label: confirmLabel,
        value: true,
        isPrimary: true,
        destructive: destructive,
      ),
    ],
  );

  return result ?? false;
}

Future<void> showAppInfoDialog(
  BuildContext context, {
  required String title,
  required String message,
  String acknowledgeLabel = 'Entendido',
  bool barrierDismissible = true,
}) {
  return showAppDialog<void>(
    context: context,
    title: title,
    message: message,
    barrierDismissible: barrierDismissible,
    actions: [
      AppDialogAction<void>(
        label: acknowledgeLabel,
        value: null,
        isPrimary: true,
      ),
    ],
  );
}
