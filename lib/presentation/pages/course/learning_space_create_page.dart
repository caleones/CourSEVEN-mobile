import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/learning_space/learning_space_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/notifications/app_notifications.dart';

import '../common/common.dart';

import '../../widgets/common/common.dart';

class LearningSpaceCreatePage extends ConsumerStatefulWidget {
  final String courseId;
  final String courseName;
  final int nextPosition;
  final int totalSpaces;
  final bool isAutomaticWeighting;
  final double remainingManualWeight;
  final double currentManualWeightTotal;

  const LearningSpaceCreatePage({
    super.key,
    required this.courseId,
    required this.courseName,
    required this.nextPosition,
    required this.totalSpaces,
    required this.isAutomaticWeighting,
    this.remainingManualWeight = 100,
    this.currentManualWeightTotal = 0,
  });

  @override
  ConsumerState<LearningSpaceCreatePage> createState() =>
      _LearningSpaceCreatePageState();
}

class _LearningSpaceCreatePageState
    extends ConsumerState<LearningSpaceCreatePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descriptionCtrl;
  late final TextEditingController _weightCtrl;
  bool _submitting = false;

  bool get _requiresManualWeight => !widget.isAutomaticWeighting;
  bool get _shouldCollectManualWeight =>
      _requiresManualWeight && widget.remainingManualWeight > 0.01;
  bool get _willAssignZeroWeight =>
      _requiresManualWeight && !_shouldCollectManualWeight;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _descriptionCtrl = TextEditingController();
    final initialWeight = _shouldCollectManualWeight
        ? _formatWeight(
            widget.remainingManualWeight.clamp(0, 100).toDouble(),
          )
        : '';
    _weightCtrl = TextEditingController(text: initialWeight);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descriptionCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      final createUseCase = ref.read(createLearningSpaceUseCaseProvider);
      final autoWeightUseCase = widget.isAutomaticWeighting
          ? ref.read(autoRecalculateLearningSpaceWeightsUseCaseProvider)
          : null;
      final double? manualWeight = _requiresManualWeight
          ? (_shouldCollectManualWeight ? _parseWeight() : 0)
          : null;

      final space = await createUseCase.execute(
        courseId: widget.courseId,
        name: _nameCtrl.text,
        description: _descriptionCtrl.text,
        weight: manualWeight,
        position: widget.nextPosition,
      );

      if (widget.isAutomaticWeighting && autoWeightUseCase != null) {
        await autoWeightUseCase.execute(courseId: widget.courseId);
      }

      if (!mounted) return;
      final successMessage = widget.isAutomaticWeighting
          ? '"${space.name}" fue registrado y equilibramos la ponderación automáticamente.'
          : _willAssignZeroWeight
              ? '"${space.name}" se creó con ponderación 0%. Ajusta los pesos manualmente cuando estés listo.'
              : '"${space.name}" fue registrado exitosamente.';
      AppNotifications.showSuccessToast(context, successMessage);
      Navigator.of(context).pop(space);
    } catch (e) {
      if (!mounted) return;
      await AppNotifications.showFailureDialog(
        context,
        title: 'No pudimos crear el espacio',
        message: e.toString(),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  double _parseWeight() {
    final raw = _weightCtrl.text.trim().replaceAll(',', '.');
    final value = double.tryParse(raw) ?? 0;
    return value.clamp(0, 100);
  }

  String _formatWeight(double value) {
    if (value <= 0) {
      return '0';
    }
    if (value % 1 == 0) {
      return value.toStringAsFixed(0);
    }
    var text = value.toStringAsFixed(2);
    text = text.replaceFirst(RegExp(r'0+$'), '');
    text = text.replaceFirst(RegExp(r'\.$'), '');
    return text;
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
            title: 'Crear espacio de aprendizaje',
            description:
                'Completa la información para añadir un nuevo espacio al curso.',
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title:
                  'Nuevo espacio (${widget.nextPosition.toString().padLeft(2, '0')})',
              leadingIcon: Icons.auto_awesome_motion,
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    LabeledTextField(
                      controller: _nameCtrl,
                      label: 'Nombre',
                      hint: 'Ej. Laboratorios iniciales',
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Escribe un nombre para el espacio.';
                        }
                        if (value.trim().length < 3) {
                          return 'Usa al menos 3 caracteres.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      controller: _descriptionCtrl,
                      label: 'Descripción (opcional)',
                      hint: 'Describe brevemente qué se trabajará aquí',
                      maxLines: 3,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 16),
                    if (_requiresManualWeight &&
                        _shouldCollectManualWeight) ...[
                      LabeledTextField(
                        controller: _weightCtrl,
                        label: 'Ponderación %',
                        hint: _shouldCollectManualWeight
                            ? 'Debes usar ${_formatWeight(widget.remainingManualWeight)}%'
                            : 'Sin disponibilidad',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        validator: (value) {
                          if (!_shouldCollectManualWeight) {
                            return null;
                          }
                          final raw = value?.trim();
                          if (raw == null || raw.isEmpty) {
                            return 'Define la ponderación para este bloque.';
                          }
                          final parsed =
                              double.tryParse(raw.replaceAll(',', '.')) ?? -1;
                          if (parsed < 0 || parsed > 100) {
                            return 'Debe estar entre 0 y 100.';
                          }
                          const tolerance = 0.01;
                          final remaining = widget.remainingManualWeight;
                          if ((parsed - remaining).abs() > tolerance) {
                            return 'Debes asignar exactamente ${_formatWeight(remaining)}%.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      InfoBanner(
                        icon: Icons.info_outline,
                        bgColor: AppTheme.goldAccent.withValues(alpha: 0.15),
                        fgColor: AppTheme.goldAccent,
                        text:
                            'Necesitas asignar exactamente ${_formatWeight(widget.remainingManualWeight)}% para completar el 100% del curso.',
                      ),
                      const SizedBox(height: 16),
                    ] else if (_requiresManualWeight &&
                        _willAssignZeroWeight) ...[
                      InfoBanner(
                        icon: Icons.warning_amber_rounded,
                        bgColor: Colors.redAccent.withValues(alpha: 0.12),
                        fgColor: Colors.redAccent,
                        outlined: true,
                        outlineColor: Colors.redAccent.withValues(alpha: 0.4),
                        text:
                            'Las ponderaciones actuales ya suman 100%. Este espacio se creará con 0% y deberás ajustar el esquema manualmente luego.',
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (!_requiresManualWeight) ...[
                      InfoBanner(
                        icon: Icons.auto_mode,
                        bgColor: AppTheme.goldAccent.withValues(alpha: 0.15),
                        fgColor: AppTheme.goldAccent,
                        text:
                            'La ponderación se asignará automáticamente en función del número de espacios publicados.',
                      ),
                      const SizedBox(height: 16),
                    ],
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _submitting ? null : _handleSubmit,
                        icon: Icon(
                          _submitting
                              ? Icons.hourglass_top_rounded
                              : Icons.save_as_rounded,
                        ),
                        label: Text(
                          _submitting ? 'CREANDO...' : 'CREAR ESPACIO',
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
                children: [
                  GuidelineRow(
                    icon: Icons.timeline,
                    title: 'Orden del curso',
                    message:
                        'Este espacio ocupará la posición #${widget.nextPosition}. Puedes reorganizarlos luego desde la vista principal.',
                  ),
                  const SizedBox(height: 12),
                  GuidelineRow(
                    icon: widget.isAutomaticWeighting
                        ? Icons.auto_mode
                        : Icons.balance,
                    title: widget.isAutomaticWeighting
                        ? 'Ponderación automática'
                        : 'Ponderación total',
                    message: widget.isAutomaticWeighting
                        ? 'Este curso reparte automáticamente el 100% entre los espacios publicados. Cada nuevo bloque se ajustará sin intervención manual.'
                        : 'Tus espacios actuales suman ${_formatWeight(widget.currentManualWeightTotal.clamp(0, 100).toDouble())}%. Debes llegar a 100% asignando ${_formatWeight(widget.remainingManualWeight)}% al nuevo bloque.',
                  ),
                  if (widget.totalSpaces > 0) ...[
                    const SizedBox(height: 12),
                    GuidelineRow(
                      icon: Icons.layers,
                      title: 'Contexto actual',
                      message:
                          'Ya tienes ${widget.totalSpaces} espacios publicados en este curso.',
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
