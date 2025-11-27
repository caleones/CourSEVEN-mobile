import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class ModeFabControls extends StatelessWidget {
  final bool isSaving;
  final bool canSave;
  final VoidCallback? onCancel;
  final VoidCallback? onSave;

  final String saveLabel;
  final String savingLabel;

  final IconData saveIcon;
  final IconData savingIcon;
  final IconData cancelIcon;

  final Color? saveColor;
  final Color? saveForeground;
  final Color? disabledSaveColor;
  final Color? disabledSaveForeground;

  final Color? cancelColor;
  final Color? cancelForeground;

  const ModeFabControls({
    super.key,
    required this.isSaving,
    required this.canSave,
    required this.onCancel,
    required this.onSave,
    this.saveLabel = 'GUARDAR',
    this.savingLabel = 'GUARDANDO…',
    this.saveIcon = Icons.check_rounded,
    this.savingIcon = Icons.hourglass_top_rounded,
    this.cancelIcon = Icons.close_rounded,
    this.saveColor,
    this.saveForeground,
    this.disabledSaveColor,
    this.disabledSaveForeground,
    this.cancelColor,
    this.cancelForeground,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;

    // --- Cancel button colors ---
    final cancelBg = cancelColor ?? colorScheme.error;
    final cancelFg = cancelForeground ?? colorScheme.onError;

    // --- Save button colors ---
    final enabledSaveBg = saveColor ?? AppTheme.goldAccent;
    final enabledSaveFg = saveForeground ?? AppTheme.premiumBlack;

    final disabledBg = disabledSaveColor ?? colorScheme.outlineVariant;
    final disabledFg = disabledSaveForeground ?? colorScheme.onSurface;

    // Si está guardando: SIEMPRE usa colores enabled
    final saveBg =
        isSaving ? enabledSaveBg : (canSave ? enabledSaveBg : disabledBg);

    final saveFg =
        isSaving ? enabledSaveFg : (canSave ? enabledSaveFg : disabledFg);

    final onSavePressed = (canSave && !isSaving) ? onSave : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset),
      child: Row(
        children: [
          FloatingActionButton.small(
            heroTag: '${key ?? hashCode}-cancel',
            onPressed: isSaving ? null : onCancel,
            backgroundColor: cancelBg,
            foregroundColor: cancelFg,
            child: Icon(cancelIcon),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FloatingActionButton.extended(
              heroTag: '${key ?? hashCode}-save',
              onPressed: onSavePressed,
              backgroundColor: saveBg,
              foregroundColor: saveFg,
              icon: Icon(isSaving ? savingIcon : saveIcon),
              label: Text(isSaving ? savingLabel : saveLabel),
            ),
          ),
        ],
      ),
    );
  }
}
