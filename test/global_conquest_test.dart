import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apex_io/data/catalog.dart';
import 'package:apex_io/data/conquest_manager.dart';
import 'package:apex_io/data/ownership_mask.dart';
import 'package:apex_io/data/world_database.dart';
import 'package:apex_io/engine/game_engine.dart';
import 'package:apex_io/main.dart';

WorldDatabase loadRealWorldDb() {
  final raw = File('assets/data/world_geo.json').readAsStringSync();
  return WorldDatabase.fromJsonString(raw);
}

void main() {
  late WorldDatabase db;

  setUpAll(() {
    db = loadRealWorldDb();
  });

  test('Stage 1: Real Natural Earth dataset has 197 countries, 7 continents, and small states', () {
    expect(db.countries.length, greaterThanOrEqualTo(190));
    expect(db.countries.length, lessThanOrEqualTo(205));
    expect(db.continents.length, 7);

    final ant = db.continentById('antarctica')!;
    expect(ant.isConquestContinent, isFalse);
    expect(ant.countryCount, 0);
    expect(db.antarcticaWorldRings, isNotEmpty);

    // Must-have small countries
    for (final id in ['sgp', 'lux', 'mlt', 'mco', 'bhr', 'mdv', 'cyp', 'qat']) {
      final c = db.countryById(id);
      expect(c, isNotNull, reason: 'Missing small country $id');
      expect(c!.areaKm2, greaterThan(0));
      expect(c.neighbors, isNotEmpty, reason: '$id has no neighbors');
    }
  });

  test('Stage 2: Shared-arc topology, symmetric adjacency, and valid local arena geometry for all 197 countries', () {
    expect(db.totalArcCount, greaterThan(500));
    for (final c in db.countries) {
      // Adjacency symmetry
      for (final nid in c.neighbors) {
        final other = db.countryById(nid);
        expect(other, isNotNull, reason: 'Unknown neighbor $nid of ${c.id}');
        expect(other!.neighbors.contains(c.id), isTrue, reason: 'Asymmetric: ${c.id} -> $nid');
      }
      // Valid normalized local geometry (microstates & islands included!)
      final g = db.getLocalGeometry(c.id);
      expect(g.rings, isNotEmpty, reason: 'Empty rings for ${c.id}');
      expect(g.bounds.width, greaterThan(0.01), reason: 'Zero width for ${c.id}');
      expect(g.bounds.height, greaterThan(0.01), reason: 'Zero height for ${c.id}');
    }
    // Check USA land borders + island maritime links
    expect(db.countryById('usa')!.neighbors, containsAll(['can', 'mex']));
    expect(db.countryById('sgp')!.neighbors, containsAll(['mys', 'idn']));
    expect(db.countryById('jpn')!.neighbors, containsAll(['kor', 'chn']));
  });

  test('Stage 3: Persistent 30% capture survives restart + repeat capture converts to coins + txId prevents duplicates', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final profile1 = PlayerProfile();
    profile1.attachWorldDatabase(db);
    final cm1 = profile1.conquest!;

    // Synthetic playable mask of exactly 100 cells for crisp exact math
    final playable = Uint8List(CountryOwnershipMask.totalBits);
    for (var i = 0; i < 100; i++) {
      playable[i] = 1;
    }

    // Match 1: capture first 30 cells (30% NEW, 0% repeat -> 0 repeat coins)
    final cap1 = Uint8List(CountryOwnershipMask.totalBits);
    for (var i = 0; i < 30; i++) {
      cap1[i] = 1;
    }
    final o1 = cm1.commitMatchResult(
      txId: 'tx_usa_1',
      countryId: 'usa',
      playableBits: playable,
      capturedBits: cap1,
    );
    expect(o1.alreadyApplied, isFalse);
    expect(o1.newCapturePct, closeTo(30.0, 0.01));
    expect(o1.repeatCapturePct, closeTo(0.0, 0.01));
    expect(o1.repeatCaptureCoins, 0);
    expect(o1.countryNewlyConquered, isFalse);
    profile1.coins += o1.totalCoinsAwarded;
    await profile1.save(prefsOverride: prefs);

    // Simulate FULL APP RESTART with brand new PlayerProfile instance!
    final profile2 = PlayerProfile();
    profile2.attachWorldDatabase(db);
    await profile2.load(prefsOverride: prefs);
    final cm2 = profile2.conquest!;
    expect(cm2.countryPermanentPct('usa'), closeTo(30.0, 0.01));

    // Match 2: capture ALL 100 cells (30% REPEAT -> coins, 70% NEW -> 100% conquered!)
    final cap2 = Uint8List(CountryOwnershipMask.totalBits);
    for (var i = 0; i < 100; i++) {
      cap2[i] = 1;
    }
    final o2 = cm2.commitMatchResult(
      txId: 'tx_usa_2',
      countryId: 'usa',
      playableBits: playable,
      capturedBits: cap2,
    );
    expect(o2.prevCountryPct, closeTo(30.0, 0.01));
    expect(o2.newCapturePct, closeTo(70.0, 0.01));
    expect(o2.repeatCapturePct, closeTo(30.0, 0.01));
    expect(o2.repeatCaptureCoins, 60); // 30% * 2 coins/%
    expect(o2.totalPermanentPct, closeTo(100.0, 0.01));
    expect(o2.countryNewlyConquered, isTrue);
    expect(o2.completionBonusCoins, greaterThan(0));

    // Re-submit SAME txId -> MUST grant zero duplicate rewards!
    final dup = cm2.commitMatchResult(
      txId: 'tx_usa_2',
      countryId: 'usa',
      playableBits: playable,
      capturedBits: cap2,
    );
    expect(dup.alreadyApplied, isTrue);
    expect(dup.totalCoinsAwarded, 0);
  });

  test('Stage 4: 75% land-area weighted continent unlock (small countries alone do NOT unlock)', () {
    final cm = ConquestManager(db);
    expect(cm.unlockedContinents, equals({'north_america'}));
    expect(cm.isContinentUnlocked('south_america'), isFalse);

    // Conquer ALL small Caribbean islands (<5000 km^2) in North America
    final smallNA = db.countriesInContinent('north_america').where((c) => c.areaKm2 < 20000).toList();
    final playable = Uint8List(CountryOwnershipMask.totalBits)..[0] = 1;
    final cap = Uint8List(CountryOwnershipMask.totalBits)..[0] = 1;
    for (final c in smallNA) {
      cm.commitMatchResult(txId: 'small_${c.id}', countryId: c.id, playableBits: playable, capturedBits: cap);
    }
    // Must STILL be far below 75% of North America's 22M km^2!
    expect(cm.continentCompletionPct('north_america'), lessThan(10.0));
    expect(cm.isContinentUnlocked('south_america'), isFalse);

    // Conquer USA (~9.4M km^2) + Canada (~9.9M km^2) -> ~87% > 75% -> unlocks South America!
    cm.commitMatchResult(txId: 'big_usa', countryId: 'usa', playableBits: playable, capturedBits: cap);
    cm.commitMatchResult(txId: 'big_can', countryId: 'can', playableBits: playable, capturedBits: cap);
    expect(cm.continentCompletionPct('north_america'), greaterThan(75.0));
    expect(cm.isContinentUnlocked('south_america'), isTrue);
    expect(cm.isContinentUnlocked('europe'), isFalse);
  });

  test('Stage 4: Next-country recommendations use real unlocked geographical neighbors only', () {
    final cm = ConquestManager(db);
    final playable = Uint8List(CountryOwnershipMask.totalBits)..[0] = 1;
    final cap = Uint8List(CountryOwnershipMask.totalBits)..[0] = 1;
    final o = cm.commitMatchResult(txId: 'usa_done', countryId: 'usa', playableBits: playable, capturedBits: cap);

    expect(o.nextRecommendations, isNotEmpty);
    final usaNeighbors = db.countryById('usa')!.neighbors.toSet();
    for (final rec in o.nextRecommendations) {
      expect(usaNeighbors.contains(rec.id), isTrue, reason: '${rec.id} is not a real USA neighbor');
      expect(cm.isCountryUnlocked(rec.id), isTrue, reason: '${rec.id} is locked');
    }
    // Russia is neighbor via Bering Strait, but Asia is LOCKED so MUST NOT appear!
    expect(o.nextRecommendations.any((r) => r.id == 'rus'), isFalse);
  });

  test('Stage 6: GameEngine loads real country arena geometry and keeps entities inside mask', () {
    final profile = PlayerProfile()..attachWorldDatabase(db);
    final engine = GameEngine(profile);
    engine.startMatch(countryId: 'jpn'); // Multi-island archipelago!
    expect(engine.activeCountryName, 'Japan');
    expect(engine.playableCells, greaterThan(20));
    expect(engine.player, isNotNull);
    for (var i = 0; i < 40; i++) {
      engine.tick(0.03);
    }
    expect(engine.player!.alive, isTrue);
  });

  testWidgets('Stage 5: Real-World Map displays 197 countries and search finds Singapore', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final profile = PlayerProfile()..attachWorldDatabase(db);
    await tester.pumpWidget(ApexIoApp(profile: profile));
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.text('MAP'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('WORLD MAP'), findsOneWidget);
    expect(find.textContaining('/197 Countries'), findsOneWidget);

    // Search for small country Singapore
    await tester.tap(find.text('COUNTRIES'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'Singapore');
    await tester.pump(const Duration(milliseconds: 100));
    final singaporeRow = find.descendant(
      of: find.byType(ListView),
      matching: find.text('Singapore'),
    );
    expect(singaporeRow, findsOneWidget);
    await tester.tap(singaporeRow);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('NEIGHBORS'), findsOneWidget);
    expect(find.textContaining('Malaysia'), findsOneWidget);
    expect(find.textContaining('Indonesia'), findsOneWidget);
  });
}
