import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/task.dart';
import '../../providers/auth/auth_provider.dart';
import '../../providers/task/task_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/labeled_text_field.dart';
import '../../widgets/common/guideline_row.dart';
import '../../widgets/common/info_banner.dart';

// common pages
import '../common/hero_page_scaffold.dart';

// common widgets
import '../../widgets/common/hero_header_card.dart';
import '../../widgets/common/section_card.dart';
import '../../widgets/notifications/app_notifications.dart';

class LearningSpaceTaskCreatePage extends ConsumerStatefulWidget {
  final String learningSpaceId;
  final String learningSpaceName;
  final String courseName;
  final String weightingMode;
  final Task? editingTask;

  const LearningSpaceTaskCreatePage({
    super.key,
    required this.learningSpaceId,
    required this.learningSpaceName,
    required this.courseName,
    required this.weightingMode,
    this.editingTask,
  });

  bool get isAutoWeighting => weightingMode.toLowerCase() == 'auto';
  bool get isEditing => editingTask != null;

  @override
  ConsumerState<LearningSpaceTaskCreatePage> createState() =>
      _LearningSpaceTaskCreatePageState();
}

class _LearningSpaceTaskCreatePageState
    extends ConsumerState<LearningSpaceTaskCreatePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descriptionCtrl;
  late final TextEditingController _weightCtrl;
  late String _selectedType;
  bool _isSubmitting = false;
  DateTime? _dueDate;
  late final TextEditingController _teacherRatioCtrl;
  late final TextEditingController _peerRatioCtrl;
  String? _ratioError;

  bool get _isAuto => widget.isAutoWeighting;
  bool get _isEditing => widget.isEditing;

  @override
  void initState() {
    super.initState();
    final editing = widget.editingTask;
    _selectedType = editing?.type ?? TaskType.individual;
    _titleCtrl = TextEditingController(text: editing?.title ?? '');
    _descriptionCtrl = TextEditingController(text: editing?.description ?? '');
    _weightCtrl =
        TextEditingController(text: _formatPercentage(editing?.weight));
    _teacherRatioCtrl = TextEditingController(
      text: _formatPercentage(editing?.teacherRatio ?? 100),
    );
    _peerRatioCtrl = TextEditingController(
      text: _formatPercentage(editing?.peerRatio ?? 0),
    );
    _dueDate = editing?.dueDate;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _weightCtrl.dispose();
    _teacherRatioCtrl.dispose();
    _peerRatioCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;
    if (!_validateGroupRatios()) return;

    final userId = ref.read(authNotifierProvider).user?.id;
    if (userId == null) {
      AppNotifications.showFailureDialog(
        context,
        title: 'No pudimos identificar tu sesión',
        message: 'Inicia sesión nuevamente e intenta crear la tarea de nuevo.',
      );
      return;
    }

    final parsedWeight = _parseWeightInput();
    final teacherRatioValue = _selectedType == TaskType.group
        ? _parseRatioValue(_teacherRatioCtrl.text)
        : 100.0;
    final peerRatioValue = _selectedType == TaskType.group
        ? _parseRatioValue(_peerRatioCtrl.text)
        : 0.0;
    final descriptionText = _descriptionCtrl.text.trim();
    final typeValue = _selectedType;

    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);
    try {
      if (_isEditing) {
        final updateUseCase = ref.read(updateTaskUseCaseProvider);
        final updatedTask = await updateUseCase.execute(
          taskId: widget.editingTask!.id,
          title: _titleCtrl.text.trim(),
          description: descriptionText,
          dueDate: _dueDate,
          weight: _isAuto ? null : parsedWeight,
          type: typeValue,
          teacherRatio: teacherRatioValue,
          peerRatio: peerRatioValue,
        );
        if (_isAuto) {
          final autoUseCase =
              ref.read(autoRecalculateTaskWeightsUseCaseProvider);
          await autoUseCase.execute(learningSpaceId: widget.learningSpaceId);
        }
        if (!mounted) return;
        AppNotifications.showSuccessToast(
          context,
          'Tarea "${updatedTask.title}" actualizada.',
        );
        Navigator.of(context).pop(updatedTask);
      } else {
        final createUseCase = ref.read(createTaskUseCaseProvider);
        final task = await createUseCase.execute(
          learningSpaceId: widget.learningSpaceId,
          title: _titleCtrl.text.trim(),
          description: descriptionText.isEmpty ? null : descriptionText,
          type: typeValue,
          weight: _isAuto ? 0 : parsedWeight,
          teacherRatio: teacherRatioValue,
          peerRatio: peerRatioValue,
          createdBy: userId,
          dueDate: _dueDate,
        );
        if (_isAuto) {
          final autoUseCase =
              ref.read(autoRecalculateTaskWeightsUseCaseProvider);
          await autoUseCase.execute(learningSpaceId: widget.learningSpaceId);
        }
        if (!mounted) return;
        AppNotifications.showSuccessToast(
          context,
          'Tarea "${task.title}" creada.',
        );
        Navigator.of(context).pop(task);
      }
    } catch (e) {
      if (!mounted) return;
      AppNotifications.showFailureDialog(
        context,
        title: _isEditing
            ? 'No se pudo actualizar la tarea'
            : 'No se pudo crear la tarea',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  double _parseWeightInput() {
    final raw = _weightCtrl.text.trim().replaceAll(',', '.');
    if (raw.isEmpty) return 0;
    final value = double.tryParse(raw) ?? 0;
    if (value < 0) return 0;
    if (value > 100) return 100;
    return double.parse(value.toStringAsFixed(2));
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final initialDate = _dueDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: 'Selecciona la fecha de entrega',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked == null) return;
    setState(() {
      _dueDate = DateTime(picked.year, picked.month, picked.day, 23, 59);
    });
  }

  String _formatDueDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  double _parseRatioValue(String input) {
    final raw = input.trim().replaceAll(',', '.');
    if (raw.isEmpty) return 0;
    final value = double.tryParse(raw) ?? 0;
    if (value < 0) return 0;
    if (value > 100) return 100;
    return double.parse(value.toStringAsFixed(2));
  }

  bool _validateGroupRatios() {
    if (_selectedType != TaskType.group) {
      if (_ratioError != null) {
        setState(() => _ratioError = null);
      }
      return true;
    }
    final teacherRatio = _parseRatioValue(_teacherRatioCtrl.text);
    final peerRatio = _parseRatioValue(_peerRatioCtrl.text);
    final sum = (teacherRatio + peerRatio).toStringAsFixed(2);
    final isBalanced = sum == '100.00';
    if (!isBalanced) {
      setState(() => _ratioError = 'Los ratios deben sumar exactamente 100%.');
      return false;
    }
    if (_ratioError != null) {
      setState(() => _ratioError = null);
    }
    return true;
  }

  String _formatPercentage(double? value) {
    if (value == null) return '0';
    if (value % 1 == 0) {
      return value.toStringAsFixed(0);
    }
    if ((value * 10) % 1 == 0) {
      return value.toStringAsFixed(1);
    }
    return value.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final headerTitle = _isEditing ? 'Editar tarea' : 'Crear tarea';
    final headerDescription = _isEditing
        ? 'Actualiza la información de la tarea en ${widget.learningSpaceName}.'
        : 'Completa la información para crear una tarea en ${widget.learningSpaceName}.';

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
            title: headerTitle,
            description: headerDescription,
            pillTiles: const [],
          ),
          children: [
            const SizedBox(height: 24),
            SectionCard(
              title: 'Detalles de la tarea',
              leadingIcon: Icons.assignment_add,
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    LabeledTextField(
                      controller: _titleCtrl,
                      label: 'Título',
                      hint: 'Ej. Mapa de Colombia y sus regiones',
                      textInputAction: TextInputAction.next,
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
                      label: 'Descripción (opcional)',
                      hint: 'Explica la consigna o entregable esperado.',
                      maxLines: 4,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Fecha de entrega (opcional)',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: scheme.onSurface.withValues(alpha: 0.75),
                            ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.4),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.event, color: AppTheme.goldAccent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _dueDate == null
                                  ? 'Sin fecha definida'
                                  : 'Vence el ${_formatDueDate(_dueDate!)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color:
                                        scheme.onSurface.withValues(alpha: 0.8),
                                  ),
                            ),
                          ),
                          if (_dueDate != null)
                            TextButton(
                              onPressed: () => setState(() => _dueDate = null),
                              child: const Text('LIMPIAR'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _isSubmitting ? null : _pickDueDate,
                        icon: const Icon(Icons.event_available),
                        label: Text(
                          _dueDate == null
                              ? 'SELECCIONAR FECHA'
                              : 'CAMBIAR FECHA',
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Tipo de tarea',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: scheme.onSurface.withValues(alpha: 0.75),
                            ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Individual'),
                            selectedColor:
                                AppTheme.goldAccent.withValues(alpha: 0.2),
                            selected: _selectedType == TaskType.individual,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _selectedType = TaskType.individual;
                                  _teacherRatioCtrl.text = '100';
                                  _peerRatioCtrl.text = '0';
                                  _ratioError = null;
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Grupal'),
                            selectedColor:
                                AppTheme.goldAccent.withValues(alpha: 0.2),
                            selected: _selectedType == TaskType.group,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _selectedType = TaskType.group;
                                  _ratioError = null;
                                  if (_teacherRatioCtrl.text.trim().isEmpty &&
                                      _peerRatioCtrl.text.trim().isEmpty) {
                                    _teacherRatioCtrl.text = '60';
                                    _peerRatioCtrl.text = '40';
                                  }
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_selectedType == TaskType.group)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Distribución docente / pares',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    color: scheme.onSurface
                                        .withValues(alpha: 0.75),
                                  ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: LabeledTextField(
                                  controller: _teacherRatioCtrl,
                                  label: 'Docente (%)',
                                  hint: 'Ej. 60',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'[0-9.,]'),
                                    ),
                                  ],
                                  textInputAction: TextInputAction.next,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: LabeledTextField(
                                  controller: _peerRatioCtrl,
                                  label: 'Pares (%)',
                                  hint: 'Ej. 40',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'[0-9.,]'),
                                    ),
                                  ],
                                  textInputAction: TextInputAction.next,
                                ),
                              ),
                            ],
                          ),
                          if (_ratioError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                _ratioError!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.error),
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            'La suma debe ser exactamente 100%.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color:
                                      scheme.onSurface.withValues(alpha: 0.65),
                                ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    const SizedBox(height: 16),
                    if (!_isAuto)
                      LabeledTextField(
                        controller: _weightCtrl,
                        label: 'Ponderación (%)',
                        hint: 'Ingresa un valor entre 0 y 100',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9.,]'),
                          ),
                        ],
                        validator: (value) {
                          if (value == null || value.isEmpty) return null;
                          final parsed = double.tryParse(
                            value.replaceAll(',', '.'),
                          );
                          if (parsed == null) {
                            return 'Ingresa un número válido.';
                          }
                          if (parsed < 0 || parsed > 100) {
                            return 'El valor debe estar entre 0 y 100.';
                          }
                          return null;
                        },
                      )
                    else
                      InfoBanner(
                        icon: Icons.auto_mode,
                        bgColor: AppTheme.goldAccent.withValues(alpha: 0.12),
                        fgColor: AppTheme.goldAccent,
                        text:
                            'Este espacio está en modo automático. La ponderación se repartirá equitativamente entre todas las tareas.',
                      ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _isSubmitting ? null : _handleSubmit,
                        icon: Icon(
                          _isSubmitting
                              ? Icons.hourglass_top_rounded
                              : (_isEditing
                                  ? Icons.save_rounded
                                  : Icons.assignment_turned_in),
                        ),
                        label: Text(
                          _isSubmitting
                              ? (_isEditing ? 'ACTUALIZANDO…' : 'CREANDO…')
                              : (_isEditing
                                  ? 'ACTUALIZAR TAREA'
                                  : 'CREAR TAREA'),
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
            const SectionCard(
              title: 'Recomendaciones',
              leadingIcon: Icons.info_outline,
              child: _TaskTips(),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskTips extends StatelessWidget {
  const _TaskTips();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GuidelineRow(
          icon: Icons.people_alt_outlined,
          title: 'Tipo de entrega',
          message:
              'Define si la entrega será individual o grupal para manejar inscripciones y peer reviews.',
        ),
        SizedBox(height: 12),
        GuidelineRow(
          icon: Icons.timeline,
          title: 'Fechas',
          message:
              'Añade fechas y bloques de contenido después para guiar a tus estudiantes.',
        ),
        SizedBox(height: 12),
        GuidelineRow(
          icon: Icons.scale_rounded,
          title: 'Ponderación',
          message:
              'Revisa las ponderaciones desde el panel del espacio cuando quieras ajustar pesos.',
        ),
      ],
    );
  }
}
