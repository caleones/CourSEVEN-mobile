import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/course.dart';
import '../../../domain/use_cases/course/update_course_use_case.dart';
import '../../theme/app_theme.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../../providers/providers.dart';

import '../common/common.dart';

import '../../widgets/common/common.dart';

class CourseEditPage extends ConsumerStatefulWidget {
  final Course course;

  const CourseEditPage({super.key, required this.course});

  @override
  ConsumerState<CourseEditPage> createState() => _CourseEditPageState();
}

class _CourseEditPageState extends ConsumerState<CourseEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descriptionCtrl;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.course.name);
    _descriptionCtrl = TextEditingController(text: widget.course.description);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);

    try {
      final useCase = ref.read(updateCourseUseCaseProvider);
      final updated = await useCase.execute(
        UpdateCourseParams(
          courseId: widget.course.id,
          name: _nameCtrl.text.trim(),
          description: _descriptionCtrl.text.trim(),
        ),
      );

      if (!mounted) return;
      AppNotifications.showSuccessToast(
        context,
        'Curso "${updated.name}" actualizado.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo guardar',
        message: e.toString(),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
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
              'Editar curso',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
            title: widget.course.name,
            description: 'Actualiza la información principal del curso.',
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: 'Detalles principales',
              leadingIcon: Icons.edit_note,
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    LabeledTextField(
                      controller: _nameCtrl,
                      label: 'Nombre del curso',
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Ingresa un nombre válido.';
                        }
                        if (value.trim().length < 3) {
                          return 'Debe tener al menos 3 caracteres.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      controller: _descriptionCtrl,
                      label: 'Descripción (opcional)',
                      maxLines: 4,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Describe brevemente el curso.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _submitting ? null : _handleSubmit,
                        icon: Icon(
                          _submitting
                              ? Icons.hourglass_top
                              : Icons.save_rounded,
                        ),
                        label: Text(_submitting ? 'GUARDANDO...' : 'GUARDAR'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.goldAccent,
                          foregroundColor: AppTheme.premiumBlack,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          textStyle:
                              const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            SectionCard(
              title: 'Contexto del curso',
              leadingIcon: Icons.info_outline,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GuidelineRow(
                    icon: Icons.people,
                    title: 'Estudiantes inscritos',
                    message:
                        'Este cambio es inmediato para los ${widget.course.isActive ? 'estudiantes activos' : 'estudiantes'} que accedan al curso.',
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
