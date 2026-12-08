import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../data/repositories/device_notifications_repository.dart';
import '../preferences/water_notification_prefs.dart';
import '../services/device_identity_service.dart';
import 'local_notification_service.dart';
import 'notification_ids.dart';
import 'water_supply_notification_scheduler.dart';

/// App-wide entry for local notification bootstrap and tap routing.
class NotificationBootstrap {
  NotificationBootstrap._();
  static final NotificationBootstrap instance = NotificationBootstrap._();

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final WaterSupplyNotificationScheduler scheduler =
      WaterSupplyNotificationScheduler();
  final WaterNotificationPrefs prefs = WaterNotificationPrefs();
  final DeviceNotificationsRepository _deviceNotifications =
      DeviceNotificationsRepository();
  final DeviceIdentityService _deviceIdentity = DeviceIdentityService();

  bool _ready = false;
  int? _pendingWaterTab;
  String? _pendingBlockId;

  Future<void> initialize() async {
    if (kIsWeb) {
      // Skip push-token registration on web — production CORS blocks it and
      // local FCM is unused in the browser today.
      _ready = true;
      return;
    }

    // Native work runs after the first frame. Each step is bounded so a slow
    // server or a plugin that never returns cannot freeze launch.
    try {
      await _registerDeviceQuietly().timeout(const Duration(seconds: 12));
    } catch (_) {}

    try {
      await LocalNotificationService.instance
          .initialize(onTap: _handleTapPayload)
          .timeout(const Duration(seconds: 8));
    } catch (_) {}

    _ready = LocalNotificationService.instance.isInitialized;
    if (!_ready) return;

    try {
      await scheduler.refresh().timeout(const Duration(seconds: 20));
    } catch (_) {}
  }

  Future<void> onAppResumed() async {
    if (kIsWeb) return;
    await _registerDeviceQuietly();
    if (!_ready) return;
    await scheduler.refresh();
  }

  Future<void> _registerDeviceQuietly() async {
    try {
      final blockId = await prefs.getDefaultBlockId();
      await _deviceNotifications.registerPushToken(
        fcmToken: null, // FCM wired when Firebase credentials exist.
        platform: _deviceIdentity.platformLabel,
        preferredBlockId: blockId,
      );
    } catch (_) {
      // Offline / API unavailable — ignore; retry on next resume.
    }
  }

  void _handleTapPayload(String? payload) {
    final map = NotificationIds.parsePayload(payload);
    if (map == null) return;
    if (map['route'] != NotificationIds.payloadWaterSupply) return;

    _pendingWaterTab = 2;
    _pendingBlockId = map['blockId'] as String?;
    _tryNavigate();
  }

  /// Called when [MainShellScreen] mounts so cold-start taps can land.
  void bindShellReady(void Function(int tab, {String? blockId}) switchTab) {
    _shellSwitcher = switchTab;
    _tryNavigate();
  }

  void Function(int tab, {String? blockId})? _shellSwitcher;

  void _tryNavigate() {
    final tab = _pendingWaterTab;
    if (tab == null || _shellSwitcher == null) return;
    final blockId = _pendingBlockId;
    _pendingWaterTab = null;
    _pendingBlockId = null;
    _shellSwitcher!(tab, blockId: blockId);
  }
}
