import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/auth/auth_provider.dart';
import '../../providers/group/group_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/guideline_row.dart';
import '../../widgets/common/hero_header_card.dart';
import '../../widgets/common/labeled_text_field.dart';
import '../../widgets/common/section_card.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../common/hero_page_scaffold.dart';

class LearningSpaceGroupCreatePage extends ConsumerStatefulWidget {
  final String learningSpaceId;
  final String learningSpaceName;
  final String courseName;

  const LearningSpaceGroupCreatePage({
    super.key,
    required this.learningSpaceId,
    required this.learningSpaceName,
    required this.courseName,
  });

  @override
  ConsumerState<LearningSpaceGroupCreatePage> createState() =>
      _LearningSpaceGroupCreatePageState();
}

class _LearningSpaceGroupCreatePageState
    extends ConsumerState<LearningSpaceGroupCreatePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descriptionCtrl;
  late final TextEditingController _maxMembersCtrl;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _descriptionCtrl = TextEditingController();
    _maxMembersCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descriptionCtrl.dispose();
    _maxMembersCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    final userId = ref.read(authNotifierProvider).user?.id;
    if (userId == null) {
      AppNotifications.showFailureDialog(
        context,
        title: 'Acción no disponible',
        message:
            'No pudimos identificar tu sesión. Intenta iniciar sesión nuevamente.',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);
    try {
      final createUseCase = ref.read(createGroupUseCaseProvider);
      final maxMembers = _parseMaxMembers();
      final group = await createUseCase.execute(
        learningSpaceId: widget.learningSpaceId,
        name: _nameCtrl.text.trim(),
        description: _descriptionCtrl.text.trim().isNotEmpty
            ? _descriptionCtrl.text.trim()
            : null,
        maxMembers: maxMembers,
        createdBy: userId,
      );

      if (!mounted) return;
      AppNotifications.showSuccessToast(
        context,
        'Grupo "${group.name}" creado correctamente.',
      );
      Navigator.of(context).pop(group);
    } catch (e) {
      if (!mounted) return;
      AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo crear el grupo',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  int? _parseMaxMembers() {
    final value = _maxMembersCtrl.text.trim();
    if (value.isEmpty) return null;
    final parsed = int.tryParse(value);
    if (parsed == null || parsed < 0) return null;
    return parsed == 0 ? null : parsed;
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
            title: 'Crear grupo',
            description:
                'Completa la información para crear un grupo en ${widget.learningSpaceName}.',
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: 'Nuevo grupo',
              leadingIcon: Icons.groups_rounded,
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    LabeledTextField(
                      controller: _nameCtrl,
                      label: 'Nombre del grupo',
                      hint: 'Ej. Equipo A',
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Ingresa un nombre para el grupo.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      controller: _descriptionCtrl,
                      label: 'Descripción (opcional)',
                      hint: 'Propósito o lineamientos del grupo',
                      maxLines: 3,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      controller: _maxMembersCtrl,
                      label: 'Máximo de integrantes (opcional)',
                      hint: 'Déjalo vacío para ilimitado',
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      validator: (value) {
                        if (value == null || value.isEmpty) return null;
                        final parsed = int.tryParse(value);
                        if (parsed == null) {
                          return 'Ingresa un número válido.';
                        }
                        if (parsed < 0) {
                          return 'No puede ser negativo.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _isSubmitting ? null : _handleSubmit,
                        icon: Icon(
                          _isSubmitting
                              ? Icons.hourglass_top_rounded
                              : Icons.group_add_rounded,
                        ),
                        label: Text(_isSubmitting ? 'CREANDO…' : 'CREAR GRUPO'),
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
            const SectionCard(
              title: 'Consejos rápidos',
              leadingIcon: Icons.info_outline,
              child: _Guidelines(),
            ),
          ],
        ),
      ),
    );
  }
}

class _Guidelines extends StatelessWidget {
  const _Guidelines();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GuidelineRow(
          icon: Icons.group_work_outlined,
          title: 'Trabajo colaborativo',
          message:
              'Los grupos permiten coordinar tareas colaborativas y entregas grupales.',
        ),
        SizedBox(height: 12),
        GuidelineRow(
          icon: Icons.lock_clock,
          title: 'Flexibilidad',
          message:
              'Puedes crear tantos grupos como necesites y editarlos más adelante.',
        ),
        SizedBox(height: 12),
        GuidelineRow(
          icon: Icons.manage_accounts,
          title: 'Gestión de integrantes',
          message:
              'Asigna estudiantes a los grupos desde la vista de gestión de inscritos.',
        ),
      ],
    );
  }
}
