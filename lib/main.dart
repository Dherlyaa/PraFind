import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'core/utils/app_logger.dart';
import 'features/auth/presentation/pages/login_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    AppLogger.error(
      'FlutterError',
      details.exceptionAsString(),
      error: details.exception,
      stackTrace: details.stack,
    );
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppLogger.error(
      'PlatformError',
      'Unhandled platform exception',
      error: error,
      stackTrace: stack,
    );
    return true;
  };

  unawaited(PraFindThemeController.load());
  AppLogger.info('App', 'PraditaFind started');

  runApp(const ProviderScope(child: PraditaFindApp()));
}

class PraditaFindApp extends StatelessWidget {
  const PraditaFindApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: PraFindThemeController.mode,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: 'PraFind',
          debugShowCheckedModeBanner: false,
          theme: PraFindTheme.light,
          darkTheme: PraFindTheme.dark,
          themeMode: themeMode,
          home: const LoginPage(),
        );
      },
    );
  }
}
