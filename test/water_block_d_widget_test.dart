import 'package:community/data/models/water_supply_model.dart';
import 'package:community/data/repositories/water_supply_repository.dart';
import 'package:community/features/water/water_supply_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FixtureRepository extends WaterSupplyRepository {
  @override
  Future<List<WaterSupplySociety>> fetchSocieties() async =>
      WaterSupplyRepository.fallbackSocieties;

  @override
  Future<List<WaterBlock>> fetchBlocks({String? societyId}) async =>
      WaterBlock.canonicalForSociety(societyId ?? 'lilly')
          .where((block) => block.id != 'LIL-D')
          .toList();

  @override
  Future<WaterSupplyMonth?> fetchPublishedMonth(
    String societyId,
    int year,
    int month,
  ) async => WaterSupplyMonth(
    societyId: societyId,
    year: year,
    month: month,
    isPublished: true,
    blocks: await fetchBlocks(societyId: societyId),
    activeBlocks: {
      DateTime(year, month, 2): {'LIL-A'},
      DateTime(year, month, 5): {'LIL-D'},
    },
  );
}

void main() {
  testWidgets('Lilly D is selectable and opens its calendar on a small phone', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(home: WaterSupplyScreen(repository: _FixtureRepository())),
    );
    await tester.pumpAndSettle();
    expect(find.text('D'), findsOneWidget);

    await tester.tap(find.text('D'));
    await tester.pumpAndSettle();
    expect(find.text('Lilly Block D'), findsOneWidget);
    expect(find.text('Set as Default'), findsOneWidget);

    await tester.tap(find.text('A').first);
    await tester.pumpAndSettle();
    expect(find.text('Lilly Block A'), findsOneWidget);
    expect(find.text('Lilly Block D'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
