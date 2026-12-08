import 'package:community/core/notifications/local_notification_service.dart';
import 'package:community/core/notifications/notification_ids.dart';
import 'package:community/core/notifications/water_supply_notification_scheduler.dart';
import 'package:community/core/preferences/water_notification_prefs.dart';
import 'package:community/data/models/water_supply_model.dart';
import 'package:community/data/repositories/water_supply_repository.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _Calendar extends WaterSupplyRepository {
  _Calendar(this.days, {this.offline = false});

  final Map<DateTime, Set<String>> days;
  final bool offline;

  @override
  Future<WaterSupplyMonth?> fetchPublishedMonth(
    String societyId,
    int year,
    int month,
  ) async {
    expect(societyId, 'lilly');
    if (offline) throw StateError('network unavailable');
    return WaterSupplyMonth(
      societyId: societyId,
      year: year,
      month: month,
      isPublished: true,
      blocks: const [],
      activeBlocks: days,
    );
  }
}

class _LocalReminders implements LocalNotificationService {
  _LocalReminders(this.pending);
  final List<PendingNotificationRequest> pending;
  final scheduled = <({DateTime when, String? payload, String body})>[];
  final cancelled = <int>[];

  @override
  bool get isInitialized => true;

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<List<PendingNotificationRequest>> pendingReminders() async => pending;

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  tz.TZDateTime atLocalDateTime({
    required DateTime date,
    required int hour,
    required int minute,
  }) => tz.TZDateTime(tz.local, date.year, date.month, date.day, hour, minute);

  @override
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    String? payload,
    AndroidScheduleMode androidScheduleMode =
        AndroidScheduleMode.inexactAllowWhileIdle,
  }) async {
    expect(androidScheduleMode, AndroidScheduleMode.inexactAllowWhileIdle);
    scheduled.add((when: when, payload: payload, body: body));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  PendingNotificationRequest request(int id, String? payload) =>
      PendingNotificationRequest(id, 'test', null, payload);

  test('no selection schedules generic water reminders', () async {
    final native = _LocalReminders([]);
    await WaterSupplyNotificationScheduler(notifications: native).refresh();
    expect(native.scheduled, hasLength(16));
    expect(
      native.scheduled.first.body,
      'Water supply kab ani hay? Check in App…',
    );
  });

  test(
    'published default gets exactly the day-before and supply-day alarms',
    () async {
      final prefs = WaterNotificationPrefs();
      await prefs.setDefaultBlock(blockId: 'LIL-D', blockName: 'Lilly Block D');
      final now = tz.TZDateTime.now(tz.local);
      final date = DateTime(now.year, now.month, now.day + 3);
      final native = _LocalReminders([
        request(
          123,
          NotificationIds.payload(kind: NotificationIds.kindGeneral),
        ),
        request(456, '{"route":"community"}'),
      ]);
      await WaterSupplyNotificationScheduler(
        repository: _Calendar({
          date: {'LIL-D'},
          DateTime(date.year, date.month, date.day + 1): {'LIL-A'},
        }),
        prefs: prefs,
        notifications: native,
      ).refresh();
      expect(native.scheduled, hasLength(2));
      final before = native.scheduled.first;
      final same = native.scheduled.last;
      expect(
        before.when,
        tz.TZDateTime(tz.local, date.year, date.month, date.day - 1, 20),
      );
      expect(
        same.when,
        tz.TZDateTime(tz.local, date.year, date.month, date.day, 7),
      );
      expect(NotificationIds.parsePayload(before.payload)?['blockId'], 'LIL-D');
      expect(NotificationIds.parsePayload(same.payload)?['blockId'], 'LIL-D');
      expect(native.cancelled, [123]);
    },
  );

  test(
    'default with no published dates does not fall back to generic alarms',
    () async {
      final prefs = WaterNotificationPrefs();
      await prefs.setDefaultBlock(blockId: 'LIL-D', blockName: 'Lilly Block D');
      final native = _LocalReminders([]);
      await WaterSupplyNotificationScheduler(
        repository: _Calendar({}),
        prefs: prefs,
        notifications: native,
      ).refresh();
      expect(native.scheduled, isEmpty);
    },
  );

  test(
    'an outage retains the chosen block queue but cancels superseded alarms',
    () async {
      final prefs = WaterNotificationPrefs();
      await prefs.setDefaultBlock(blockId: 'LIL-D', blockName: 'Lilly Block D');
      final native = _LocalReminders([
        request(
          123,
          NotificationIds.payload(
            kind: NotificationIds.kindDayBefore,
            blockId: 'LIL-D',
          ),
        ),
        request(
          456,
          NotificationIds.payload(
            kind: NotificationIds.kindDayBefore,
            blockId: 'LIL-A',
          ),
        ),
      ]);
      await WaterSupplyNotificationScheduler(
        repository: _Calendar({}, offline: true),
        prefs: prefs,
        notifications: native,
      ).refresh();
      expect(native.scheduled, isEmpty);
      expect(native.cancelled, [456]);
    },
  );
}
