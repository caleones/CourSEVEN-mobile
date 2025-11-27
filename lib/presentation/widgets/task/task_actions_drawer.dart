import 'package:flutter/material.dart';

class TaskActionsDrawer extends StatelessWidget {
  final bool isTeacherView;
  final VoidCallback onClose;
  final VoidCallback? onCreateTextBlock;
  final VoidCallback? onEditTask;
  final VoidCallback? onOrganizeBlocks;
  final VoidCallback? onViewStudents;
  final VoidCallback? onViewSubmissions;
  final VoidCallback? onToggleTaskStatus;
  final VoidCallback? onDeleteTask;
  final bool canOrganize;
  final bool isOrganizing;
  final bool isTaskActive;
  final bool isLifecycleBusy;

  const TaskActionsDrawer({
    super.key,
    required this.isTeacherView,
    required this.onClose,
    this.onCreateTextBlock,
    this.onEditTask,
    this.onOrganizeBlocks,
    this.onViewStudents,
    this.onViewSubmissions,
    this.onToggleTaskStatus,
    this.onDeleteTask,
    this.canOrganize = true,
    this.isOrganizing = false,
    this.isTaskActive = true,
    this.isLifecycleBusy = false,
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
                        Icons.assignment_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Herramientas',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        onPressed: onClose,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Gestiona el contenido y ciclo de vida de esta tarea.',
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
    if (!isTeacherView) return const [];

    return [
      _DrawerAction(
        icon: Icons.text_fields_rounded,
        title: 'Crear bloque de texto',
        onTap: onCreateTextBlock,
        enabled: onCreateTextBlock != null,
      ),
      _DrawerAction(
        icon: Icons.edit_note_rounded,
        title: 'Editar tarea',
        onTap: onEditTask,
        enabled: onEditTask != null,
      ),
      _DrawerAction(
        icon: Icons.drag_indicator,
        title: 'Organizar tarea',
        onTap: canOrganize && !isOrganizing ? onOrganizeBlocks : null,
        enabled: canOrganize && !isOrganizing,
      ),
      _DrawerAction(
        icon: Icons.people_alt_rounded,
        title: 'Ver estudiantes',
        onTap: onViewStudents,
        enabled: onViewStudents != null,
      ),
      _DrawerAction(
        icon: Icons.fact_check_rounded,
        title: 'Ver entregas',
        onTap: onViewSubmissions,
        enabled: onViewSubmissions != null,
      ),
      _DrawerAction(
        icon: isTaskActive
            ? Icons.pause_circle_outline
            : Icons.play_circle_fill_outlined,
        title: isTaskActive ? 'Suspender tarea' : 'Reactivar tarea',
        onTap: (!isLifecycleBusy && onToggleTaskStatus != null)
            ? onToggleTaskStatus
            : null,
        enabled: !isLifecycleBusy && onToggleTaskStatus != null,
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

