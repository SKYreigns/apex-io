import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apex_io/data/catalog.dart';
import 'package:apex_io/data/world_database.dart';
import 'package:apex_io/engine/game_engine.dart';
import 'package:apex_io/engine/smooth_contour.dart';
import 'package:apex_io/ui/mode_select_sheet.dart';

double _maxTurnAngle(List<Offset> pts) {
  var worst = 0.0;
  final n = pts.length;
  for (var i = 0; i < n; i++) {
    final a = pts[(i - 1 + n) % n];
    final b = pts[i];
    final c = pts[(i + 1) % n];
    final v1 = b - a;
    final v2 = c - b;
    final l1 = v1.distance;
    final l2 = v2.distance;
    if (l1 < 1e-6 || l2 < 1e-6) continue;
    final cosA = ((v1.dx * v2.dx + v1.dy * v2.dy) / (l1 * l2)).clamp(-1.0, 1.0);
    final ang = math.acos(cosA);
    if (ang > worst) worst = ang;
  }
  return worst;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late WorldDatabase db;

  setUpAll(() {
    final raw = File('assets/data/world_geo.json').readAsStringSync();
    db = WorldDatabase.fromJsonString(raw);
    WorldDatabase.setInstanceForTest(db);
  });

  group('Smooth spline geometry pipeline', () {
    test('Taubin fairing + Catmull-Rom eliminates staircase turns and preserves area', () {
      final stair = <Offset>[
        const Offset(100, 100), const Offset(200, 100), const Offset(200, 120),
        const Offset(220, 120), const Offset(220, 140), const Offset(240, 140),
        const Offset(240, 240), const Offset(140, 240), const Offset(140, 220),
        const Offset(120, 220), const Offset(120, 200), const Offset(100, 200),
      ];
      final rawArea = computeClosedArea(stair);
      final rawMaxTurn = _maxTurnAngle(stair);

      final curve = SmoothClosedCurve.fromPolygon(stair, taubinIterations: 4, targetSpacing: 14, bezierSubdivisions: 4);
      expect((curve.signedArea.abs() - rawArea).abs() / rawArea, lessThan(0.08));
      expect(rawMaxTurn, greaterThan(1.4));
      expect(_maxTurnAngle(curve.samples), lessThan(0.45));
      expect(curve.toCubicPath().getBounds().isEmpty, isFalse);
    });

    test('Large territories remain smooth and bounded without reverting to jagged lines', () {
      const cols = 60, rows = 40;
      final grid = Uint8List(cols * rows);
      for (var y = 3; y < 37; y++) {
        for (var x = 4; x < 56; x++) {
          final dx = (x - 30) / 26.0, dy = (y - 20) / 17.0;
          if (dx * dx + dy * dy <= 1.0) grid[y * cols + x] = 1;
        }
      }
      final bounds = buildSmoothTerritoryPath(grid: grid, cols: cols, rows: rows, cellSize: 20.0, entityId: 1).getBounds();
      expect(bounds.width, greaterThan(900));
      expect(bounds.height, greaterThan(600));
    });

    test('Real countries (USA, Japan, Italy, UK, Singapore) generate valid aligned SmoothClosedCurves', () {
      for (final id in ['usa', 'jpn', 'ita', 'gbr', 'sgp']) {
        final g = db.getLocalGeometry(id);
        expect(g.curves, isNotEmpty);
        final arena = g.arenaCurves(GameEngine.worldSize);
        expect(arena.length, equals(g.curves.length));
        for (final c in arena) {
          expect(c.samples.length, greaterThan(20));
          expect(c.signedArea.abs(), greaterThan(100));
        }
      }
    });
  });

  group('Outer-boundary gliding physics', () {
    test('Glides smoothly along USA northern border with 1.15x-1.20x speed ramp and releases inward', () {
      final profile = PlayerProfile()..attachWorldDatabase(db);
      final engine = GameEngine(profile);
      engine.startMatch(countryId: 'usa');
      final p = engine.player!;
      final curve = engine.activeArenaCurves.first;

      final wideIdx = curve.samples.indexWhere((pt) => pt.dx > 850 && pt.dx < 1150 && pt.dy < 520);
      final qStart = curve.query(curve.samples[wideIdx >= 0 ? wideIdx : 0], knownInside: true);
      p.pos = qStart.closestPoint + qStart.inwardNormal * 16.0;
      p.glideCurveIndex = 0;
      p.glideBlend = 0.0;
      final pushOut = qStart.tangent * 0.65 - qStart.inwardNormal * 0.76;
      p.angle = math.atan2(pushOut.dy, pushOut.dx);
      engine.steerAngle = p.angle;

      var sawGlideBoost = false;
      for (var i = 0; i < 75; i++) {
        engine.tick(1 / 60);
        if (!p.alive) break;
        final curQ = curve.query(p.pos);
        expect(curQ.signedDistance, greaterThanOrEqualTo(GameEngine.boundaryClearance - 2.0));
        expect(p.currentSpeedMul, lessThanOrEqualTo(1.205));
        if (p.onBoundaryGlide && p.currentSpeedMul >= 1.145 && p.currentSpeedMul <= 1.205) {
          sawGlideBoost = true;
        }
        final liveQ = curve.query(p.pos, knownInside: true);
        final outDir = liveQ.tangent * 0.55 - liveQ.inwardNormal * 0.84;
        engine.steerAngle = math.atan2(outDir.dy, outDir.dx);
      }
      expect(sawGlideBoost, isTrue);

      final qNow = curve.query(p.pos, knownInside: true);
      engine.steerAngle = math.atan2(qNow.inwardNormal.dy, qNow.inwardNormal.dx);
      for (var i = 0; i < 65; i++) {
        engine.tick(1 / 60);
      }
      expect(p.onBoundaryGlide, isFalse);
      expect(p.currentSpeedMul, lessThan(1.06));
    });

    test('Interior captured territory border does NOT trigger outer-boundary gliding', () {
      final profile = PlayerProfile()..attachWorldDatabase(db);
      final engine = GameEngine(profile);
      engine.startMatch(countryId: 'usa');
      final p = engine.player!;
      for (var i = 0; i < 12; i++) {
        engine.steerAngle = 0.0;
        engine.tick(1 / 60);
      }
      expect(p.onBoundaryGlide, isFalse);
      expect(p.currentSpeedMul, lessThan(1.02));
    });
  });

  group('Liquid-paint capture & boost state machine', () {
    test('Loop capture spawns CapturePaintAnimation and cleans up on completion', () {
      final profile = PlayerProfile()..attachWorldDatabase(db);
      final engine = GameEngine(profile);
      engine.startMatch(countryId: 'usa');
      final p = engine.player!;
      final c = p.pos;
      p.trail
        ..clear()
        ..add(c + const Offset(20, 0))
        ..add(c + const Offset(110, 0))
        ..add(c + const Offset(110, 100))
        ..add(c + const Offset(20, 100));
      p.pos = c;
      engine.tick(1 / 60);
      expect(engine.captureAnims, isNotEmpty);
      final anim = engine.captureAnims.first;
      expect(anim.deltaBounds.isEmpty, isFalse);
      for (var i = 0; i < 55; i++) {
        engine.tick(1 / 60);
      }
      expect(engine.captureAnims.where((a) => a == anim), isEmpty);
    });

    test('Boost transitions cleanly through anticipation -> burst -> recovery -> ready', () {
      final profile = PlayerProfile()..attachWorldDatabase(db);
      final engine = GameEngine(profile);
      engine.startMatch(countryId: 'usa');
      final p = engine.player!;
      expect(p.boostPhase, BoostPhase.ready);
      expect(p.energy, equals(100));

      engine.triggerBoost();
      expect(p.boostPhase, BoostPhase.anticipation);
      expect(p.energy, lessThan(100));

      // Advance into anticipation squash
      engine.tick(0.04);
      expect(p.boostPhase, BoostPhase.anticipation);
      expect(p.boostScaleX, lessThan(1.0));

      // Advance into burst lunge
      for (var i = 0; i < 8; i++) {
        engine.tick(0.02);
      }
      expect(p.boostPhase, BoostPhase.burst);
      expect(p.boostScaleX, greaterThan(1.05));
      expect(p.currentSpeedMul, greaterThan(1.25));

      // Advance through recovery back to ready
      for (var i = 0; i < 50; i++) {
        engine.tick(0.02);
      }
      expect(p.boostPhase, BoostPhase.ready);
      expect(p.boostScaleX, closeTo(1.0, 0.05));
    });
  });

  group('Bot population scaling & UI navigation', () {
    test('Bot counts strictly honor Small (5-8), Medium (12-20), Large (30-40) excluding player', () {
      final small = db.countries.where((c) => c.sizeClass == 'small').toList();
      final medium = db.countries.where((c) => c.sizeClass == 'medium' || c.sizeClass == 'large').toList();
      final large = db.countries.where((c) => c.sizeClass == 'very_large' || c.sizeClass == 'massive').toList();
      expect(small, isNotEmpty);
      expect(medium, isNotEmpty);
      expect(large, isNotEmpty);

      for (final c in small) {
        expect(c.scaledBotCount, inInclusiveRange(5, 8), reason: '${c.id} small bot count');
      }
      for (final c in medium) {
        expect(c.scaledBotCount, inInclusiveRange(12, 20), reason: '${c.id} medium bot count');
      }
      for (final c in large) {
        expect(c.scaledBotCount, inInclusiveRange(30, 40), reason: '${c.id} large bot count');
      }

      final profile = PlayerProfile()..attachWorldDatabase(db);
      final engine = GameEngine(profile);
      engine.startMatch(countryId: 'sgp');
      expect(engine.aliveRivalsCount, inInclusiveRange(5, 8));
      engine.startMatch(countryId: 'usa');
      expect(engine.aliveRivalsCount, inInclusiveRange(30, 40));
    });

    testWidgets('ModeSelectSheet displays distinct mode cards and launches chosen mode', (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final profile = PlayerProfile()..attachWorldDatabase(db);
      final engine = GameEngine(profile);
      GameModeId? played;
      await tester.pumpWidget(MaterialApp(
        home: ModeSelectSheet(
          engine: engine,
          onClose: () {},
          onPlayMode: (m) => played = m,
        ),
      ));
      expect(find.text('WORLD CONQUEST'), findsOneWidget);
      expect(find.text('QUICK BLITZ'), findsOneWidget);
      expect(find.text('APEX SURVIVAL'), findsOneWidget);
      await tester.tap(find.text('QUICK BLITZ'));
      await tester.pump();
      expect(engine.activeMode, GameModeId.blitz);
      await tester.tap(find.text('PLAY NOW'));
      await tester.pump();
      expect(played, GameModeId.blitz);
    });
  });
}
