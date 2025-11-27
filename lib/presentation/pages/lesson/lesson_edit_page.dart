import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/lesson.dart';
import '../../providers/lesson/lesson_provider.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../../widgets/common/common.dart';

import '../../pages/common/common.dart';

class LessonEditPage extends ConsumerStatefulWidget {
  final Lesson lesson;
  final String courseName;
  final String learningSpaceName;

  const LessonEditPage({
    super.key,
    required this.lesson,
    required this.courseName,
    required this.learningSpaceName,
  });

  @override
  ConsumerState<LessonEditPage> createState() => _LessonEditPageState();
}

class _LessonEditPageState extends ConsumerState<LessonEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descriptionCtrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.lesson.title);
    _descriptionCtrl = TextEditingController(text: widget.lesson.description);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);
    try {
      final updateUseCase = ref.read(updateLessonUseCaseProvider);
      final updatedLesson = await updateUseCase.execute(
        lessonId: widget.lesson.id,
        title: _titleCtrl.text.trim(),
        description: _descriptionCtrl.text.trim(),
      );
      if (!mounted) return;
      AppNotifications.showSuccessToast(context, 'Lección actualizada.');
      Navigator.of(context).pop(updatedLesson);
    } catch (e) {
      if (!mounted) return;
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo guardar',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return EditPageScaffold(
      title: widget.courseName,
      subtitle: 'Editar lección de ${widget.learningSpaceName}',
      formKey: _formKey,
      isSaving: _isSaving,
      onSave: _handleSave,
      sections: [
        SectionCard(
          title: 'Información básica',
          leadingIcon: Icons.menu_book_rounded,
          child: Column(
            children: [
              LabeledTextField(
                controller: _titleCtrl,
                label: 'Título',
                hint: 'Ej. Introducción al tema',
                textInputAction: TextInputAction.next,
                validator: (value) {
                  final v = value?.trim() ?? '';
                  if (v.isEmpty) return 'Ingresa un título.';
                  if (v.length < 3) return 'Debe tener al menos 3 caracteres.';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              LabeledTextField(
                controller: _descriptionCtrl,
                label: 'Descripción',
                hint: 'Describe brevemente la lección',
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                validator: (value) {
                  final v = value?.trim() ?? '';
                  if (v.isEmpty) return 'Describe brevemente la lección.';
                  return null;
                },
              ),
            ],
          ),
        ),
      ],
      saveLabel: 'GUARDAR CAMBIOS',
      savingLabel: 'GUARDANDO…',
    );
  }
}
