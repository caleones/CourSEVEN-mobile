import 'package:flutter/material.dart';

class LearningSpaceActionsDrawer extends StatelessWidget {
  final bool isTeacherView;
  final VoidCallback onClose;
  final VoidCallback? onCreateTask;
  final VoidCallback? onCreateLesson;
  final VoidCallback? onCreateGroup;
  final VoidCallback? onEditLearningSpace;
  final VoidCallback? onOrganizeContent;
  final VoidCallback? onAssignWeights;
  final VoidCallback? onEnterMultiSelect;
  final VoidCallback? onViewStudents;
  final VoidCallback? onViewGroups;
  final bool organizeEnabled;
  final bool assignWeightsEnabled;
  final bool multiSelectEnabled;
  final bool isOrganizing;
  final bool isAssigningWeights;
  final bool isMultiSelectActive;
  final bool isSpaceActive;
  final bool isLifecycleBusy;
  final VoidCallback? onToggleSpaceStatus;
  final VoidCallback? onDeleteSpace;

  const LearningSpaceActionsDrawer({
    super.key,
    required this.isTeacherView,
    required this.onClose,
    this.onCreateTask,
    this.onCreateLesson,
    this.onCreateGroup,
    this.onEditLearningSpace,
    this.onOrganizeContent,
    this.onAssignWeights,
    this.onEnterMultiSelect,
    this.onViewStudents,
    this.onViewGroups,
    this.organizeEnabled = true,
    this.assignWeightsEnabled = true,
    this.multiSelectEnabled = true,
    this.isOrganizing = false,
    this.isAssigningWeights = false,
    this.isMultiSelectActive = false,
    this.isSpaceActive = true,
    this.isLifecycleBusy = false,
    this.onToggleSpaceStatus,
    this.onDeleteSpace,
    Future<void> Function()? onToggleSpaceActive,
  });

  @override
  Widget build(BuildContext context) {
    final actions = _buildActions(context);
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            physics: const BouncingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.view_week_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Herramientas',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: onClose,
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Cerrar',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Selecciona una acción para mantener organizado este espacio.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.7),
                        ),
                  ),
                  const SizedBox(height: 24),
                  if (actions.isEmpty)
                    const _DrawerActionTile(
                      action: _DrawerAction(
                        icon: Icons.lock_rounded,
                        title: 'Sin acciones disponibles',
                        enabled: false,
                      ),
                    )
                  else
                    ...actions.map(
                      (action) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _DrawerActionTile(action: action),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<_DrawerAction> _buildActions(BuildContext context) {
    if (!isTeacherView) {
      final actions = <_DrawerAction>[];
      if (onViewStudents != null) {
        actions.add(
          _DrawerAction(
            icon: Icons.people_alt_rounded,
            title: 'Ver mis compañeros',
            onTap: onViewStudents,
          ),
        );
      }
      if (onViewGroups != null) {
        actions.add(
          _DrawerAction(
            icon: Icons.groups_rounded,
            title: 'Ver grupos del espacio',
            onTap: onViewGroups,
          ),
        );
      }
      return actions;
    }

    return [
      _DrawerAction(
        icon: Icons.assignment_add,
        title: 'Crear tarea',
        onTap: onCreateTask,
        enabled: onCreateTask != null,
      ),
      _DrawerAction(
        icon: Icons.menu_book_rounded,
        title: 'Crear lección',
        onTap: onCreateLesson,
        enabled: onCreateLesson != null,
      ),
      _DrawerAction(
        icon: Icons.groups_rounded,
        title: 'Crear grupo',
        onTap: onCreateGroup,
        enabled: onCreateGroup != null,
      ),
      _DrawerAction(
        icon: Icons.edit_note_rounded,
        title: 'Editar espacio',
        onTap: onEditLearningSpace,
        enabled: onEditLearningSpace != null,
      ),
      _DrawerAction(
        icon: Icons.drag_indicator,
        title: 'Organizar espacio',
        onTap: organizeEnabled && !isOrganizing ? onOrganizeContent : null,
        enabled: organizeEnabled && !isOrganizing,
      ),
      _DrawerAction(
        icon: Icons.scale_rounded,
        title: 'Asignar ponderaciones',
        onTap: assignWeightsEnabled && !isAssigningWeights
            ? onAssignWeights
            : null,
        enabled: assignWeightsEnabled && !isAssigningWeights,
      ),
      _DrawerAction(
        icon: Icons.people_alt_rounded,
        title: 'Ver estudiantes',
        onTap: onViewStudents,
        enabled: onViewStudents != null,
      ),
      _DrawerAction(
        icon: Icons.group_work_outlined,
        title: 'Ver grupos',
        onTap: onViewGroups,
        enabled: onViewGroups != null,
      ),
      _DrawerAction(
        icon: isSpaceActive
            ? Icons.pause_circle_outline
            : Icons.play_circle_fill_outlined,
        title: isSpaceActive ? 'Suspender espacio' : 'Reactivar espacio',
        onTap: (!isLifecycleBusy && onToggleSpaceStatus != null)
            ? onToggleSpaceStatus
            : null,
        enabled: !isLifecycleBusy && onToggleSpaceStatus != null,
      ),
    ];
  }
}

class _DrawerActionTile extends StatelessWidget {
  final _DrawerAction action;

  const _DrawerActionTile({required this.action});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isEnabled = action.enabled;
    final accentColor = colorScheme.primary;
    final tileColor = isEnabled
        ? accentColor.withValues(alpha: 0.08)
        : colorScheme.onSurface.withValues(alpha: 0.05);
    final iconColor =
        isEnabled ? accentColor : colorScheme.onSurface.withValues(alpha: 0.35);
    final titleColor = isEnabled
        ? colorScheme.onSurface
        : colorScheme.onSurface.withValues(alpha: 0.45);
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      tileColor: tileColor,
      enabled: isEnabled,
      leading: CircleAvatar(
        backgroundColor: iconColor.withValues(alpha: 0.15),
        child: Icon(action.icon, color: iconColor),
      ),
      title: Text(
        action.title,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.w600, color: titleColor),
      ),
      onTap: action.enabled
          ? () {
              action.onTap?.call();
            }
          : null,
    );
  }
}

class _DrawerAction {
  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final bool enabled;

  const _DrawerAction({
    required this.icon,
    required this.title,
    this.onTap,
    this.enabled = true,
  });
}
