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
  }) : _repository = repository ?? WaterSupplyRepository(),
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

  Future<void>? _refreshing;
  bool _refreshAgain = false;

  Future<void> refresh() async {
    if (kIsWeb) return;
    final running = _refreshing;
    if (running != null) {
      _refreshAgain = true;
      await running;
      return;
    }
    final pending = _refreshUntilCurrent();
    _refreshing = pending;
    try {
      await pending;
    } finally {
      if (identical(_refreshing, pending)) _refreshing = null;
    }
  }

  Future<void> _refreshUntilCurrent() async {
    do {
      _refreshAgain = false;
      await _refreshOnce();
    } while (_refreshAgain);
  }

  Future<void> _refreshOnce() async {
    if (!_notifications.isInitialized) return;
    final pending = await _notifications.pendingReminders();
    final enabled =
        await _prefs.sectorNotificationsEnabled &&
        await _notifications.areNotificationsEnabled();
    final blockId = enabled ? await _prefs.getDefaultBlockId() : null;
    final general =
        enabled && blockId == null && await _prefs.generalRemindersEnabled;
    final retained = <int>{};
    var calendarUnavailable = false;

    if (general) {
      retained.addAll(await _scheduleGeneralReminders());
    } else if (blockId != null) {
      final blockName = await _prefs.getDefaultBlockName() ?? 'Block $blockId';
      final result = await _loadUpcomingSupplyDates(blockId);
      // A new default selected while the API was loading gets its own refresh.
      if (blockId != await _prefs.getDefaultBlockId()) return;
      calendarUnavailable = result.unavailable;
      // At most 62 of iOS's 64 local notification slots, even if every date
      // is a supply date. Future reminders are replenished when the app opens.
      for (final supplyDate in result.dates.take(31)) {
        retained.addAll(
          await _scheduleForSupplyDate(
            blockId: blockId,
            blockName: blockName,
            supplyDate: supplyDate,
          ),
        );
      }
    }

    for (final notification in pending) {
      final payload = NotificationIds.parsePayload(notification.payload);
      if (payload?['route'] != NotificationIds.payloadWaterSupply ||
          retained.contains(notification.id)) {
        continue;
      }
      // Keep existing reminders for the same block during an API outage
      // rather than losing them on every offline launch.
      if (calendarUnavailable && payload?['blockId'] == blockId) continue;
      await _notifications.cancel(notification.id);
    }
  }

  Future<({List<DateTime> dates, bool unavailable})> _loadUpcomingSupplyDates(
    String blockId,
  ) async {
    final now = tz.TZDateTime.now(tz.local);
    final today = DateTime(now.year, now.month, now.day);
    final dates = <DateTime>[];
    final societyId =
        societyIdFromBlockId(blockId) ??
        await _prefs.getDefaultSocietyId() ??
        'lilly';
    final composite = migrateLegacyBlockId(blockId) ?? blockId;
    var unavailable = false;

    // The months are independent. Fetch them concurrently and keep date order.
    final months = await Future.wait([
      for (var offset = 0; offset <= monthsAhead; offset++)
        () async {
          final cursor = DateTime(today.year, today.month + offset, 1);
          try {
            return await _repository
                .fetchPublishedMonth(societyId, cursor.year, cursor.month)
                .timeout(const Duration(seconds: 10));
          } catch (_) {
            unavailable = true;
            return null;
          }
        }(),
    ]);
    for (final month in months) {
      if (month == null || !month.isPublished) continue;
      for (var day = 1; day <= month.daysInMonth; day++) {
        final date = DateTime(month.year, month.month, day);
        if (date.isBefore(today)) continue;
        if (month.activeBlocksOn(date).contains(composite)) dates.add(date);
      }
    }
    return (dates: dates, unavailable: unavailable);
  }

  Future<Set<int>> _scheduleForSupplyDate({
    required String blockId,
    required String blockName,
    required DateTime supplyDate,
  }) async {
    final ids = <int>{};
    final dayBefore = DateTime(
      supplyDate.year,
      supplyDate.month,
      supplyDate.day - 1,
    );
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

    final dayBeforeId = NotificationIds.sector(
      blockId: blockId,
      date: supplyDate,
      kind: NotificationIds.kindDayBefore,
    );
    // Android can deliver these inexact alarms after the nominal time. Do
    // not cancel a still-pending reminder for the current calendar day.
    if (!dayBeforeWhen.isBefore(
      tz.TZDateTime(tz.local, now.year, now.month, now.day),
    )) {
      ids.add(dayBeforeId);
    }
    if (dayBeforeWhen.isAfter(now)) {
      await _notifications.zonedSchedule(
        id: dayBeforeId,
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

    final supplyId = NotificationIds.sector(
      blockId: blockId,
      date: supplyDate,
      kind: NotificationIds.kindSupplyDay,
    );
    ids.add(supplyId);
    if (supplyWhen.isAfter(now)) {
      await _notifications.zonedSchedule(
        id: supplyId,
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
    return ids;
  }

  /// Stable calendar-day parity prevents repeated app resumes from moving the
  /// next generic reminder indefinitely. Construct civil dates for DST safety.
  @visibleForTesting
  static List<tz.TZDateTime> generalReminderTimes(tz.TZDateTime now) {
    final evenDay = _generalDayNumber(now).isEven;
    var offset = evenDay ? 0 : 1;
    tz.TZDateTime atOffset(int days) => tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day + days,
      generalHour,
      generalMinute,
    );
    if (!atOffset(offset).isAfter(now)) offset += 2;
    return List.generate(
      generalReminderCount,
      (index) => atOffset(offset + index * 2),
    );
  }

  Future<Set<int>> _scheduleGeneralReminders() async {
    final now = tz.TZDateTime.now(tz.local);
    final times = generalReminderTimes(now);
    final todayIndex = _generalDayNumber(now);
    final ids = <int>{
      if (todayIndex.isEven) NotificationIds.general(todayIndex),
    };
    for (final when in times) {
      final id = NotificationIds.general(_generalDayNumber(when));
      ids.add(id);
      await _notifications.zonedSchedule(
        id: id,
        title: 'NeighborHub — Water Supply Update',
        body: 'Water supply kab ani hay? Check in App…',
        when: when,
        payload: NotificationIds.payload(kind: NotificationIds.kindGeneral),
      );
    }
    return ids;
  }

  static int _generalDayNumber(DateTime date) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(2026)).inDays;
}
