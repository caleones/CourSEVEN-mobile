import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/navigation_observer.dart';
import '../../../domain/models/content_block.dart';
import '../../../domain/models/course.dart';
import '../../../domain/models/learning_space.dart';
import '../../../domain/models/lesson.dart';

import '../../providers/providers.dart';

import '../../theme/app_theme.dart';
import '../../widgets/bottom_navigation_dock.dart';
import '../../widgets/common/common.dart';

import '../../widgets/content_block/content_block_components.dart';
import '../../widgets/content_block/content_block_continuous_list.dart';
import '../../widgets/content_block/content_block_utils.dart';
import '../../widgets/dialogs/app_dialogs.dart';
import '../../widgets/lesson/lesson_actions_drawer.dart';
import '../../widgets/notifications/app_notifications.dart';
import '../common/common.dart';
import '../course/course_students_page.dart';
import 'lesson_edit_page.dart';

class LessonDetailPage extends ConsumerStatefulWidget {
  final Course course;
  final LearningSpace learningSpace;
  final Lesson lesson;
  final bool isTeacherView;

  const LessonDetailPage({
    super.key,
    required this.course,
    required this.learningSpace,
    required this.lesson,
    required this.isTeacherView,
  });

  @override
  ConsumerState<LessonDetailPage> createState() => _LessonDetailPageState();
}

