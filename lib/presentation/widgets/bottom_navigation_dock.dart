import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pages/account/account_page.dart';
import '../pages/calendar/calendar_page.dart';
import '../pages/home/home_page.dart';
import '../pages/notifications/notifications_page.dart';
import '../pages/settings/settings_page.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';

class BottomNavigationDock extends ConsumerWidget {
  const BottomNavigationDock({super.key, this.indexOverride});

  final int? indexOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providerIndex = ref.watch(bottomNavIndexProvider);
    final currentIndex = indexOverride ?? providerIndex;
    final hasNewNotifications = ref.watch(hasNewNotificationsProvider);
    final unsavedGuard = ref.watch(unsavedChangesGuardProvider);
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            theme.colorScheme.surface.withValues(alpha: 0.05),
          ],
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            color: _dockBaseColor(theme),
            border: Border(
              top: BorderSide(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                width: 0.8,
              ),
            ),
            boxShadow: _dockShadows(theme),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildNavItem(
                context: context,
                icon: Icons.home,
                index: 0,
                isSelected: currentIndex == 0,
                onTap: () async {
                  if (!await _canProceed(unsavedGuard, 'volver a Inicio')) {
                    return;
                  }
                  if (!context.mounted) return;
                  if (currentIndex != 0) {
                    ref.read(bottomNavIndexProvider.notifier).state = 0;
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const HomePage()),
                    );
                  } else {}
                },
              ),
              _buildNavItem(
                context: context,
                icon: Icons.calendar_today,
                index: 1,
                isSelected: currentIndex == 1,
                onTap: () async {
                  if (!await _canProceed(unsavedGuard, 'abrir Calendario')) {
                    return;
                  }
                  if (!context.mounted) return;
                  if (currentIndex != 1) {
                    ref.read(bottomNavIndexProvider.notifier).state = 1;
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const CalendarPage()),
                    );
                  } else {}
                },
              ),
              _buildNotificationsItem(
                context: context,
                index: 2,
                isSelected: currentIndex == 2,
                hasNewNotifications: hasNewNotifications,
                onTap: () async {
                  if (!await _canProceed(
                    unsavedGuard,
                    'revisar las notificaciones',
                  )) {
                    return;
                  }
                  if (!context.mounted) return;
                  if (currentIndex != 2) {
                    ref.read(bottomNavIndexProvider.notifier).state = 2;
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NotificationsPage(),
                      ),
                    );
                  }
                },
              ),
              _buildNavItem(
                context: context,
                icon: Icons.person,
                index: 3,
                isSelected: currentIndex == 3,
                onTap: () async {
                  if (!await _canProceed(
                    unsavedGuard,
                    'ir al perfil',
                  )) {
                    return;
                  }
                  if (!context.mounted) return;
                  if (currentIndex != 3) {
                    ref.read(bottomNavIndexProvider.notifier).state = 3;
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const AccountPage()),
                    );
                  } else {}
                },
              ),
              _buildNavItem(
                context: context,
                icon: Icons.settings,
                index: 4,
                isSelected: currentIndex == 4,
                onTap: () async {
                  if (!await _canProceed(
                    unsavedGuard,
                    'abrir Configuración',
                  )) {
                    return;
                  }
                  if (!context.mounted) return;
                  if (currentIndex != 4) {
                    ref.read(bottomNavIndexProvider.notifier).state = 4;
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const SettingsPage()),
                    );
                  } else {}
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required IconData icon,
    required int index,
    required bool isSelected,
    required Future<void> Function() onTap,
  }) {
    return GestureDetector(
      onTap: () {
        // ignore: discarded_futures
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.goldAccent.withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          color: isSelected
              ? AppTheme.goldAccent
              : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
          size: 24,
        ),
      ),
    );
  }

  Widget _buildNotificationsItem({
    required BuildContext context,
    required int index,
    required bool isSelected,
    required bool hasNewNotifications,
    required Future<void> Function() onTap,
  }) {
    return Tooltip(
      message: hasNewNotifications
          ? 'Tienes nuevas notificaciones'
          : 'Notificaciones',
      child: GestureDetector(
        onTap: () {
          // ignore: discarded_futures
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.goldAccent.withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                isSelected ? Icons.notifications : Icons.notifications_none,
                color: isSelected
                    ? AppTheme.goldAccent
                    : Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6),
                size: 24,
              ),
              if (hasNewNotifications)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppTheme.goldAccent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.goldAccent.withValues(alpha: 0.6),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Color _dockBaseColor(ThemeData theme) {
    final baseSurface = theme.colorScheme.surface;
    final opacity = theme.brightness == Brightness.dark ? 0.98 : 0.96;
    return baseSurface.withValues(alpha: opacity);
  }

  List<BoxShadow> _dockShadows(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    if (isDark) {
      return [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.5),
          blurRadius: 26,
          offset: const Offset(0, -4),
        ),
        BoxShadow(
          color: AppTheme.goldAccent.withValues(alpha: 0.18),
          blurRadius: 40,
          offset: const Offset(0, -14),
        ),
      ];
    }

    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.08),
        blurRadius: 18,
        offset: const Offset(0, -4),
      ),
      BoxShadow(
        color: Colors.white.withValues(alpha: 0.5),
        blurRadius: 28,
        offset: const Offset(0, 12),
      ),
    ];
  }

  Future<bool> _canProceed(
    UnsavedChangesGuard? guard,
    String intentDescription,
  ) async {
    if (guard == null) {
      return true;
    }
    return guard(intentDescription);
  }
}
