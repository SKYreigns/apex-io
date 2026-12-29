import 'package:flutter_test/flutter_test.dart';
import 'package:apex_io/data/catalog.dart';
import 'package:apex_io/main.dart';

void main() {
  testWidgets('APEX.IO lobby renders title and PLAY button', (WidgetTester tester) async {
    final profile = PlayerProfile();
    await tester.pumpWidget(ApexIoApp(profile: profile));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('APEX.IO'), findsWidgets);
    expect(find.text('PLAY ▶'), findsOneWidget);
  });
}
