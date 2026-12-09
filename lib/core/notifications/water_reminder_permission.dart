import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../preferences/water_notification_prefs.dart';
import 'local_notification_service.dart';
import 'notification_bootstrap.dart';

enum WaterReminderPermissionState { unavailable, enabled, request, settings }

/// Opt-in is driven by explicit UI gestures, never by app startup.
class WaterReminderPermission {
  WaterReminderPermission({WaterNotificationPrefs? prefs})
    : _prefs = prefs ?? WaterNotificationPrefs();

  final WaterNotificationPrefs _prefs;
  static const _android = MethodChannel('com.neighborhub1.app/water_reminders');
  static const _channel = {
    'channelId': LocalNotificationService.waterChannelId,
  };

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  Future<WaterReminderPermissionState> state() async {
    if (kIsWeb ||
        (!_isAndroid && defaultTargetPlatform != TargetPlatform.iOS)) {
      return WaterReminderPermissionState.unavailable;
    }
    try {
      if (!await _prefs.sectorNotificationsEnabled) {
        return WaterReminderPermissionState.unavailable;
      }
      if (_isAndroid) {
        final status = await _android.invokeMapMethod<String, bool>(
          'status',
          _channel,
        );
        if (status == null) return WaterReminderPermissionState.unavailable;
        if (status['enabled'] == true) {
          return WaterReminderPermissionState.enabled;
        }
        if (status['runtimePermissionAvailable'] == true &&
            (status['showRationale'] == true ||
                !await _prefs.permissionPrompted)) {
          return WaterReminderPermissionState.request;
        }
        return WaterReminderPermissionState.settings;
      }
      if (await LocalNotificationService.instance.areNotificationsEnabled()) {
        return WaterReminderPermissionState.enabled;
      }
      return await _prefs.permissionPrompted
          ? WaterReminderPermissionState.settings
          : WaterReminderPermissionState.request;
    } on MissingPluginException {
      return WaterReminderPermissionState.unavailable;
    } catch (error) {
      debugPrint(
        'Unable to read water reminder settings: ${error.runtimeType}',
      );
      return WaterReminderPermissionState.unavailable;
    }
  }

  Future<bool> request() async {
    // Recheck: on Android 12 and earlier POST_NOTIFICATIONS is not a runtime
    // permission. When notifications are off, send the user to Settings.
    if (await state() != WaterReminderPermissionState.request) return false;
    try {
      final allowed = await NotificationBootstrap.instance.requestPermission();
      if (allowed != null) await _prefs.setPermissionPrompted(true);
      return allowed == true;
    } catch (error) {
      debugPrint(
        'Unable to request water reminder permission: ${error.runtimeType}',
      );
      return false;
    }
  }

  Future<bool> openSettings() async {
    if (kIsWeb || !_isAndroid) return false;
    try {
      return await _android.invokeMethod<bool>('openSettings', _channel) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> showTestReminder() async {
    if (await state() != WaterReminderPermissionState.enabled) {
      throw StateError('Water reminders are disabled');
    }
    await NotificationBootstrap.instance.showWaterTestReminder();
  }

  /// Automatically expand the contextual explanation only once. It remains
  /// reachable from the persistent button even after dismissal.
  Future<bool> consumeFirstDefaultExplanation() async {
    if (await _prefs.defaultExplanationShown) return false;
    await _prefs.setDefaultExplanationShown();
    return true;
  }
}
