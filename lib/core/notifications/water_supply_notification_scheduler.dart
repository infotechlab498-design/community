import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../data/models/water_supply_model.dart';
import '../../data/repositories/water_supply_repository.dart';
import '../preferences/water_notification_prefs.dart';
import 'local_notification_service.dart';
import 'notification_ids.dart';

/// Schedules local water-supply reminders from the published API calendar.
class WaterSupplyNotificationScheduler {
  WaterSupplyNotificationScheduler({
    WaterSupplyRepository? repository,
    WaterNotificationPrefs? prefs,
    LocalNotificationService? notifications,
  })  : _repository = repository ?? WaterSupplyRepository(),
        _prefs = prefs ?? WaterNotificationPrefs(),
        _notifications = notifications ?? LocalNotificationService.instance;

  final WaterSupplyRepository _repository;
  final WaterNotificationPrefs _prefs;
  final LocalNotificationService _notifications;

  /// Evening reminder the day before (Pakistan / local).
  static const int dayBeforeHour = 20;
  static const int dayBeforeMinute = 0;

  /// Morning reminder on supply day.
  static const int supplyDayHour = 7;
  static const int supplyDayMinute = 0;

  /// General reminder hour when no default sector is set.
  static const int generalHour = 10;
  static const int generalMinute = 0;

  /// How many months ahead to look for open supply days.
  static const int monthsAhead = 2;

  /// How many general (every-2-days) reminders to keep pending.
  static const int generalReminderCount = 16;

  Future<void> refresh() async {
    if (kIsWeb) return;

    await _notifications.cancelAll();

    final sectorEnabled = await _prefs.sectorNotificationsEnabled;
    if (!sectorEnabled) return;

    final blockId = await _prefs.getDefaultBlockId();
    if (blockId == null || blockId.isEmpty) {
      final generalEnabled = await _prefs.generalRemindersEnabled;
      if (generalEnabled) {
        await _scheduleGeneralReminders();
      }
      return;
    }

    final blockName = await _prefs.getDefaultBlockName() ?? 'Block $blockId';
    final supplyDates = await _loadUpcomingSupplyDates(blockId);
    if (supplyDates.isEmpty) {
      // No published personalized dates — fall back to gentle general nudges.
      final generalEnabled = await _prefs.generalRemindersEnabled;
      if (generalEnabled) {
        await _scheduleGeneralReminders();
      }
      return;
    }

    for (final supplyDate in supplyDates) {
      await _scheduleForSupplyDate(
        blockId: blockId,
        blockName: blockName,
        supplyDate: supplyDate,
      );
    }
  }

  Future<List<DateTime>> _loadUpcomingSupplyDates(String blockId) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dates = <DateTime>[];
    final societyId = societyIdFromBlockId(blockId) ??
        await _prefs.getDefaultSocietyId() ??
        'lilly';
    final composite = migrateLegacyBlockId(blockId) ?? blockId;

    for (var offset = 0; offset <= monthsAhead; offset++) {
      final cursor = DateTime(today.year, today.month + offset, 1);
      WaterSupplyMonth? month;
      try {
        month = await _repository.fetchPublishedMonth(
          societyId,
          cursor.year,
          cursor.month,
        );
      } catch (_) {
        continue;
      }
      if (month == null || !month.isPublished) continue;

      for (var day = 1; day <= month.daysInMonth; day++) {
        final date = DateTime(month.year, month.month, day);
        if (date.isBefore(today)) continue;
        if (month.activeBlocksOn(date).contains(composite)) {
          dates.add(date);
        }
      }
    }
    return dates;
  }

  Future<void> _scheduleForSupplyDate({
    required String blockId,
    required String blockName,
    required DateTime supplyDate,
  }) async {
    final dayBefore = supplyDate.subtract(const Duration(days: 1));
    final dayBeforeWhen = _notifications.atLocalDateTime(
      date: dayBefore,
      hour: dayBeforeHour,
      minute: dayBeforeMinute,
    );
    final supplyWhen = _notifications.atLocalDateTime(
      date: supplyDate,
      hour: supplyDayHour,
      minute: supplyDayMinute,
    );

    final now = tz.TZDateTime.now(tz.local);

    if (dayBeforeWhen.isAfter(now)) {
      await _notifications.zonedSchedule(
        id: NotificationIds.sector(
          blockId: blockId,
          date: supplyDate,
          kind: NotificationIds.kindDayBefore,
        ),
        title: 'NeighborHub — Water Supply Reminder',
        body:
            'Pani kal supply hona hai ($blockName). Motor chalani hai? Apne sector ka schedule check karein.',
        when: dayBeforeWhen,
        payload: NotificationIds.payload(
          kind: NotificationIds.kindDayBefore,
          blockId: blockId,
        ),
      );
    }

    if (supplyWhen.isAfter(now)) {
      await _notifications.zonedSchedule(
        id: NotificationIds.sector(
          blockId: blockId,
          date: supplyDate,
          kind: NotificationIds.kindSupplyDay,
        ),
        title: 'NeighborHub — Water Supply Today',
        body:
            'Aaj aapke sector ($blockName) mein pani ki supply hai. Check karein ke supply aa gayi hai ya nahi.',
        when: supplyWhen,
        payload: NotificationIds.payload(
          kind: NotificationIds.kindSupplyDay,
          blockId: blockId,
        ),
      );
    }
  }

  Future<void> _scheduleGeneralReminders() async {
    final now = tz.TZDateTime.now(tz.local);
    var cursor = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      generalHour,
      generalMinute,
    );
    if (!cursor.isAfter(now)) {
      cursor = cursor.add(const Duration(days: 2));
    }

    for (var i = 0; i < generalReminderCount; i++) {
      final when = cursor.add(Duration(days: i * 2));
      await _notifications.zonedSchedule(
        id: NotificationIds.general(i),
        title: 'NeighborHub — Water Supply Update',
        body:
            'Pani ki supply kab aani hai? NeighborHub app mein apna schedule check karein. Apna default sector set karein for exact reminders.',
        when: when,
        payload: NotificationIds.payload(kind: NotificationIds.kindGeneral),
      );
    }
  }
}
