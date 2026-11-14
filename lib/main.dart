import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/services/theme_service.dart';
import 'core/utils/app_logger.dart';
import 'core/services/download_manager.dart';
import 'core/widgets/download_progress_overlay.dart';
import 'core/services/app_update_service.dart';
import 'core/widgets/app_update_overlay.dart';
import 'core/services/fcm_service.dart';
import 'core/widgets/global_keyboard_dismiss.dart';
import 'core/widgets/system_nav_safe_area.dart';
import 'core/widgets/connection_banner.dart';

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  AppLogger.i(
    "Handling a background message: ${message.messageId}",
    tag: "FCM",
  );
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load saved theme preference from local storage
  final savedTheme = await ThemeService.getSavedThemeMode();
  themeNotifier.value = savedTheme;
  await DownloadManager.instance.load();

  // Persist theme changes automatically whenever theme is toggled
  themeNotifier.addListener(() {
    ThemeService.saveThemeMode(themeNotifier.value);
  });

  // Log Flutter framework errors with full details in terminal
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    AppLogger.e(
      "Flutter Framework Error: ${details.exceptionAsString()}",
      error: details.exception,
      stackTrace: details.stack,
      tag: "FLUTTER_ERROR",
    );
  };

  // Catch unhandled asynchronous errors
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.e(
      "Unhandled Async Error: $error",
      error: error,
      stackTrace: stack,
      tag: "ASYNC_ERROR",
    );
    return true;
  };

  AppLogger.i("🚀 Initializing SiteFlow Admin Application...", tag: "INIT");

  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    await FcmService.initialize();
  } catch (e, stack) {
    AppLogger.e(
      "Failed to initialize Firebase",
      error: e,
      stackTrace: stack,
      tag: "FCM",
    );
  }

  AppUpdateService.start();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, ThemeMode currentMode, __) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          navigatorObservers: [AppNavigatorObserver()],
          debugShowCheckedModeBanner: false,
          title: 'SiteFlow - Admin',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: currentMode,
          initialRoute: '/',
          routes: AppRoutes.routes,
          builder: (context, child) => GlobalKeyboardDismiss(
            child: Stack(
              children: [
                // Nothing is drawn under the phone's navigation buttons.
                if (child != null)
                  SystemNavSafeArea(
                    color: Theme.of(context).bottomSheetTheme.backgroundColor ??
                        Theme.of(context).colorScheme.surface,
                    child: child,
                  ),
                DownloadProgressOverlay(
                  onViewDownloads: () =>
                      navigatorKey.currentState?.pushNamed('/downloads'),
                ),
                const AppUpdateOverlay(),
                const ConnectionBanner(),
              ],
            ),
          ),
        );
      },
    );
  }
}
