import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/course.dart';
import '../../../../domain/use_cases/course/create_course_use_case.dart';
import '../../../providers/providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/notifications/app_notifications.dart';

import '../../common/common.dart';

import '../../../widgets/common/common.dart';

class CourseCreatePage extends ConsumerStatefulWidget {
  const CourseCreatePage({super.key});

  @override
  ConsumerState<CourseCreatePage> createState() => _CourseCreatePageState();
}

class _CourseCreatePageState extends ConsumerState<CourseCreatePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  bool _submitting = false;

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
    final user = ref.read(authNotifierProvider).user;
    if (user == null) {
      await _showErrorDialog(
        'No pudimos identificar tu sesión, vuelve a iniciar.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final useCase = ref.read(createCourseUseCaseProvider);
      final Course result = await useCase.execute(
        CreateCourseParams(
          name: _nameCtrl.text.trim(),
          description: _descriptionCtrl.text.trim(),
          teacherId: user.id,
        ),
      );

      if (!mounted) return;
      AppNotifications.showSuccessToast(
        context,
        'Tu curso "${result.name}" está listo. Código ${result.joinCode}.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final raw = e.toString().replaceFirst('Exception: ', '');
      await _showErrorDialog(
        'No pudimos crear el curso. $raw',
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _showErrorDialog(String message) async {
    await AppNotifications.showFailureDialog(
      context,
      title: 'No se pudo crear el curso',
      message: message,
    );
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
              'Mi enseñanza',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
            title: 'Crear curso',
            description: 'Completa la información para abrir un nuevo curso.',
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: 'Información del curso',
              leadingIcon: Icons.menu_book,
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    LabeledTextField(
                      controller: _nameCtrl,
                      label: 'Nombre del curso',
                      hint: 'Ej. Álgebra avanzada',
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Ingresa un nombre válido';
                        }
                        if (value.trim().length < 3) {
                          return 'Debe tener al menos 3 caracteres';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      controller: _descriptionCtrl,
                      label: 'Descripción',
                      hint:
                          'Cuéntale a tus estudiantes de qué trata este curso',
                      maxLines: 4,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Describe brevemente el curso';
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
                              : Icons.check_circle,
                        ),
                        label: Text(_submitting ? 'CREANDO...' : 'CREAR CURSO'),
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
            _GuidelinesCard(submitting: _submitting),
          ],
        ),
      ),
    );
  }
}

class _GuidelinesCard extends StatelessWidget {
  final bool submitting;
  const _GuidelinesCard({required this.submitting});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Antes de crear',
      leadingIcon: Icons.info_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GuidelineRow(
            icon: Icons.numbers,
            title: 'Código único',
            message:
                'Generamos automáticamente un código exclusivo y te lo mostramos al finalizar. Compártelo solo cuando estés listo.',
          ),
          const SizedBox(height: 12),
          GuidelineRow(
            icon: submitting ? Icons.lock_clock : Icons.touch_app,
            title: 'Tiempo de creación',
            message:
                'El proceso tarda solo unos segundos. No cierres esta pantalla hasta ver la confirmación.',
          ),
          const SizedBox(height: 12),
          const GuidelineRow(
            icon: Icons.share,
            title: 'Comparte con tus estudiantes',
            message:
                'Una vez el curso esté listo, envía el código para que tus estudiantes puedan unirse de inmediato.',
          ),
        ],
      ),
    );
  }
}
