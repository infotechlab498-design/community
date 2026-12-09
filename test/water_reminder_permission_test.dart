import 'package:community/core/notifications/water_reminder_permission.dart';
import 'package:community/core/preferences/water_notification_prefs.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.neighborhub1.app/water_reminders');

  void status({
    required bool runtimePermissionAvailable,
    bool showRationale = false,
    bool enabled = false,
  }) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'status');
          return {
            'enabled': enabled,
            'runtimePermissionAvailable': runtimePermissionAvailable,
            'showRationale': showRationale,
          };
        });
  }

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('Android 12 and below never request POST_NOTIFICATIONS', () async {
    status(runtimePermissionAvailable: false);
    final permission = WaterReminderPermission();
    expect(await permission.state(), WaterReminderPermissionState.settings);
    expect(await permission.request(), false);
  });

  test('Android 13+ can prompt first, or retry when Android says to show rationale', () async {
    status(runtimePermissionAvailable: true);
    final prefs = WaterNotificationPrefs();
    final permission = WaterReminderPermission(prefs: prefs);
    expect(await permission.state(), WaterReminderPermissionState.request);
    await prefs.setPermissionPrompted(true);
    expect(await permission.state(), WaterReminderPermissionState.settings);
    status(runtimePermissionAvailable: true, showRationale: true);
    expect(await permission.state(), WaterReminderPermissionState.request);
    status(runtimePermissionAvailable: true, enabled: true);
    expect(await permission.state(), WaterReminderPermissionState.enabled);
  });

  test('automatic explanation is consumed once across app sessions', () async {
    final permission = WaterReminderPermission();
    expect(await permission.consumeFirstDefaultExplanation(), isTrue);
    expect(
      await WaterReminderPermission().consumeFirstDefaultExplanation(),
      isFalse,
    );
  });
}
