import 'package:community/features/more/more_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  testWidgets('More version label uses platform-provided version and build', (
    tester,
  ) async {
    PackageInfo.setMockInitialValues(
      appName: 'NeighborHub',
      packageName: 'com.neighborhub1.app',
      version: '8.7.6',
      buildNumber: '543',
      buildSignature: '',
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AppBuildLabel())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Version 8.7.6 (build 543)'), findsOneWidget);
  });
}
