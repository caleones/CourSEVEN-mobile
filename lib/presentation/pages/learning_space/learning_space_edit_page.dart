import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/learning_space.dart';
import '../../providers/learning_space/learning_space_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/hero_header_card.dart';
import '../../widgets/common/labeled_text_field.dart';
import '../../widgets/common/section_card.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../common/hero_page_scaffold.dart';

class LearningSpaceEditPage extends ConsumerStatefulWidget {
  final LearningSpace space;
  final String courseName;

  const LearningSpaceEditPage({
    super.key,
    required this.space,
    required this.courseName,
  });

  @override
  ConsumerState<LearningSpaceEditPage> createState() =>
      _LearningSpaceEditPageState();
}

class _LearningSpaceEditPageState extends ConsumerState<LearningSpaceEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descriptionCtrl;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.space.name);
    _descriptionCtrl =
        TextEditingController(text: widget.space.description ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);
    try {
      final updateUseCase = ref.read(updateLearningSpaceUseCaseProvider);
      final updated = await updateUseCase.execute(
        learningSpaceId: widget.space.id,
        name: _nameCtrl.text.trim(),
        description: _descriptionCtrl.text.trim(),
      );

      if (!mounted) return;
      AppNotifications.showSuccessToast(
        context,
        'El espacio "${updated.name}" se actualizó.',
      );
      Navigator.of(context).pop(updated);
    } catch (e) {
      if (!mounted) return;
      AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo guardar',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final description = widget.space.description?.trim();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: HeroPageScaffold(
          onRefresh: () async {},
          scrollThreshold: 140,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          header: HeroHeaderCard(
            onBack: () => Navigator.of(context).maybePop(),
            onMenuTap: null,
            subtitle: Text(
              widget.courseName,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
            title: 'Editar espacio',
            description: (description != null && description.isNotEmpty)
                ? 'Actualiza la información de ${widget.space.name}.'
                : 'Agrega una descripción para guiar a tus estudiantes.',
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: widget.space.name,
              leadingIcon: Icons.edit_document,
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    LabeledTextField(
                      controller: _nameCtrl,
                      label: 'Nombre',
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Escribe un nombre.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      controller: _descriptionCtrl,
                      label: 'Descripción',
                      hint: 'Describe el propósito del espacio',
                      maxLines: 3,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _isSubmitting ? null : _handleSubmit,
                        icon: Icon(
                          _isSubmitting
                              ? Icons.hourglass_top_rounded
                              : Icons.save_rounded,
                        ),
                        label: Text(_isSubmitting ? 'GUARDANDO…' : 'GUARDAR'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.goldAccent,
                          foregroundColor: AppTheme.premiumBlack,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
