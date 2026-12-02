import 'dart:convert';

/// Stable notification IDs for water-supply reminders.
///
/// Uses a compact positive 31-bit space so Android/iOS IDs stay unique across
/// sector + date + kind combinations without collisions with general reminders.
abstract final class NotificationIds {
  static const int generalBase = 700000;
  static const int sectorBase = 100000;

  static const String payloadWaterSupply = 'water_supply';
  static const String kindDayBefore = 'day_before';
  static const String kindSupplyDay = 'supply_day';
  static const String kindGeneral = 'general';

  static int sector({
    required String blockId,
    required DateTime date,
    required String kind,
  }) {
    final key =
        's:${blockId.toUpperCase()}:${date.year}-${date.month}-${date.day}:$kind';
    return sectorBase + (_stableHash(key) % 500000);
  }

  static int general(int sequence) => generalBase + (sequence % 1000);

  static String payload({
    required String kind,
    String? blockId,
  }) {
    return jsonEncode({
      'route': payloadWaterSupply,
      'kind': kind,
      'blockId': ?blockId,
    });
  }

  static Map<String, dynamic>? parsePayload(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return null;
  }

  static int _stableHash(String input) {
    // FNV-1a 32-bit
    var hash = 0x811c9dc5;
    for (final unit in utf8.encode(input)) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}
