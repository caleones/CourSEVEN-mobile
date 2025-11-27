import 'package:flutter/material.dart';

class AppDrawerAction {
  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final bool enabled;
  final Color? accentColor;

  const AppDrawerAction({
    required this.icon,
    required this.title,
    this.onTap,
    this.enabled = true,
    this.accentColor,
  });
}

class AppActionsDrawer extends StatelessWidget {
  const AppActionsDrawer({
    super.key,
    required this.onClose,
    required this.description,
    required this.actions,
    this.headerIcon = Icons.dashboard_customize_rounded,
    this.title = 'Herramientas',
    this.emptyTitle = 'Sin acciones disponibles',
  });

  final VoidCallback onClose;
  final String description;
  final List<AppDrawerAction> actions;

  final IconData headerIcon;
  final String title;
  final String emptyTitle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final resolvedActions = actions;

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
                      Icon(headerIcon, color: colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        title,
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
                    description,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                  ),
                  const SizedBox(height: 24),

                  if (resolvedActions.isEmpty)
                    _DrawerActionTile(
                      action: AppDrawerAction(
                        icon: Icons.lock_rounded,
                        title: emptyTitle,
                        enabled: false,
                      ),
                    )
                  else
                    ...resolvedActions.map(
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
}

class _DrawerActionTile extends StatelessWidget {
  const _DrawerActionTile({required this.action});

  final AppDrawerAction action;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isEnabled = action.enabled;
    final accentColor = action.accentColor ?? colorScheme.primary;

    final tileColor = isEnabled
        ? accentColor.withValues(alpha: 0.08)
        : colorScheme.onSurface.withValues(alpha: 0.05);

    final iconColor = isEnabled
        ? accentColor
        : colorScheme.onSurface.withValues(alpha: 0.35);

    final titleColor = isEnabled
        ? colorScheme.onSurface
        : colorScheme.onSurface.withValues(alpha: 0.45);

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      tileColor: tileColor,
      enabled: isEnabled,
      leading: CircleAvatar(
        backgroundColor: iconColor.withValues(alpha: 0.18),
        child: Icon(action.icon, color: iconColor),
      ),
      title: Text(
        action.title,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.w600, color: titleColor),
      ),
      onTap: isEnabled ? action.onTap : null,
    );
  }
}
