// ignore_for_file: empty_catches

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'core/config/app_routes.dart';
import 'presentation/theme/app_theme.dart';
import 'presentation/pages/auth/auth_gate.dart';
import 'presentation/providers/theme/theme_provider.dart';
import 'presentation/widgets/common/starry_background.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'core/utils/navigation_observer.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    if (kDebugMode) {
      print('Error loading .env: $e');
    }
  }

  try {
    await initializeDateFormatting('es');
    Intl.defaultLocale = 'es';
  } catch (e) {}
  runApp(const ProviderScope(child: CourSEVENApp()));
}

class CourSEVENApp extends ConsumerWidget {
  const CourSEVENApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDarkMode = ref.watch(themeNotifierProvider);
    return GetMaterialApp(
      title: 'CourSEVEN',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      localizationsDelegates: const [
        ...GlobalMaterialLocalizations.delegates,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es'),
        Locale('en'),
      ],
      home: const AuthGate(),
      getPages: AppRoutes.routes,
      navigatorObservers: [routeObserver],
      builder: (context, child) {
        return StarryBackground(
          isDarkMode: isDarkMode,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
