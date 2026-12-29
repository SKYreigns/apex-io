import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:apex_io/data/catalog.dart';
import 'package:apex_io/data/world_map.dart';
import 'package:apex_io/main.dart';

void main() {
  test('6 continents and 27 sequential country stages exist with silhouettes', () {
    expect(kContinentsDef.length, 6);
    expect(kTotalCountriesCount, 27);
    expect(kSkins.length, 25);
    for (final c in kAllCountries) {
      expect(kCountrySilhouettes.containsKey(c.id), isTrue, reason: 'Missing silhouette for ${c.id}');
    }
  });

  test('Sequential Continent -> Country unlocking works end-to-end', () {
    final profile = PlayerProfile();
    expect(profile.needsContinentPick, isTrue);

    // Pick Asia as starting continent
    expect(profile.selectContinent('asia'), isTrue);
    expect(profile.activeContinentId, 'asia');
    expect(profile.activeCountry?.id, 'india');

    // Other continents are locked until Asia is conquered
    expect(profile.getContinentStatus(findContinent('europe')), ContinentStatus.locked);
    expect(profile.selectContinent('europe'), isFalse);

    // Only stage 1 (India) is unlocked; Thailand is locked
    expect(profile.getCountryStatus(findCountry('india')), CountryStatus.current);
    expect(profile.getCountryStatus(findCountry('thailand')), CountryStatus.locked);

    // Win India -> unlocks Thailand
    final r1 = profile.recordCountryVictory(findCountry('india'));
    expect(r1.countryNewlyConquered, isTrue);
    expect(r1.continentJustConquered, isFalse);
    expect(r1.nextCountry?.id, 'thailand');
    expect(profile.getCountryStatus(findCountry('india')), CountryStatus.conquered);
    expect(profile.getCountryStatus(findCountry('thailand')), CountryStatus.current);
    expect(profile.getCountryStatus(findCountry('china')), CountryStatus.locked);

    // Win remaining Asian countries -> Asia conquered, unlocks next continent choice!
    profile.recordCountryVictory(findCountry('thailand'));
    profile.recordCountryVictory(findCountry('china'));
    profile.recordCountryVictory(findCountry('south_korea'));
    final rFinal = profile.recordCountryVictory(findCountry('japan'));
    expect(rFinal.continentJustConquered, isTrue);
    expect(profile.conqueredContinents.contains('asia'), isTrue);
    expect(profile.ownedTrails.contains('wave'), isTrue);
    expect(profile.needsContinentPick, isTrue);
    expect(profile.getContinentStatus(findContinent('europe')), ContinentStatus.available);
  });

  testWidgets('Home -> Pick Continent -> India Stage -> Country Arena HUD flow', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final profile = PlayerProfile();
    await tester.pumpWidget(ApexIoApp(profile: profile));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('CHOOSE CONTINENT  •  0/6'), findsOneWidget);
    expect(find.text('PLAY'), findsOneWidget);

    // Tapping PLAY when no continent picked opens the World Conquest Continent map
    await tester.tap(find.text('PLAY'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('WORLD CONQUEST'), findsOneWidget);
    expect(find.text('PICK A STARTING CONTINENT'), findsOneWidget);

    // Pick ASIA -> enters Asia sequential country stage map with INDIA ready
    await tester.tap(find.text('ASIA'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('INDIA'), findsOneWidget);
    expect(find.text('CONQUER'), findsOneWidget);

    // Launch INDIA -> country-shaped arena HUD shows RIVALS: 2
    await tester.tap(find.text('CONQUER'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('RIVALS: 2'), findsOneWidget);
    expect(find.text('PLAY'), findsNothing);
  });

  testWidgets('HEROES and MISSIONS screens render cleanly', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final profile = PlayerProfile();
    await tester.pumpWidget(ApexIoApp(profile: profile));
    await tester.pump(const Duration(milliseconds: 50));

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
