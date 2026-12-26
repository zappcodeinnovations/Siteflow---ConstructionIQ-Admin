import 'package:euroside_admin/core/services/app_icon_service.dart';
import 'package:euroside_admin/core/services/fcm_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('flutter_dynamic_icon_plus');
  String? nativeIcon;
  late List<Map<Object?, Object?>> setCalls;

  setUp(() {
    nativeIcon = null;
    setCalls = [];
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'supportsAlternateIcons':
              return true;
            case 'getAlternateIconName':
              return nativeIcon;
            case 'setAlternateIconName':
              final args = call.arguments as Map<Object?, Object?>;
              setCalls.add(args);
              nativeIcon = args['iconName'] as String?;
          }
          return null;
        });
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<void> sync(String body, {int status = 200}) => http.runWithClient(
    () => AppIconService.syncNow(force: true),
    () => MockClient((_) async => http.Response(body, status)),
  );

  group('iOS icon', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    for (final icon in ['halloween', 'christmas', 'new_year']) {
      test('switches to $icon with the system alert, only once', () async {
        await sync('{"active_icon":"$icon"}');
        await sync('{"active_icon":"$icon"}');

        expect(setCalls, hasLength(1));
        expect(setCalls.single['iconName'], icon);
        expect(setCalls.single['isSilent'], false);
      });
    }

    test('default passes a null icon name', () async {
      nativeIcon = 'christmas';
      await sync('{"active_icon":"default"}');

      expect(setCalls, hasLength(1));
      expect(setCalls.single['iconName'], isNull);
    });

    test('an unknown value is treated as default', () async {
      nativeIcon = 'christmas';
      await sync('{"active_icon":"easter"}');

      expect(setCalls, hasLength(1));
      expect(setCalls.single['iconName'], isNull);
    });

    test('a null native name means default, whatever was cached', () async {
      SharedPreferences.setMockInitialValues({
        'applied_app_icon_key': 'christmas',
      });
      await sync('{"active_icon":"christmas"}');

      expect(setCalls, hasLength(1));
    });

    test('no change when default is wanted and already showing', () async {
      SharedPreferences.setMockInitialValues({
        'applied_app_icon_key': 'christmas',
      });
      await sync('{"active_icon":"default"}');

      expect(setCalls, isEmpty);
    });

    test('API failures keep the current icon', () async {
      nativeIcon = 'christmas';
      await sync('oops', status: 500);
      await sync('not json');
      await http.runWithClient(
        () => AppIconService.syncNow(force: true),
        () => MockClient((_) async => throw http.ClientException('offline')),
      );

      expect(setCalls, isEmpty);
    });
  });

  group('Android icon', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);

    test('stays silent', () async {
      await sync('{"active_icon":"christmas"}');

      expect(setCalls.single['isSilent'], true);
    });

    test('still falls back to the cached icon', () async {
      SharedPreferences.setMockInitialValues({
        'applied_app_icon_key': 'christmas',
      });
      await sync('{"active_icon":"christmas"}');

      expect(setCalls, isEmpty);
    });
  });

  group('initial push message', () {
    Future<RemoteMessage?> never() =>
        Future.any(const <Future<RemoteMessage?>>[]);

    testWidgets('iOS gives up after 3 seconds', (tester) async {
      var done = false;
      RemoteMessage? result;
      FcmService.awaitInitialMessage(never()).then((value) {
        result = value;
        done = true;
      });

      await tester.pump(const Duration(milliseconds: 2900));
      expect(done, isFalse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(done, isTrue);
      expect(result, isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('iOS still returns the tapped message', (tester) async {
      const message = RemoteMessage(data: {'module': 'leave'});
      final result = await FcmService.awaitInitialMessage(
        Future.value(message),
      );
      expect(result, same(message));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('Android has no timeout', (tester) async {
      var done = false;
      FcmService.awaitInitialMessage(never()).then((_) => done = true);
      await tester.pump(const Duration(seconds: 10));
      expect(done, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });
}
