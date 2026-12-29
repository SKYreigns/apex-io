import 'dart:io';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:apex_io/data/catalog.dart';
import 'package:apex_io/data/world_database.dart';
import 'package:apex_io/main.dart';

void main() {
  testWidgets('APEX.io Phase 1 Home, HEROES, and MISSIONS regression check', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final db = WorldDatabase.fromJsonString(File('assets/data/world_geo.json').readAsStringSync());
    final profile = PlayerProfile()..attachWorldDatabase(db);
    await tester.pumpWidget(ApexIoApp(profile: profile));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('APEX'), findsWidgets);
    expect(find.text('.io'), findsWidgets);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.textContaining('United States'), findsOneWidget);

    await tester.tap(find.text('HEROES'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('COSMETIC ONLY'), findsOneWidget);
    expect(find.text('12 / 25'), findsOneWidget);
    expect(find.text('EQUIPPED'), findsOneWidget);

    await tester.tapAt(const Offset(40, 34));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('MISSIONS'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Conquer 1 Country'), findsOneWidget);
  });
}
