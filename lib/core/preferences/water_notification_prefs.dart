import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/water_supply_model.dart';

/// Local preferences for water-supply sector notifications.
///
/// Resident users are not authenticated in this app, so preferences are
/// device-local (no profile API to sync).
class WaterNotificationPrefs {
  WaterNotificationPrefs({this._prefs});

  SharedPreferences? _prefs;

  static const _defaultBlockIdKey = 'water_default_block_id';
  static const _defaultBlockNameKey = 'water_default_block_name';
  static const _defaultSocietyIdKey = 'water_default_society_id';
  static const _sectorNotificationsKey = 'water_sector_notifications_enabled';
  static const _generalRemindersKey = 'water_general_reminders_enabled';
  static const _permissionPromptedKey = 'water_notification_permission_prompted_v2';
  static const _defaultExplanationShownKey = 'water_default_explanation_shown';
  static const _legacyMigratedKey = 'water_prefs_society_migrated_v1';

  Future<SharedPreferences> _ensure() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  /// Migrates legacy single-letter defaults (A–E) to Lilly composites once.
  Future<void> migrateLegacyIfNeeded() async {
    final prefs = await _ensure();
    if (prefs.getBool(_legacyMigratedKey) ?? false) return;

    final rawId = prefs.getString(_defaultBlockIdKey);
    final migrated = migrateLegacyBlockId(rawId);
    if (rawId != null && migrated != null && migrated != rawId) {
      await prefs.setString(_defaultBlockIdKey, migrated);
      final name = prefs.getString(_defaultBlockNameKey);
      if (name != null &&
          name.isNotEmpty &&
          !name.toLowerCase().contains('lilly') &&
          !name.toLowerCase().contains('oleander')) {
        await prefs.setString(
          _defaultBlockNameKey,
          'Lilly Block ${migrated.split('-').last}',
        );
      }
    } else if (rawId != null && migrated == null) {
      await prefs.remove(_defaultBlockIdKey);
      await prefs.remove(_defaultBlockNameKey);
      await prefs.remove(_defaultSocietyIdKey);
    }

    final society = societyIdFromBlockId(
          prefs.getString(_defaultBlockIdKey),
        ) ??
        prefs.getString(_defaultSocietyIdKey);
    if (society != null && society.isNotEmpty) {
      await prefs.setString(_defaultSocietyIdKey, society);
    }

    await prefs.setBool(_legacyMigratedKey, true);
  }

  Future<String?> getDefaultSocietyId() async {
    await migrateLegacyIfNeeded();
    final prefs = await _ensure();
    final stored = prefs.getString(_defaultSocietyIdKey);
    if (stored != null && stored.isNotEmpty) return stored;
    return societyIdFromBlockId(prefs.getString(_defaultBlockIdKey));
  }

  Future<void> setDefaultSocietyId(String societyId) async {
    final prefs = await _ensure();
    await prefs.setString(_defaultSocietyIdKey, societyId);
  }

  Future<String?> getDefaultBlockId() async {
    await migrateLegacyIfNeeded();
    final prefs = await _ensure();
    return migrateLegacyBlockId(prefs.getString(_defaultBlockIdKey));
  }

  Future<String?> getDefaultBlockName() async {
    await migrateLegacyIfNeeded();
    final prefs = await _ensure();
    return prefs.getString(_defaultBlockNameKey);
  }

  Future<void> setDefaultBlock({
    required String blockId,
    required String blockName,
    String? societyId,
  }) async {
    final prefs = await _ensure();
    final composite = migrateLegacyBlockId(blockId) ?? blockId;
    if (!await prefs.setString(_defaultBlockIdKey, composite)) {
      throw StateError('Could not save the default water block');
    }
    await prefs.setString(_defaultBlockNameKey, blockName);
    final sid = societyId ?? societyIdFromBlockId(composite);
    if (sid != null) {
      await prefs.setString(_defaultSocietyIdKey, sid);
    }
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

  Future<bool> get defaultExplanationShown async {
    final prefs = await _ensure();
    return prefs.getBool(_defaultExplanationShownKey) ?? false;
  }

  Future<void> setDefaultExplanationShown() async {
    final prefs = await _ensure();
    await prefs.setBool(_defaultExplanationShownKey, true);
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
