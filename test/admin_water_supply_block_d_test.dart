import 'package:community/data/models/water_supply_model.dart';
import 'package:community/data/repositories/water_supply_repository.dart';
import 'package:community/features/dashboard/screens/admin_water_supply_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ScheduleFixture extends WaterSupplyRepository {
  WaterSupplyMonth? saved;

  @override
  Future<List<WaterSupplySociety>> fetchSocieties() async =>
      WaterSupplyRepository.fallbackSocieties;

  @override
  Future<List<WaterBlock>> fetchBlocks({String? societyId}) async =>
      WaterBlock.canonicalForSociety(societyId ?? 'lilly');

  @override
  Future<WaterSupplyMonth?> fetchAdminMonth(
    String societyId,
    int year,
    int month,
  ) async =>
      WaterSupplyMonth(
        societyId: societyId,
        year: year,
        month: month,
        isPublished: false,
        blocks: await fetchBlocks(societyId: societyId),
        activeBlocks: {
          for (var day = 2; day <= DateTime(year, month + 1, 0).day; day += 2)
            DateTime(year, month, day): {'LIL-D'},
        },
      );

  @override
  Future<void> saveDraft(WaterSupplyMonth month) async {
    saved = month;
  }
}

void main() {
  testWidgets('Admin can change Lilly Block D on an alternate-day draft', (
    tester,
  ) async {
    final repository = _ScheduleFixture();
    await tester.pumpWidget(
      MaterialApp(home: AdminWaterSupplyScreen(repository: repository)),
    );
    await tester.pumpAndSettle();

    final blockD = find.widgetWithText(FilterChip, 'D');
    expect(tester.widget<FilterChip>(blockD.at(0)).selected, isFalse);
    expect(tester.widget<FilterChip>(blockD.at(1)).selected, isTrue);

    await tester.tap(blockD.at(0));
    await tester.pumpAndSettle();
    await tester.tap(blockD.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();

    final saved = repository.saved!;
    expect(saved.societyId, 'lilly');
    expect(saved.activeBlocksOn(DateTime(saved.year, saved.month, 1)), {'LIL-D'});
    expect(saved.activeBlocksOn(DateTime(saved.year, saved.month, 2)), isEmpty);
    expect(saved.activeBlocksOn(DateTime(saved.year, saved.month, 4)), {'LIL-D'});
    expect(tester.takeException(), isNull);
  });
}
