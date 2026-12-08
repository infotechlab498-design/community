import 'dart:async';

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

  Future<void>? _initializing;
  Future<bool>? _permissionRequest;

  Future<void> initialize() async {
    if (kIsWeb) return;
    // Remote registration is unrelated to local alarms. Do not block
    // permission or reminder scheduling on a network call.
    unawaited(_registerDeviceQuietly());
    await refreshReminders();
  }

  Future<void> _initializeLocal() async {
    if (_ready) return;
    final pending = _initializing ??= LocalNotificationService.instance
        .initialize(onTap: _handleTapPayload);
    try {
      await pending.timeout(const Duration(seconds: 8));
      _ready = LocalNotificationService.instance.isInitialized;
    } finally {
      if (identical(_initializing, pending)) _initializing = null;
    }
  }

  // Called after the home shell mounts; not before the first frame.
  Future<bool> enableRemindersIfNeeded() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return false;
    }
    final pending = _permissionRequest ??= _enableRemindersOnce();
    try {
      return await pending;
    } finally {
      if (identical(_permissionRequest, pending)) _permissionRequest = null;
    }
  }

  Future<bool> _enableRemindersOnce() async {
    try {
      await _initializeLocal();
      final service = LocalNotificationService.instance;
      if (await service.areNotificationsEnabled()) {
        unawaited(refreshReminders());
        return true;
      }
      if (!await prefs.sectorNotificationsEnabled ||
          await prefs.permissionPrompted) {
        return false;
      }
      final granted = await service.requestPermission();
      await prefs.setPermissionPrompted(true);
      if (granted) unawaited(refreshReminders());
      return granted;
    } catch (error) {
      debugPrint('Unable to enable water reminders: ${error.runtimeType}');
      return false;
    }
  }

  Future<void> refreshReminders() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    try {
      await _initializeLocal();
      if (_ready) await scheduler.refresh();
    } catch (error) {
      debugPrint('Unable to refresh water reminders: ${error.runtimeType}');
    }
  }

  void onAppResumed() {
    if (kIsWeb) return;
    unawaited(_registerDeviceQuietly());
    unawaited(refreshReminders());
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
