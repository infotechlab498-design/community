import 'package:shared_preferences/shared_preferences.dart';

/// Local preferences for water-supply sector notifications.
///
/// Resident users are not authenticated in this app, so preferences are
/// device-local (no profile API to sync).
class WaterNotificationPrefs {
  WaterNotificationPrefs({this._prefs});

  SharedPreferences? _prefs;

  static const _defaultBlockIdKey = 'water_default_block_id';
  static const _defaultBlockNameKey = 'water_default_block_name';
  static const _sectorNotificationsKey = 'water_sector_notifications_enabled';
  static const _generalRemindersKey = 'water_general_reminders_enabled';
  static const _permissionPromptedKey = 'water_notification_permission_prompted';

  Future<SharedPreferences> _ensure() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<String?> getDefaultBlockId() async {
    final prefs = await _ensure();
    return prefs.getString(_defaultBlockIdKey);
  }

  Future<String?> getDefaultBlockName() async {
    final prefs = await _ensure();
    return prefs.getString(_defaultBlockNameKey);
  }

  Future<void> setDefaultBlock({
    required String blockId,
    required String blockName,
  }) async {
    final prefs = await _ensure();
    await prefs.setString(_defaultBlockIdKey, blockId);
    await prefs.setString(_defaultBlockNameKey, blockName);
  }

  Future<void> clearDefaultBlock() async {
    final prefs = await _ensure();
    await prefs.remove(_defaultBlockIdKey);
    await prefs.remove(_defaultBlockNameKey);
  }

  Future<bool> get sectorNotificationsEnabled async {
    final prefs = await _ensure();
    return prefs.getBool(_sectorNotificationsKey) ?? true;
  }

  Future<void> setSectorNotificationsEnabled(bool enabled) async {
    final prefs = await _ensure();
    await prefs.setBool(_sectorNotificationsKey, enabled);
  }

  Future<bool> get generalRemindersEnabled async {
    final prefs = await _ensure();
    return prefs.getBool(_generalRemindersKey) ?? true;
  }

  Future<void> setGeneralRemindersEnabled(bool enabled) async {
    final prefs = await _ensure();
    await prefs.setBool(_generalRemindersKey, enabled);
  }

  Future<bool> get permissionPrompted async {
    final prefs = await _ensure();
    return prefs.getBool(_permissionPromptedKey) ?? false;
  }

  Future<void> setPermissionPrompted(bool value) async {
    final prefs = await _ensure();
    await prefs.setBool(_permissionPromptedKey, value);
  }
}
