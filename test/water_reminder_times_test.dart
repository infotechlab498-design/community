import 'package:community/core/notifications/water_supply_notification_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('opening after 10am does not shift another day into the cadence', () {
    final zone = tz.getLocation('Asia/Karachi');
    final before = WaterSupplyNotificationScheduler.generalReminderTimes(
      tz.TZDateTime(zone, 2026, 12, 9, 9),
    );
    final after = WaterSupplyNotificationScheduler.generalReminderTimes(
      tz.TZDateTime(zone, 2026, 12, 9, 11),
    );
    expect(before.first.day, 9);
    expect(after.first, before[1]);
    expect(after.every((time) => time.hour == 10), isTrue);
  });

  test('reminders still use 10am local time across clock changes', () {
    final zone = tz.getLocation('America/New_York');
    final reminders = WaterSupplyNotificationScheduler.generalReminderTimes(
      tz.TZDateTime(zone, 2026, 10, 30),
    );
    expect(reminders.every((time) => time.hour == 10), isTrue);
    for (var i = 1; i < reminders.length; i++) {
      final a = reminders[i - 1];
      final b = reminders[i];
      expect(
        DateTime.utc(
          b.year,
          b.month,
          b.day,
        ).difference(DateTime.utc(a.year, a.month, a.day)).inDays,
        2,
      );
    }
  });
}
