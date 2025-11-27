import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/lesson/lesson_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/notifications/app_notifications.dart';

// common pages
import '../common/hero_page_scaffold.dart';

// common widgets
import '../../widgets/common/hero_header_card.dart';
import '../../widgets/common/section_card.dart';
import '../../widgets/common/labeled_text_field.dart';
import '../../widgets/common/guideline_row.dart';

class LearningSpaceLessonCreatePage extends ConsumerStatefulWidget {
  final String learningSpaceId;
  final String learningSpaceName;
  final String courseName;

  const LearningSpaceLessonCreatePage({
    super.key,
    required this.learningSpaceId,
    required this.learningSpaceName,
    required this.courseName,
  });

  @override
  ConsumerState<LearningSpaceLessonCreatePage> createState() =>
      _LearningSpaceLessonCreatePageState();
}

class _LearningSpaceLessonCreatePageState
    extends ConsumerState<LearningSpaceLessonCreatePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descriptionCtrl;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController();
    _descriptionCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);

    try {
      final createUseCase = ref.read(createLessonUseCaseProvider);
      final lesson = await createUseCase.execute(
        learningSpaceId: widget.learningSpaceId,
        title: _titleCtrl.text.trim(),
        description: _descriptionCtrl.text.trim(),
      );

      if (!mounted) return;
      AppNotifications.showSuccessToast(
        context,
        'Lección "${lesson.title}" creada.',
      );
      Navigator.of(context).pop(lesson);
    } catch (e) {
      if (!mounted) return;
      AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo crear la lección',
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
            title: 'Nueva lección',
            description:
                'Completa la información para añadir una lección en ${widget.learningSpaceName}.',
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: 'Detalles de la lección',
              leadingIcon: Icons.menu_book_rounded,
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    LabeledTextField(
                      controller: _titleCtrl,
                      label: 'Título',
                      hint: 'Ej. ¿Qué es una nación?',
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Ingresa un título.';
                        }
                        if (value.trim().length < 3) {
                          return 'El título debe tener al menos 3 caracteres.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      controller: _descriptionCtrl,
                      label: 'Descripción',
                      hint: 'Describe brevemente el objetivo de la lección.',
                      maxLines: 4,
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
                              : Icons.checklist_rtl,
                        ),
                        label: Text(
                          _isSubmitting ? 'CREANDO…' : 'CREAR LECCIÓN',
                        ),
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
            const SizedBox(height: 14),
            SectionCard(
              title: 'Sugerencias',
              leadingIcon: Icons.lightbulb_outline,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  GuidelineRow(
                    icon: Icons.short_text_rounded,
                    title: 'Títulos claros',
                    message:
                        'Usa títulos cortos y claros para que los estudiantes identifiquen rápidamente el tema.',
                  ),
                  SizedBox(height: 12),
                  GuidelineRow(
                    icon: Icons.library_books,
                    title: 'Contenido variado',
                    message:
                        'Aprovecha los bloques de contenido para subir videos, lecturas o enlaces.',
                  ),
                  SizedBox(height: 12),
                  GuidelineRow(
                    icon: Icons.lock_clock,
                    title: 'Edición flexible',
                    message:
                        'Puedes editar la lección después para activar o desactivar su disponibilidad.',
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
