import 'package:community/core/notifications/notification_ids.dart';
import 'package:community/data/models/water_supply_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationIds', () {
    test('sector IDs are stable for the same inputs', () {
      final date = DateTime(2026, 4, 12);
      final a = NotificationIds.sector(
        blockId: 'A',
        date: date,
        kind: NotificationIds.kindDayBefore,
      );
      final b = NotificationIds.sector(
        blockId: 'A',
        date: date,
        kind: NotificationIds.kindDayBefore,
      );
      final c = NotificationIds.sector(
        blockId: 'B',
        date: date,
        kind: NotificationIds.kindDayBefore,
      );
      expect(a, b);
      expect(a, isNot(c));
      expect(a, lessThan(1 << 31));
    });

    test('day-before and supply-day IDs differ', () {
      final date = DateTime(2026, 5, 1);
      final before = NotificationIds.sector(
        blockId: 'C',
        date: date,
        kind: NotificationIds.kindDayBefore,
      );
      final today = NotificationIds.sector(
        blockId: 'C',
        date: date,
        kind: NotificationIds.kindSupplyDay,
      );
      expect(before, isNot(today));
    });

    test('payload round-trips block id', () {
      final raw = NotificationIds.payload(
        kind: NotificationIds.kindSupplyDay,
        blockId: 'E',
      );
      final map = NotificationIds.parsePayload(raw);
      expect(map?['route'], NotificationIds.payloadWaterSupply);
      expect(map?['blockId'], 'E');
      expect(map?['kind'], NotificationIds.kindSupplyDay);
    });
  });

  group('WaterSupplyMonth open dates', () {
    test('activeBlocksOn reports sector open days', () {
      final month = WaterSupplyMonth(
        year: 2026,
        month: 4,
        isPublished: true,
        societyId: 'lilly',
        blocks: const [
          WaterBlock(
            id: 'LIL-A',
            name: 'Lilly Block A',
            societyId: 'lilly',
            letter: 'A',
          ),
          WaterBlock(
            id: 'LIL-B',
            name: 'Lilly Block B',
            societyId: 'lilly',
            letter: 'B',
          ),
        ],
        activeBlocks: {
          DateTime(2026, 4, 3): {'LIL-A'},
          DateTime(2026, 4, 10): {'LIL-A', 'LIL-B'},
          DateTime(2026, 4, 17): {'LIL-B'},
        },
      );

      expect(month.activeBlocksOn(DateTime(2026, 4, 3)).contains('LIL-A'), isTrue);
      expect(month.activeBlocksOn(DateTime(2026, 4, 3)).contains('LIL-B'), isFalse);
      expect(month.activeBlocksOn(DateTime(2026, 4, 10)).contains('LIL-A'), isTrue);
      expect(
        month
            .scheduleFor(const WaterBlock(
              id: 'LIL-A',
              name: 'Lilly Block A',
              societyId: 'lilly',
              letter: 'A',
            ))
            .openDays,
        {3, 10},
      );
      expect(societyIdFromBlockId('OLE-A'), 'oleander');
      expect(migrateLegacyBlockId('A'), 'LIL-A');
    });
  });
}
