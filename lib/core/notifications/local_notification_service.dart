import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

// import 'notification_ids.dart'; // only needed for commented-out test helpers

/// Thin wrapper around [FlutterLocalNotificationsPlugin].
///
/// Web is a no-op: OS local notifications are not used for Flutter Web.
class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool get isInitialized => _initialized;
  void Function(String? payload)? onNotificationTap;

  static const String waterChannelId = 'water_supply_reminders_v2';
  static const String waterChannelName = 'Water supply reminders';
  static const String waterChannelDescription =
      'Reminders for your NeighborHub water-supply sector schedule';

  static const String communityChannelId = 'community_updates_v1';
  static const String communityChannelName = 'Community updates';

  /// Android raw resource name (no extension) for the custom bell.
  static const String androidBellSound = 'water_supply_bell';

  /// iOS bundled sound file name.
  static const String iosBellSound = 'water_supply_bell.wav';

  Future<void> initialize({void Function(String? payload)? onTap}) async {
    if (kIsWeb) return;
    onNotificationTap = onTap;
    if (_initialized) return;

    tzdata.initializeTimeZones();
    await _configureLocalTimezone();

    const android = AndroidInitializationSettings('ic_water_notification');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(
        android: android,
        iOS: darwin,
        macOS: darwin,
      ),
      onDidReceiveNotificationResponse: (response) {
        onNotificationTap?.call(response.payload);
      },
    );

    await _ensureAndroidChannels();
    _initialized = true;

    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      onNotificationTap?.call(launch!.notificationResponse?.payload);
    }
  }

  Future<void> _configureLocalTimezone() async {
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      // Prefer Pakistan Standard Time for NeighborHub when the device reports
      // a Karachi-equivalent zone; otherwise use the device zone.
      final locationName = name.contains('Karachi') || name.contains('Pakistan')
          ? 'Asia/Karachi'
          : name;
      tz.setLocalLocation(tz.getLocation(locationName));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
    }
  }

  Future<void> _ensureAndroidChannels() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;

    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        waterChannelId,
        waterChannelName,
        description: waterChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(androidBellSound),
      ),
    );
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        communityChannelId,
        communityChannelName,
        description: 'General NeighborHub community notices',
        importance: Importance.defaultImportance,
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(androidBellSound),
      ),
    );
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return false;

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final granted = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return false;
  }

  Future<bool> areNotificationsEnabled() async {
    if (kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.areNotificationsEnabled() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return (await ios?.checkPermissions())?.isEnabled ?? false;
  }

  NotificationDetails get _waterDetails => const NotificationDetails(
    android: AndroidNotificationDetails(
      waterChannelId,
      waterChannelName,
      channelDescription: waterChannelDescription,
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      sound: RawResourceAndroidNotificationSound(androidBellSound),
      icon: 'ic_water_notification',
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: iosBellSound,
    ),
  );

  Future<void> showWaterTestReminder() async {
    if (kIsWeb || !_initialized) {
      throw StateError('Local notifications are not ready');
    }
    // Reserved ID outside the planned water reminders. This is local only and
    // does not replace the user's next real reminder.
    await _plugin.show(
      799999,
      'NeighborHub: test reminder',
      'Water supply notifications are enabled on this device.',
      _waterDetails,
    );
  }

  Future<void> cancel(int id) async {
    if (kIsWeb || !_initialized) return;
    await _plugin.cancel(id);
  }

  Future<List<PendingNotificationRequest>> pendingReminders() async {
    if (kIsWeb || !_initialized) return [];
    return _plugin.pendingNotificationRequests();
  }

  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    String? payload,
    AndroidScheduleMode androidScheduleMode =
        AndroidScheduleMode.inexactAllowWhileIdle,
  }) async {
    if (kIsWeb || !_initialized) return;
    if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      _waterDetails,
      androidScheduleMode: androidScheduleMode,
      payload: payload,
    );
  }

  // --- Temporary QA helpers (commented out after successful bell test) ---
  // static const int testNotificationId = 999001;
  //
  // Future<void> scheduleTestNotification({
  //   Duration delay = const Duration(seconds: 5),
  //   String? blockLabel,
  // }) async {
  //   if (kIsWeb || !_initialized) return;
  //   await cancel(testNotificationId);
  //   final when = tz.TZDateTime.now(tz.local).add(delay);
  //   final sector = (blockLabel == null || blockLabel.isEmpty)
  //       ? 'your sector'
  //       : blockLabel;
  //   await zonedSchedule(
  //     id: testNotificationId,
  //     title: 'NeighborHub — Test notification',
  //     body:
  //         'Bell sound test for $sector. If you hear this, water reminders are working.',
  //     when: when,
  //     payload: NotificationIds.payload(kind: 'test'),
  //     androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
  //   );
  // }
  //
  // Future<void> cancelTestNotification() async {
  //   await cancel(testNotificationId);
  // }

  tz.TZDateTime atLocalDateTime({
    required DateTime date,
    required int hour,
    required int minute,
  }) {
    return tz.TZDateTime(
      tz.local,
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
  }
}
