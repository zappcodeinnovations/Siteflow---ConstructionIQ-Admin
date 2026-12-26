import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dynamic_icon_plus/flutter_dynamic_icon_plus.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_endpoints.dart';

/// Remote seasonal app icon switcher backed by `GET /api/app_icons`.
///
/// Expected response:
/// ```json
/// { "active_icon": "halloween" }
/// ```
/// Allowed values: `default`, `halloween`, `christmas`, `new_year`.
///
/// - On **Android**, `FlutterDynamicIconPlusService` automatically defers the
///   alias switch until the user leaves/closes the app, so calling
///   `setAlternateIconName` immediately arms the service safely even in
///   release builds.
/// - On **iOS**, changes are applied immediately and iOS shows its own "You
///   have changed the icon" alert. The plugin's silent mode is not used: it
///   relies on a private Apple API and its Future never completes. The change
///   is skipped when the icon is already showing, so the alert is not repeated.
class AppIconService with WidgetsBindingObserver {
  AppIconService._();

  static final AppIconService _instance = AppIconService._();

  static const String defaultIcon = 'default';
  static const Set<String> _allowedIcons = {
    'default',
    'halloween',
    'christmas',
    'new_year',
  };

  static const String _prefsPendingKey = 'pending_app_icon_key';
  static const String _prefsAppliedKey = 'applied_app_icon_key';
  static const Duration _resumeCooldown = Duration(minutes: 15);
  static const Duration _requestTimeout = Duration(seconds: 10);

  static bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;
  static bool get _isAndroid =>
      defaultTargetPlatform == TargetPlatform.android;

  bool _started = false;
  bool _checking = false;
  DateTime? _lastCheckAt;
  String? _pendingIconKey;

  /// Call once after the first frame (e.g. from `main.dart`).
  static Future<void> init() => _instance._start();

  /// Manually trigger a sync with `GET /api/app_icons`.
  static Future<void> syncNow({bool force = false}) =>
      _instance._checkRemoteIcon(force: force);

  Future<void> _start() async {
    if (_started) return;
    _started = true;

    WidgetsBinding.instance.addObserver(this);

    try {
      final prefs = await SharedPreferences.getInstance();
      _pendingIconKey = prefs.getString(_prefsPendingKey);
    } catch (_) {}

    unawaited(_checkRemoteIcon(force: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkRemoteIcon());
    } else if (state == AppLifecycleState.paused && _isAndroid) {
      unawaited(_applyPendingAndroidIcon());
    }
  }

  Future<void> _checkRemoteIcon({bool force = false}) async {
    if (_checking) return;
    if (!force &&
        _lastCheckAt != null &&
        DateTime.now().difference(_lastCheckAt!) < _resumeCooldown) {
      return;
    }

    _checking = true;
    _lastCheckAt = DateTime.now();

    try {
      final uri = Uri.parse(ApiEndpoints.baseUrl + ApiEndpoints.appIcons);
      debugPrint('[AppIconService] GET $uri');
      final response = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_requestTimeout);
      debugPrint(
        '[AppIconService] status=${response.statusCode} body=${response.body}',
      );
      if (response.statusCode != 200) return;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return;

      final rawIcon =
          (decoded['active_icon'] ?? '').toString().trim().toLowerCase();
      final targetIcon =
          _allowedIcons.contains(rawIcon) ? rawIcon : defaultIcon;
      debugPrint(
        '[AppIconService] active_icon="$rawIcon" -> target="$targetIcon"',
      );

      await _queueOrApplyIcon(targetIcon);
    } catch (e) {
      debugPrint('[AppIconService] sync failed: $e');
    } finally {
      _checking = false;
    }
  }

  Future<void> _queueOrApplyIcon(String targetIcon) async {
    try {
      final supported = await FlutterDynamicIconPlus.supportsAlternateIcons;
      if (!supported) return;

      final prefs = await SharedPreferences.getInstance();
      final currentIcon = await _readCurrentIcon(prefs);

      if (currentIcon == targetIcon) {
        _pendingIconKey = null;
        await prefs.remove(_prefsPendingKey);
        return;
      }

      if (_isAndroid || _isIOS) {
        // On Android, FlutterDynamicIconPlusService automatically defers
        // the alias switch until the user closes/leaves the app, so calling
        // setAlternateIconName right away ensures the service is armed in
        // release builds before Android throttles background callbacks.
        await _applyIcon(targetIcon, prefs);
      }
    } catch (e) {
      debugPrint('[AppIconService] queue/apply failed: $e');
    }
  }

  Future<void> _applyPendingAndroidIcon() async {
    final pending = _pendingIconKey;
    if (pending == null || pending.isEmpty) return;

    try {
      final supported = await FlutterDynamicIconPlus.supportsAlternateIcons;
      if (!supported) return;

      final prefs = await SharedPreferences.getInstance();
      final currentIcon = await _readCurrentIcon(prefs);
      if (currentIcon == pending) {
        _pendingIconKey = null;
        await prefs.remove(_prefsPendingKey);
        return;
      }

      await _applyIcon(pending, prefs);
    } catch (e) {
      debugPrint('[AppIconService] Android background switch failed: $e');
    }
  }

  Future<String> _readCurrentIcon(SharedPreferences prefs) async {
    // On iOS the system is the only source of truth: null means the default
    // icon is showing, and a cached value could be stale.
    if (_isIOS) {
      return await FlutterDynamicIconPlus.alternateIconName ?? defaultIcon;
    }

    try {
      final name = await FlutterDynamicIconPlus.alternateIconName;
      if (name != null && name.isNotEmpty) {
        final normalized = name.startsWith('.') ? name.substring(1) : name;
        if (_allowedIcons.contains(normalized)) return normalized;
        if (normalized.toUpperCase() == 'DEFAULT') return defaultIcon;
      }
    } catch (_) {}

    return prefs.getString(_prefsAppliedKey) ?? defaultIcon;
  }

  Future<void> _applyIcon(String targetIcon, SharedPreferences prefs) async {
    final iconName = targetIcon == defaultIcon ? null : targetIcon;
    await FlutterDynamicIconPlus.setAlternateIconName(
      iconName: iconName,
      isSilent: !_isIOS,
      blacklistBrands: const [],
      blacklistManufactures: const [],
      blacklistModels: const [],
    );

    _pendingIconKey = null;
    await prefs.setString(_prefsAppliedKey, targetIcon);
    await prefs.remove(_prefsPendingKey);
    debugPrint('[AppIconService] switched icon to: $targetIcon');
  }
}
