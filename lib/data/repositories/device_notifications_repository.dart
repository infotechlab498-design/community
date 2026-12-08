import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../../core/services/device_identity_service.dart';
import '../models/notification_models.dart';

class DeviceNotificationsRepository {
  DeviceNotificationsRepository({
    ApiClient? client,
    DeviceIdentityService? identity,
  })  : _api = client ?? ApiClient(),
        _identity = identity ?? DeviceIdentityService();

  final ApiClient _api;
  final DeviceIdentityService _identity;

  Future<Map<String, String>> _deviceHeaders() async {
    final id = await _identity.getOrCreateDeviceId();
    return {'X-Device-Id': id};
  }

  Future<List<DeviceInboxItem>> fetchInbox({bool unreadOnly = false}) async {
    final headers = await _deviceHeaders();
    final path = unreadOnly
        ? '/api/notifications?unreadOnly=true'
        : '/api/notifications';
    final decoded = await _api.get(path, headers: headers);
    if (decoded is! List) {
      throw const ApiException('Invalid notification inbox.');
    }
    return decoded
        .map((e) =>
            DeviceInboxItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<int> unreadCount() async {
    final headers = await _deviceHeaders();
    final decoded =
        await _api.get('/api/notifications/unread-count', headers: headers);
    return (decoded as Map)['count'] as int? ?? 0;
  }

  Future<DeviceInboxItem> fetchOne(int id) async {
    final headers = await _deviceHeaders();
    final decoded =
        await _api.get('/api/notifications/$id', headers: headers);
    return DeviceInboxItem.fromJson(Map<String, dynamic>.from(decoded as Map));
  }

  Future<void> markRead(int id) async {
    final headers = await _deviceHeaders();
    await _api.post('/api/notifications/$id/read', headers: headers);
  }

  Future<void> markAllRead() async {
    final headers = await _deviceHeaders();
    await _api.post('/api/notifications/read-all', headers: headers);
  }

  Future<void> registerPushToken({
    String? fcmToken,
    String platform = 'android',
    String? preferredBlockId,
  }) async {
    // Browser builds do not use FCM device tokens; skip to avoid CORS noise.
    if (kIsWeb) return;

    final deviceId = await _identity.getOrCreateDeviceId();
    await _api.post(
      '/api/devices/push-token',
      body: {
        'deviceId': deviceId,
        'fcmToken': fcmToken,
        'platform': platform,
        'preferredBlockId': preferredBlockId,
      },
    );
  }
}
