import 'package:flutter/material.dart';

import '../common/common.dart';
import '../../widgets/common/common.dart';
import '../../widgets/bottom_navigation_dock.dart';
import '../../theme/app_theme.dart';

class EditPageScaffold extends StatelessWidget {
  final String title;
  final String subtitle;

  final GlobalKey<FormState> formKey;
  final List<Widget> sections;

  final VoidCallback onSave;
  final bool isSaving;

  final bool showDock;

  final String saveLabel;
  final String savingLabel;

  const EditPageScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.formKey,
    required this.sections,
    required this.onSave,
    required this.isSaving,
    this.showDock = false,
    this.saveLabel = 'GUARDAR',
    this.savingLabel = 'GUARDANDO…',
  });

  @override
  Widget build(BuildContext context) {
    const bottomPadding = 32.0;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar:
          showDock ? const BottomNavigationDock(indexOverride: -1) : null,
      body: SafeArea(
        child: HeroPageScaffold(
          onRefresh: () async {},
          scrollThreshold: 140,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, bottomPadding),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            title: title,
            subtitle: Text(subtitle),
            description: 'Actualiza la información principal del curso.',
            pillTiles: const [],
          ),
          children: [
            Form(
              key: formKey,
              child: Column(
                children: [
                  ...sections,
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: isSaving ? null : onSave,
                      icon: Icon(
                        isSaving
                            ? Icons.hourglass_top_rounded
                            : Icons.save_rounded,
                      ),
                      label: Text(isSaving ? savingLabel : saveLabel),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.goldAccent,
                        foregroundColor: AppTheme.premiumBlack,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        textStyle: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
