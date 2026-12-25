import 'dart:convert';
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
import 'core/services/app_icon_service.dart';
import 'core/widgets/app_update_overlay.dart';
import 'core/services/fcm_service.dart';
import 'core/widgets/global_keyboard_dismiss.dart';
import 'core/widgets/system_nav_safe_area.dart';
import 'core/widgets/connection_banner.dart';
import 'core/network/api_client.dart';
import 'core/network/api_endpoints.dart';
import 'modules/projects/project_controller.dart';
import 'modules/projects/project_details_screen.dart';
import 'models/job_sheet_model.dart';
import 'modules/drawer_pages/job_sheet_details_screen.dart';
import 'modules/drawer_pages/absence_management_screen.dart';

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  AppLogger.i(
    "Handling a background message: ${message.messageId}",
    tag: "FCM",
  );
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

/// The notification being opened, so the same one (a foreground banner "Open"
/// plus the system tap) is not handled twice in a row.
String? _lastHandledNotification;
DateTime? _lastHandledAt;

void _showNotificationMessage(String message) {
  final context = navigatorKey.currentContext;
  if (context == null) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );
}

/// Opens the exact job sheet / daily diary a notification is about. The
/// server decides again whether this user may see it (project relation and
/// module permission), so a revoked permission or a deleted sheet shows a
/// message here instead of any record data.
Future<bool> _openSheetFromNotification(
  String routeName,
  String recordId,
) async {
  final id = int.tryParse(recordId);
  if (id == null) return false;
  final source = routeName == 'job_sheet_detail' ? 'job_sheet' : 'user_form';
  try {
    final response = await ApiClient.get(
      '${ApiEndpoints.baseUrl}/job-sheets/$source/$id/',
    );
    if (response.statusCode == 403) {
      _showNotificationMessage("You don't have access to this job sheet.");
      return true;
    }
    if (response.statusCode == 404) {
      _showNotificationMessage(
        'This job sheet is no longer available.',
      );
      return true;
    }
    final body = jsonDecode(response.body);
    if (response.statusCode != 200 ||
        body is! Map ||
        body['data'] is! Map) {
      return false;
    }
    final sheet = JobSheet.fromJson(
      (body['data'] as Map).cast<String, dynamic>(),
    );
    navigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => JobSheetDetailsScreen(jobSheet: sheet)),
    );
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _handleNotificationNavigation(Map<String, dynamic> data) async {
  final navigator = navigatorKey.currentState;
  if (navigator == null) return;

  final key =
      '${data['notification_id'] ?? ''}|${data['route_name'] ?? ''}|${data['record_id'] ?? data['reference_id'] ?? ''}';
  final now = DateTime.now();
  if (_lastHandledNotification == key &&
      _lastHandledAt != null &&
      now.difference(_lastHandledAt!) < const Duration(seconds: 3)) {
    return;
  }
  _lastHandledNotification = key;
  _lastHandledAt = now;

  final module = (data['module'] ?? '').toString().toLowerCase();
  final routeName = (data['route_name'] ?? '').toString().toLowerCase();
  final projectId = int.tryParse((data['project_id'] ?? '').toString());
  final recordId = (data['record_id'] ?? data['reference_id'] ?? '').toString();
  if ((routeName == 'job_sheet_detail' || routeName == 'form_submission_detail') &&
      recordId.isNotEmpty) {
    if (await _openSheetFromNotification(routeName, recordId)) return;
  }

  // Leave: open that exact request (the server list is already limited to
  // what this user may see, so an unavailable one just shows a message).
  if (module == 'leave' && recordId.isNotEmpty) {
    final absenceId = int.tryParse(recordId);
    if (absenceId != null) {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => PermissionGate(
            menuKey: 'absence_management',
            child: AbsenceManagementScreen(focusAbsenceId: absenceId),
          ),
        ),
      );
      return;
    }
  }

  final projectTab = switch (module) {
    'snag' => 'Snags',
    'inspection' => 'Inspections',
    'drawing' => 'Drawings',
    _ => null,
  };

  if (projectId != null && projectTab != null) {
    final project = await ProjectController().fetchProjectDetails(projectId);
    if (project != null && navigatorKey.currentState != null) {
      navigatorKey.currentState!.push(
        MaterialPageRoute(
          builder: (_) => ProjectDetailsScreen(
            project: project,
            initialTab: projectTab,
            focusRecordId: int.tryParse(recordId),
          ),
        ),
      );
      return;
    }
  }

  final route = switch (routeName.isNotEmpty ? routeName : module) {
    'tasks' || 'task' => '/tasks',
    'absence_management' || 'leave' => '/absenceManagement',
    'manager_attendance' || 'attendance' => '/managerAttendance',
    'compliance_dashboard' || 'escalation' => '/complianceDashboard',
    'submission_detail' || 'qa' || 'form' => '/dailyReports',
    _ => '/home',
  };
  navigator.pushNamed(route);
}

void _showForegroundNotification(RemoteMessage message) {
  final context = navigatorKey.currentContext;
  if (context == null) return;
  final title =
      message.notification?.title ?? message.data['title']?.toString();
  final body = message.notification?.body ?? message.data['body']?.toString();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        [
          title,
          body,
        ].where((value) => value != null && value.isNotEmpty).join('\n'),
      ),
      action: SnackBarAction(
        label: 'Open',
        onPressed: () => _handleNotificationNavigation(message.data),
      ),
    ),
  );
}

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
    await FcmService.initialize(
      onNotificationTap: _handleNotificationNavigation,
      onForegroundMessage: _showForegroundNotification,
    );
    FcmService.setupTokenRefreshListener((token) async {
      try {
        await ApiClient.post(
          ApiEndpoints.baseUrl + ApiEndpoints.pushToken,
          body: {'fcm_token': token},
        );
      } catch (error, stack) {
        AppLogger.e(
          'Unable to sync refreshed FCM token',
          error: error,
          stackTrace: stack,
          tag: 'FCM',
        );
      }
    });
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
  WidgetsBinding.instance.addPostFrameCallback((_) {
    AppIconService.init();
    Future<void>.delayed(
      const Duration(milliseconds: 900),
      FcmService.processPendingNotification,
    );
  });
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
                    color:
                        Theme.of(context).bottomSheetTheme.backgroundColor ??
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