class _LessonDetailPageState extends ConsumerState<LessonDetailPage>
    with RouteAware {
  late Lesson _lesson;
  late ContentBlockOwnerArgs _ownerArgs;
  final Map<String, String> _draftContents = {};
  List<ContentBlock> _blocks = [];
  List<ContentBlock> _reorderBuffer = [];
  bool _isOrganizing = false;
  bool _isSavingOrder = false;
  bool _isCreatingBlock = false;
  bool _isFabExpanded = false;
  bool _isLifecycleBusy = false;
  String? _editingBlockId;
  String? _savingBlockId;
  ProviderSubscription<AsyncValue<List<ContentBlock>>>? _blocksSubscription;
  final RouteObserver<PageRoute<dynamic>> _routeObserver = routeObserver;
  bool _guardRegistered = false;
  late final StateController<UnsavedChangesGuard?> _unsavedGuardController;

  bool get _hasPendingDrafts =>
      _draftContents.isNotEmpty || _savingBlockId != null;

  ContentRenderingMode get _contentRenderingMode => widget.isTeacherView
      ? ContentRenderingMode.block
      : ContentRenderingMode.continuous;

  @override
  void initState() {
    super.initState();
    _lesson = widget.lesson;
    _ownerArgs = ContentBlockOwnerArgs(
      ownerType: 'lesson',
      ownerId: _lesson.id,
    );

    _blocksSubscription = ref.listenManual<AsyncValue<List<ContentBlock>>>(
      contentBlocksByOwnerProvider(_ownerArgs),
      (_, next) {
        next.whenData((value) {
          if (!mounted) return;
          setState(() {
            _blocks = List<ContentBlock>.from(value)
              ..sort((a, b) => a.position.compareTo(b.position));
            if (!_isOrganizing) {
              _reorderBuffer = List<ContentBlock>.from(_blocks);
            }
          });
        });
      },
      fireImmediately: true,
    );

    _unsavedGuardController = ref.read(unsavedChangesGuardProvider.notifier);
    _scheduleGuardRegistration();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      _routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPush() {
    _collapseFab();
  }

  @override
  void didPopNext() {
    _collapseFab();
  }

  @override
  void didPushNext() {
    _collapseFab();
  }

  @override
  void dispose() {
    _blocksSubscription?.close();
    _routeObserver.unsubscribe(this);
    _unsavedGuardController.state = null;
    super.dispose();
  }

  void _scheduleGuardRegistration() {
    if (_guardRegistered) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _unsavedGuardController.state =
          (intent) => _confirmDiscardDrafts(intentDescription: intent);
    });
    _guardRegistered = true;
  }

  Future<bool> _confirmDiscardDrafts({String? intentDescription}) async {
    if (!_hasPendingDrafts) return true;
    _releaseEditorFocus();
    final actionLabel = intentDescription ?? 'continuar';
    final result = await showAppConfirmDialog(
      context,
      title: 'Cambios sin guardar',
      message: 'Tienes ediciones pendientes en tus bloques. Si continúas para '
          '$actionLabel se perderán. ¿Deseas descartarlas?',
      confirmLabel: 'Descartar y continuar',
      cancelLabel: 'Seguir editando',
      destructive: true,
    );
    if (result == true && mounted) {
      setState(() {
        _draftContents.clear();
        _editingBlockId = null;
        _savingBlockId = null;
      });
      return true;
    }
    return result;
  }

  void _showToast(String message) {
    AppNotifications.showSuccessToast(context, message);
  }

  Future<void> _showBlockingDialog(String message) {
    return AppNotifications.showFailureDialog(
      context,
      title: 'Acción no disponible',
      message: message,
    );
  }

  Future<bool> _showConfirmationDialog({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    return showAppConfirmDialog(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: 'Cancelar',
      destructive: destructive,
    );
  }

  Future<void> _refreshBlocks() async {
    final _ =
        await ref.refresh(contentBlocksByOwnerProvider(_ownerArgs).future);
  }

  void _toggleFab() {
    setState(() => _isFabExpanded = !_isFabExpanded);
  }

  void _collapseFab() {
    if (!_isFabExpanded) return;
    if (mounted) {
      setState(() => _isFabExpanded = false);
    } else {
      _isFabExpanded = false;
    }
  }

  Future<void> _handleCreateTextBlock() async {
    if (_isCreatingBlock) return;
    if (!await _confirmDiscardDrafts(
      intentDescription: 'crear un nuevo bloque',
    )) {
      return;
    }
    setState(() => _isCreatingBlock = true);
    try {
      final useCase = ref.read(addTextBlockUseCaseProvider);
      await useCase.execute(ownerType: 'lesson', ownerId: _lesson.id);
      await _refreshBlocks();
      if (!mounted) return;
      _showToast('Bloque de texto creado.');
    } catch (e) {
      if (!mounted) return;
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo crear el bloque',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isCreatingBlock = false);
      }
    }
  }

  Future<void> _enterOrganizeMode() async {
    if (_blocks.length < 2) {
      await _showBlockingDialog(
        'Necesitas al menos dos bloques para reorganizar esta lección.',
      );
      return;
    }
    if (_isOrganizing) return;
    if (!await _confirmDiscardDrafts(
      intentDescription: 'organizar el contenido',
    )) {
      return;
    }
    setState(() {
      _isOrganizing = true;
      _reorderBuffer = List<ContentBlock>.from(_blocks);
      _editingBlockId = null;
    });
    HapticFeedback.lightImpact();
  }

  void _cancelOrganizeMode() {
    if (_isSavingOrder) return;
    setState(() {
      _isOrganizing = false;
      _reorderBuffer = List<ContentBlock>.from(_blocks);
    });
  }

  void _handleReorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final updated = List<ContentBlock>.from(_reorderBuffer);
    final block = updated.removeAt(oldIndex);
    updated.insert(newIndex, block);
    setState(() => _reorderBuffer = updated);
    HapticFeedback.selectionClick();
  }

  Future<void> _saveBlocksOrder() async {
    if (_isSavingOrder) return;
    var hasChanges = _reorderBuffer.length != _blocks.length;
    if (!hasChanges) {
      for (var i = 0; i < _reorderBuffer.length; i++) {
        if (_reorderBuffer[i].id != _blocks[i].id) {
          hasChanges = true;
          break;
        }
      }
    }
    if (!hasChanges) {
      _showToast('El orden permanece igual.');
      _cancelOrganizeMode();
      return;
    }
    setState(() => _isSavingOrder = true);
    try {
      final useCase = ref.read(reorderContentBlocksUseCaseProvider);
      await useCase.execute(
        orderedBlockIds: _reorderBuffer.map((b) => b.id).toList(),
      );
      await _refreshBlocks();
      if (!mounted) return;
      setState(() {
        _isSavingOrder = false;
        _isOrganizing = false;
      });
      _showToast('Orden guardado.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingOrder = false);
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo guardar el orden',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    }
  }

  void _startEditingBlock(ContentBlock block) {
    if (_isOrganizing) return;
    setState(() {
      _editingBlockId = block.id;
      _draftContents.putIfAbsent(block.id, () => readBlockMarkdown(block));
    });
  }

  void _cancelEditingBlock() {
    if (_editingBlockId == null || _savingBlockId != null) return;
    setState(() {
      _draftContents.remove(_editingBlockId);
      _editingBlockId = null;
    });
  }

  Future<void> _saveBlockContent(ContentBlock block) async {
    final draft = _draftContents[block.id];
    if (draft == null || draft.trim() == readBlockMarkdown(block).trim()) {
      setState(() {
        _draftContents.remove(block.id);
        _editingBlockId = null;
      });
      return;
    }
    setState(() => _savingBlockId = block.id);
    try {
      final useCase = ref.read(updateBlockUseCaseProvider);
      await useCase.execute(
        blockId: block.id,
        data: _withUpdatedContent(block, draft.trim()),
      );
      await _refreshBlocks();
      if (!mounted) return;
      setState(() {
        _savingBlockId = null;
        _editingBlockId = null;
        _draftContents.remove(block.id);
      });
      _showToast('Bloque actualizado.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingBlockId = null);
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo guardar el bloque',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    }
  }

  Future<void> _toggleLessonStatus() async {
    if (_isLifecycleBusy) return;
    final targetActive = !_lesson.isActive;
    final confirm = await _showConfirmationDialog(
      title: targetActive ? 'Reactivar lección' : 'Suspender lección',
      message: targetActive
          ? 'Tus estudiantes volverán a ver esta lección de inmediato.'
          : 'Los estudiantes dejarán de ver esta lección hasta que la reactives.',
      confirmLabel: targetActive ? 'REACTIVAR' : 'SUSPENDER',
    );
    if (!confirm) return;
    setState(() => _isLifecycleBusy = true);
    try {
      final updateLesson = ref.read(updateLessonUseCaseProvider);
      final updated = await updateLesson.execute(
        lessonId: _lesson.id,
        isActive: targetActive,
      );
      if (!mounted) return;
      setState(() {
        _lesson = updated;
        _isLifecycleBusy = false;
      });
      _showToast(targetActive ? 'Lección reactivada.' : 'Lección suspendida.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLifecycleBusy = false);
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo actualizar la lección',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    }
  }

  Future<void> _deleteLesson() async {
    if (_isLifecycleBusy) return;
    final confirm = await _showConfirmationDialog(
      title: 'Eliminar lección',
      message:
          'Eliminarás el contenido asociado a esta lección. Esta acción no se puede deshacer.',
      confirmLabel: 'ELIMINAR',
      destructive: true,
    );
    if (!confirm) return;
    setState(() => _isLifecycleBusy = true);
    try {
      final deleteLesson = ref.read(deleteLessonUseCaseProvider);
      await deleteLesson.execute(_lesson.id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      _showToast('Lección eliminada.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLifecycleBusy = false);
      await AppNotifications.showFailureDialog(
        context,
        title: 'No se pudo eliminar la lección',
        message: 'Intenta nuevamente en unos segundos. Detalle: $e',
      );
    }
  }

  Future<void> _openEditLesson() async {
    if (!await _confirmDiscardDrafts(
      intentDescription: 'editar la lección',
    )) {
      return;
    }
    if (!mounted) return;
    final updatedLesson = await Navigator.of(context).push<Lesson>(
      MaterialPageRoute(
        builder: (_) => LessonEditPage(
          lesson: _lesson,
          courseName: widget.course.name,
          learningSpaceName: widget.learningSpace.name,
        ),
      ),
    );
    if (updatedLesson != null && mounted) {
      setState(() {
        _lesson = updatedLesson;
      });
    }
  }

  void _releaseEditorFocus() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Map<String, dynamic> _withUpdatedContent(
    ContentBlock block,
    String newContent,
  ) {
    return {'markdown': newContent};
  }

  void _showActionsPanel() {
    if (!widget.isTeacherView) return;
    _collapseFab();
    AppActionsPanel.show(
      context: context,
      widthFactor: 0.85,
      barrierLabel: 'Acciones de la lección',
      child: LessonActionsDrawer(
        isTeacherView: widget.isTeacherView,
        onClose: () => Navigator.of(context).pop(),
        onCreateTextBlock: widget.isTeacherView && !_isCreatingBlock
            ? () {
                Navigator.of(context).pop();
                _handleCreateTextBlock();
              }
            : null,
        onEditLesson: widget.isTeacherView
            ? () {
                Navigator.of(context).pop();
                _openEditLesson();
              }
            : null,
        onOrganizeBlocks: widget.isTeacherView && !_isOrganizing
            ? () {
                Navigator.of(context).pop();
                _enterOrganizeMode();
              }
            : null,
        onViewStudents: () async {
          Navigator.of(context).pop();
          if (!await _confirmDiscardDrafts(
            intentDescription: 'ver estudiantes',
          )) {
            return;
          }
          if (!context.mounted) return;
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CourseStudentsPage(
                courseId: widget.course.id,
                courseName: widget.course.name,
              ),
            ),
          );
        },
        onToggleLessonStatus: widget.isTeacherView
            ? () {
                Navigator.of(context).pop();
                _toggleLessonStatus();
              }
            : null,
        onDeleteLesson: widget.isTeacherView && !_lesson.isActive
            ? () {
                Navigator.of(context).pop();
                _deleteLesson();
              }
            : null,
        organizeEnabled: _blocks.length >= 2 && !_isCreatingBlock,
        isOrganizing: _isOrganizing || _isSavingOrder,
        isLessonActive: _lesson.isActive,
        isLifecycleBusy: _isLifecycleBusy,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final blocksAsync = ref.watch(contentBlocksByOwnerProvider(_ownerArgs));
    final hasFloatingPanel = _isOrganizing;
    final bottomPadding = hasFloatingPanel ? 140.0 : 32.0;
    final fabLocation = hasFloatingPanel
        ? FloatingActionButtonLocation.centerFloat
        : FloatingActionButtonLocation.endFloat;

    final scheme = Theme.of(context).colorScheme;
    final lessonDescription = _lesson.description.trim();
    final headerDescription = lessonDescription.isNotEmpty
        ? lessonDescription
        : 'Mantén esta lección actualizada para tus estudiantes.';

    final pills = <Widget>[
      InfoPill(
        label: 'Bloques',
        value: '${_blocks.length}',
        icon: Icons.view_agenda_rounded,
      ),
      InfoPill(
        label: 'Creada',
        value: _formatDate(_lesson.createdAt),
        icon: Icons.calendar_month_rounded,
      ),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final canLeave = await _confirmDiscardDrafts(
          intentDescription: 'salir de la lección',
        );
        if (canLeave && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        floatingActionButton: _buildFab(context),
        floatingActionButtonLocation: fabLocation,
        bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
        body: SafeArea(
          child: HeroPageScaffold(
            onRefresh: _refreshBlocks,
            scrollThreshold: 140,
            padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPadding),
            header: HeroHeaderCard(
              onBack: () => Navigator.of(context).maybePop(),
              onMenuTap: widget.isTeacherView ? _showActionsPanel : null,
              subtitle: Text(
                '${widget.course.name} · ${widget.learningSpace.name}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.7),
                    ),
              ),
              title: _lesson.title,
              description: headerDescription,
              pillTiles: pills,
              contentBelowPills: !_lesson.isActive
                  ? InfoBanner(
                      icon: Icons.visibility_off_rounded,
                      bgColor: Colors.orangeAccent.withValues(alpha: 0.18),
                      fgColor: Colors.orangeAccent,
                      text: widget.isTeacherView
                          ? 'Esta lección está suspendida. Reactívala para que tus estudiantes la vean.'
                          : 'Tu docente suspendió esta lección temporalmente.',
                    )
                  : null,
            ),
            children: [
              const SizedBox(height: 24),
              _buildBlocksSection(blocksAsync),
            ],
            floatingShortcutBuilder: (context, visible) {
              if (!widget.isTeacherView) return const SizedBox.shrink();
              return HeroMenuShortcut(
                visible: visible,
                onTap: _showActionsPanel,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget? _buildFab(BuildContext context) {
    if (_isOrganizing) {
      return ModeFabControls(
        isSaving: _isSavingOrder,
        canSave: true,
        onCancel: _cancelOrganizeMode,
        onSave: _saveBlocksOrder,
        saveIcon: Icons.save_rounded,
        savingIcon: Icons.hourglass_top_rounded,
        saveColor: AppTheme.goldAccent,
        saveForeground: AppTheme.premiumBlack,
      );
    }
    if (!widget.isTeacherView) return null;
    return ExpandableActionsFab(
      isExpanded: _isFabExpanded,
      onToggle: _toggleFab,
      primaryLabel: 'CREAR CONTENIDO',
      actions: [
        FabActionConfig(
          heroTag: 'lesson-create-text-block',
          label: _isCreatingBlock ? 'CREANDO…' : 'CREAR TEXTO',
          icon: Icons.text_fields_rounded,
          onTap: _isCreatingBlock ? null : _handleCreateTextBlock,
        ),
      ],
    );
  }

  Widget _buildBlocksSection(AsyncValue<List<ContentBlock>> blocksAsync) {
    final subtitle = widget.isTeacherView
        ? 'Crea, edita y reorganiza los bloques desde el menú (☰).'
        : 'Explora el contenido publicado por tu docente.';

    if (blocksAsync.isLoading) {
      return SectionCard(
        title: 'Contenido de la lección',
        subtitle: subtitle,
        count: _blocks.isEmpty ? null : _blocks.length,
        countSuffix: 'bloques',
        leadingIcon: Icons.view_agenda_rounded,
        child: const _SectionLoader(label: 'Cargando bloques…'),
      );
    }

    if (blocksAsync.hasError) {
      return SectionCard(
        title: 'Contenido de la lección',
        subtitle: subtitle,
        count: _blocks.isEmpty ? null : _blocks.length,
        countSuffix: 'bloques',
        leadingIcon: Icons.view_agenda_rounded,
        child: _SectionError(
          message: 'No pudimos cargar los bloques.',
          onRetry: _refreshBlocks,
        ),
      );
    }

    if (_blocks.isEmpty) {
      return SectionCard(
        title: 'Contenido de la lección',
        subtitle: subtitle,
        count: 0,
        countSuffix: 'bloques',
        leadingIcon: Icons.view_agenda_rounded,
        child: EmptyContentBanner(
          message: widget.isTeacherView
              ? 'Usa “Crear texto” para publicar el contenido de esta lección.'
              : 'El docente aún no ha publicado contenido en esta lección.',
        ),
      );
    }

    if (_contentRenderingMode == ContentRenderingMode.continuous) {
      return SectionCard(
        title: 'Contenido de la lección',
        subtitle: subtitle,
        count: _blocks.length,
        countSuffix: 'bloques',
        leadingIcon: Icons.view_agenda_rounded,
        child: ContentBlockContinuousCard(
          blocks: _blocks,
          showPositionBadge: false,
          showTypeChip: false,
        ),
      );
    }

    final contentList = _isOrganizing
        ? _buildReorderableBlocks()
        : Column(
            children: [
              for (var i = 0; i < _blocks.length; i++)
                Builder(
                  builder: (context) {
                    final block = _blocks[i];
                    final savedText = readBlockMarkdown(block);
                    final draftText = _draftContents[block.id] ?? savedText;
                    final isEditing = _editingBlockId == block.id;
                    final hasDraft = _draftContents.containsKey(block.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: ContentBlockTile(
                        block: block,
                        displayPosition: i + 1,
                        isEditing: isEditing,
                        displayText: savedText,
                        draftText: draftText,
                        hasDraft: hasDraft,
                        onEdit: widget.isTeacherView
                            ? () => _startEditingBlock(block)
                            : null,
                        onChanged: (value) {
                          setState(() {
                            if (value == savedText) {
                              _draftContents.remove(block.id);
                            } else {
                              _draftContents[block.id] = value;
                            }
                          });
                        },
                        onCancel: _cancelEditingBlock,
                        onSave: (_) => _saveBlockContent(block),
                        isSaving: _savingBlockId == block.id,
                      ),
                    );
                  },
                ),
            ],
          );

    return SectionCard(
      title: 'Contenido de la lección',
      subtitle: subtitle,
      count: _reorderBuffer.length,
      countSuffix: 'bloques',
      leadingIcon: Icons.view_agenda_rounded,
      child: Column(
        children: [
          if (_isOrganizing) ...[
            ContentBlockReorderHint(
              isSaving: _isSavingOrder,
              idleLabel: 'Arrastra los bloques para organizar la lección.',
            ),
            const SizedBox(height: 12),
          ],
          contentList,
        ],
      ),
    );
  }

  Widget _buildReorderableBlocks() {
    final colorScheme = Theme.of(context).colorScheme;
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      onReorder: _handleReorder,
      buildDefaultDragHandles: false,
      itemCount: _reorderBuffer.length,
      proxyDecorator: (child, index, animation) {
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final scale = 1 + (0.02 * animation.value);
            return Transform.scale(scale: scale, child: child);
          },
          child: Material(
            color: Colors.transparent,
            elevation: 6,
            borderRadius: BorderRadius.circular(20),
            shadowColor: colorScheme.primary.withValues(alpha: 0.2),
            child: child,
          ),
        );
      },
      itemBuilder: (context, index) {
        final block = _reorderBuffer[index];
        return Padding(
          key: ValueKey(block.id),
          padding: const EdgeInsets.only(bottom: 14),
          child: ContentBlockTile(
            block: block,
            displayPosition: index + 1,
            dragHandle: ContentBlockDragHandle(index: index),
            isEditing: false,
            displayText: readBlockMarkdown(block),
            onEdit: null,
            draftText: readBlockMarkdown(block),
            hasDraft: false,
            onChanged: (_) {},
            onCancel: () {},
            onSave: (_) {},
            isSaving: false,
          ),
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }
}

class _SectionLoader extends StatelessWidget {
  final String label;

  const _SectionLoader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
      ],
    );
  }
}

class _SectionError extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _SectionError({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.error_outline, color: Colors.redAccent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Colors.redAccent),
          ),
        ),
        if (onRetry != null)
          TextButton(
            onPressed: onRetry,
            child: const Text('Reintentar'),
          ),
      ],
    );
  }
}
