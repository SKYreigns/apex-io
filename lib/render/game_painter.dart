import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../data/catalog.dart';
import '../data/world_map.dart';
import '../engine/game_engine.dart';
import 'skin_painter.dart';

/// Sunlit Tabletop World Atlas + Smooth 3D Clay Territory Renderer.
class GamePainter extends CustomPainter {
  final GameEngine engine;
  final math.Random _shakeRng = math.Random();
  List<Path>? _cachedContinents;

  GamePainter(this.engine) : super(repaint: null);

  List<Path> _getContinentPaths() {
    _cachedContinents ??= kContinents
        .map((c) => c.buildSmoothPath(GameEngine.worldSize))
        .toList();
    return _cachedContinents!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final biome = engine.profile.biome;
    final world = GameEngine.worldSize;
    final t = engine.time;

    // 1. Deep ocean outer viewport frame
    final outerGrad = RadialGradient(
      center: Alignment.center,
      radius: 1.0,
      colors: [biome.oceanMid, biome.frameColor],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..shader = outerGrad);

    canvas.save();
    final sx = engine.shake > 0 ? (_shakeRng.nextDouble() - 0.5) * engine.shake * 2.0 : 0.0;
    final sy = engine.shake > 0 ? (_shakeRng.nextDouble() - 0.5) * engine.shake * 2.0 : 0.0;
    final baseScale = math.max(size.width / 1080, size.height / 720);
    final scale = engine.camZoom * baseScale.clamp(0.68, 1.38);

    canvas.translate(size.width / 2 + sx, size.height / 2 + sy);
    canvas.scale(scale);
    canvas.translate(-engine.camPos.dx, -engine.camPos.dy);

    // 2. Rounded Illustrated World Atlas Ocean Board
    final boardRect = RRect.fromRectAndRadius(
      Offset.zero & world,
      const Radius.circular(64),
    );
    // Board 3D drop edge
    canvas.drawRRect(
      boardRect.shift(const Offset(0, 20)),
      Paint()..color = biome.frameColor.withValues(alpha: 0.72),
    );
    canvas.save();
    canvas.clipRRect(boardRect);

    final seaGrad = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [biome.oceanMid, biome.oceanDeep],
    ).createShader(Offset.zero & world);
    canvas.drawRect(Offset.zero & world, Paint()..shader = seaGrad);

    // Subtle animated wave crests & latitude/longitude graticule
    final gridPaint = Paint()
      ..color = biome.gridTint
      ..strokeWidth = 1.4;
    for (var x = 180.0; x < world.width; x += 180) {
      canvas.drawLine(Offset(x, 0), Offset(x, world.height), gridPaint);
    }
    for (var y = 180.0; y < world.height; y += 180) {
      canvas.drawLine(Offset(0, y), Offset(world.width, y), gridPaint);
    }

    final wavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6
      ..color = Colors.white.withValues(alpha: 0.16);
    for (var i = 0; i < 24; i++) {
      final wx = ((i * 211 + t * 14) % (world.width - 100)) + 50;
      final wy = ((i * 149) % (world.height - 100)) + 50;
      final wp = Path()
        ..moveTo(wx - 22, wy)
        ..quadraticBezierTo(wx - 11, wy - 6, wx, wy)
        ..quadraticBezierTo(wx + 11, wy + 6, wx + 22, wy);
      canvas.drawPath(wp, wavePaint);
    }

    // Ornate Atlas Compass Rose in the Atlantic Ocean
    _drawCompassRose(canvas, Offset(world.width * 0.40, world.height * 0.71), 54, t);

    // 3. Hand-Illustrated Continents & Islands
    final paths = _getContinentPaths();
    for (var i = 0; i < kContinents.length; i++) {
      final c = kContinents[i];
      final path = paths[i];

      // Shallow turquoise coastal halo glow
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 42
          ..color = biome.coastalShallow.withValues(alpha: 0.55),
      );
      // Warm sandy beach ring
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 14
          ..color = biome.sandBeach,
      );
      // 3D continent cliff shadow thickness
      canvas.save();
      canvas.translate(0, 9);
      canvas.drawPath(path, Paint()..color = biome.landShadow);
      canvas.restore();

      // Sunlit emerald landmass gradient fill
      final bounds = path.getBounds();
      final landGrad = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [biome.landHighlight, biome.landBase],
      ).createShader(bounds);
      canvas.drawPath(path, Paint()..shader = landGrad);

      // Stylized tiny mountains
      for (final mp in c.mountains) {
        _drawMountain(
          canvas,
          Offset(mp.dx * world.width, mp.dy * world.height),
          biome.mountainBase,
          biome.mountainSnow,
        );
      }
      // Stylized pine forest clusters
      for (final tp in c.trees) {
        _drawPine(
          canvas,
          Offset(tp.dx * world.width, tp.dy * world.height),
          biome.treeColor,
        );
      }
    }

    // Tropical ocean islets
    for (final islet in kOceanIslets) {
      final p = Offset(islet.dx * world.width, islet.dy * world.height);
      canvas.drawCircle(p, 24, Paint()..color = biome.coastalShallow.withValues(alpha: 0.55));
      canvas.drawCircle(p, 12, Paint()..color = biome.sandBeach);
      canvas.drawCircle(p, 8, Paint()..color = biome.landBase);
    }

    // Subtle continent labels etched onto map
    for (final c in kContinents) {
      if (c.label.isEmpty) continue;
      final conquered = engine.activeMatchRegions.contains(c.regionId);
      final tp = TextPainter(
        text: TextSpan(
          text: conquered ? '★ ${c.label}' : c.label,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 3.0,
            color: (biome.darkUI ? Colors.white : const Color(0xFF1E3A2F)).withValues(alpha: conquered ? 0.85 : 0.34),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pos = Offset(c.labelPos.dx * world.width - tp.width / 2, c.labelPos.dy * world.height - tp.height / 2);
      tp.paint(canvas, pos);
    }

    // 4. Smooth 3D-Extruded Glossy Territory Islands (Marching-Squares + Chaikin!)
    for (final ent in engine.entities) {
      if (!ent.alive || ent.smoothBounds.isEmpty) continue;
      final col = ent.color;
      final path = ent.smoothPath;

      // Soft ambient drop shadow
      canvas.save();
      canvas.translate(0, 11);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0x300F172A)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.restore();

      // Thick 3D clay wall extrusion
      canvas.save();
      canvas.translate(0, 9);
      canvas.drawPath(path, Paint()..color = col.deep);
      canvas.restore();
      canvas.save();
      canvas.translate(0, 4.5);
      canvas.drawPath(path, Paint()..color = Color.lerp(col.deep, col.fill, 0.45)!);
      canvas.restore();

      // Glossy top surface (slightly translucent so continent texture subtly shines through!)
      canvas.save();
      canvas.clipPath(path);
      final grad = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          col.light.withValues(alpha: 0.92),
          col.fill.withValues(alpha: 0.88),
        ],
      ).createShader(ent.smoothBounds);
      canvas.drawRect(ent.smoothBounds, Paint()..shader = grad);

      // Seamless skin pattern overlay
      drawTerritoryPattern(canvas, ent.smoothBounds, ent.patternId, col);
      canvas.restore();

      // Crisp specular outer rim
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 3.2
          ..color = col.rim.withValues(alpha: 0.88),
      );
    }

    // 5. Shockwaves & Capture Ripples
    for (final s in engine.shockwaves) {
      canvas.drawCircle(
        s.pos,
        s.radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.0
          ..color = s.color.withValues(alpha: s.alpha.clamp(0, 1)),
      );
    }

    // 6. Gold Capital Beacons
    for (final b in engine.beacons) {
      final pulse = 0.5 + 0.5 * math.sin(t * 4 + b.pulse);
      canvas.drawCircle(
        b.pos,
        36 + pulse * 8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6
          ..color = const Color(0xFFFACC15).withValues(alpha: 0.45 + pulse * 0.45),
      );
      canvas.drawCircle(b.pos, 24, Paint()..color = const Color(0xFFFDE047).withValues(alpha: 0.25));
      canvas.drawCircle(b.pos, 16, Paint()..color = const Color(0xFFF59E0B));
      canvas.drawCircle(b.pos, 16, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = Colors.white);
      _drawStarText(canvas, b.pos, '★', 18, Colors.white);
    }

    // 7. Warp Recall Grapple Beam
    final p = engine.player;
    if (p != null && p.alive && p.recalling && p.recallTarget != null) {
      canvas.drawLine(
        p.pos,
        p.recallTarget!,
        Paint()
          ..color = const Color(0xFFC084FC)
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      );
    }

    // 8. Smooth 3D Ribbon Trails
    for (final ent in engine.entities) {
      if (!ent.alive || ent.trail.isEmpty) continue;
      drawRibbonTrail(canvas, ent.trail, ent.pos, ent.trailId, ent.color, t);
    }

    // 9. Dash Afterimages
    for (final a in engine.afterimages) {
      canvas.save();
      canvas.translate(a.pos.dx, a.pos.dy);
      canvas.rotate(a.angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-14, -13, 28, 26), const Radius.circular(9)),
        Paint()..color = a.color.withValues(alpha: (a.life / a.maxLife) * 0.42),
      );
      canvas.restore();
    }

    // 10. Power-Ups
    for (final pu in engine.powerUps) {
      final bob = math.sin(t * 4.2 + pu.bobPhase) * 5;
      final pos = pu.pos + Offset(0, bob);
      canvas.drawCircle(pos + const Offset(0, 6), 19, Paint()..color = const Color(0x280F172A));
      canvas.drawCircle(pos, 23, Paint()..color = pu.color.withValues(alpha: 0.28));
      canvas.drawCircle(pos, 17, Paint()..color = pu.color);
      canvas.drawCircle(pos, 17, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = Colors.white);
      _drawStarText(canvas, pos, pu.icon, 16, Colors.white);
    }

    // 11. Entities (Player rendered last on top!)
    final lb = engine.getLeaderboard();
    final leaderId = lb.isNotEmpty ? lb.first.id : -1;
    final ordered = [...engine.entities]..sort((a, b) => a.isPlayer ? 1 : (b.isPlayer ? -1 : 0));

    for (final ent in ordered) {
      if (!ent.alive) continue;
      canvas.save();
      canvas.translate(ent.pos.dx, ent.pos.dy);

      // Shield bubble
      if (ent.shieldTimer > 0) {
        final sp = 0.5 + 0.5 * math.sin(t * 7);
        canvas.drawCircle(Offset.zero, 28 + sp * 2.5, Paint()..color = const Color(0x28F59E0B));
        canvas.drawCircle(
          Offset.zero,
          28 + sp * 2.5,
          Paint()..style = PaintingStyle.stroke..strokeWidth = 3.5..color = const Color(0xFFF59E0B),
        );
      }
      // Freeze crystal ring
      if (ent.freezeTimer > 0) {
        canvas.drawCircle(
          Offset.zero,
          26,
          Paint()..style = PaintingStyle.stroke..strokeWidth = 3.5..color = const Color(0xFF38BDF8),
        );
      }

      canvas.save();
      canvas.rotate(ent.angle);
      drawSkinPuck(canvas, ent.skinId, ent.color, radius: 19, time: t, squash: ent.squash, blink: ent.blinking);
      canvas.restore();

      // Leader Crown floating above #1
      if (ent.id == leaderId) {
        _drawStarText(canvas, const Offset(0, -34), '👑', 19, Colors.white);
      }

      // Crisp rounded nameplate pill
      final namePainter = TextPainter(
        text: TextSpan(
          text: ent.name,
          style: TextStyle(
            fontSize: ent.isPlayer ? 12.5 : 11.5,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pill = RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, 32), width: namePainter.width + 14, height: 18),
        const Radius.circular(9),
      );
      canvas.drawRRect(pill, Paint()..color = Colors.white.withValues(alpha: ent.isPlayer ? 0.94 : 0.78));
      namePainter.paint(canvas, Offset(-namePainter.width / 2, 32 - namePainter.height / 2));

      canvas.restore();
    }

    // 12. Particles
    for (final pt in engine.particles) {
      canvas.drawCircle(
        pt.pos,
        pt.radius * (pt.life / pt.maxLife).clamp(0.2, 1.0),
        Paint()..color = pt.color.withValues(alpha: (pt.life / pt.maxLife).clamp(0, 1)),
      );
    }

    // 13. Floating Popups
    for (final pop in engine.popups) {
      final alpha = (pop.life / pop.maxLife).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: pop.text,
          style: TextStyle(
            fontSize: 18 * pop.scale,
            fontWeight: FontWeight.w900,
            color: Colors.white.withValues(alpha: alpha),
            shadows: [
              Shadow(color: pop.color.withValues(alpha: alpha), offset: const Offset(0, 2), blurRadius: 0),
              Shadow(color: const Color(0x880F172A).withValues(alpha: alpha), blurRadius: 6),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pop.pos - Offset(tp.width / 2, tp.height / 2));
    }

    canvas.restore(); // End world board clip

    // Crisp golden-white Atlas board border frame
    canvas.drawRRect(
      boardRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = Colors.white.withValues(alpha: 0.48),
    );
    canvas.restore();

    // Subtle danger edge vignette when rival approaches exposed trail
    if (engine.dangerLevel > 0.06) {
      final vig = RadialGradient(
        radius: 0.85,
        colors: [
          Colors.transparent,
          const Color(0xFFEF4444).withValues(alpha: (engine.dangerLevel * 0.42).clamp(0, 0.42)),
        ],
      ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, Paint()..shader = vig);
    }
  }

  void _drawMountain(Canvas canvas, Offset p, Color base, Color snow) {
    final m = Path()
      ..moveTo(p.dx - 18, p.dy + 10)
      ..lineTo(p.dx, p.dy - 14)
      ..lineTo(p.dx + 18, p.dy + 10)
      ..close();
    canvas.drawPath(m, Paint()..color = base);
    final cap = Path()
      ..moveTo(p.dx - 7.5, p.dy - 4)
      ..lineTo(p.dx, p.dy - 14)
      ..lineTo(p.dx + 7.5, p.dy - 4)
      ..lineTo(p.dx + 2, p.dy - 1)
      ..lineTo(p.dx - 3, p.dy - 2)
      ..close();
    canvas.drawPath(cap, Paint()..color = snow);
  }

  void _drawPine(Canvas canvas, Offset p, Color col) {
    canvas.drawCircle(p + const Offset(0, 4), 8, Paint()..color = const Color(0x220F172A));
    canvas.drawCircle(p, 8, Paint()..color = col);
    canvas.drawCircle(p + const Offset(-2, -2), 4.5, Paint()..color = Colors.white.withValues(alpha: 0.16));
  }

  void _drawCompassRose(Canvas canvas, Offset c, double r, double t) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = Colors.white.withValues(alpha: 0.25);
    canvas.drawCircle(Offset.zero, r, ring);
    canvas.drawCircle(Offset.zero, r * 0.72, ring);
    canvas.rotate(math.sin(t * 0.35) * 0.04);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      canvas.save();
      canvas.rotate(a);
      final p = Path()
        ..moveTo(0, -r * 0.92)
        ..lineTo(7, 0)
        ..lineTo(0, -10)
        ..lineTo(-7, 0)
        ..close();
      canvas.drawPath(p, Paint()..color = Colors.white.withValues(alpha: i == 0 ? 0.38 : 0.2));
      canvas.restore();
    }
    canvas.restore();
  }

  void _drawStarText(Canvas canvas, Offset center, String text, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.bold)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => true;
}

/// Renders the smooth rounded live World Minimap in the HUD.
class MinimapPainter extends CustomPainter {
  final GameEngine engine;
  MinimapPainter(this.engine);

  @override
  void paint(Canvas canvas, Size size) {
    final biome = engine.profile.biome;
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(Offset.zero & size, Paint()..color = biome.oceanDeep);

    final sx = size.width / GameEngine.worldW;
    final sy = size.height / GameEngine.worldH;
    canvas.scale(sx, sy);

    // Subtle continents silhouette
    for (final c in kContinents) {
      canvas.drawPath(c.buildSmoothPath(GameEngine.worldSize), Paint()..color = biome.landBase.withValues(alpha: 0.48));
    }

    // Smooth colored empire blobs
    for (final e in engine.entities) {
      if (!e.alive || e.smoothBounds.isEmpty) continue;
      canvas.drawPath(e.smoothPath, Paint()..color = e.color.fill);
    }

    // Gold beacons
    for (final b in engine.beacons) {
      canvas.drawCircle(b.pos, 48, Paint()..color = const Color(0xFFFACC15));
    }

    // Player dot
    final p = engine.player;
    if (p != null && p.alive) {
      canvas.drawCircle(p.pos, 64, Paint()..color = Colors.white);
      canvas.drawCircle(p.pos, 42, Paint()..color = p.color.fill);
    }
    canvas.restore();

    canvas.drawRRect(
      rr,
      Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant MinimapPainter oldDelegate) => true;
}

/// Animated 3D Podium Showcase used in the Lobby & Armory Locker!
class PodiumPreviewPainter extends CustomPainter {
  final EmpireColor color;
  final String skinId;
  final String patternId;
  final String trailId;
  final double time;

  PodiumPreviewPainter({
    required this.color,
    required this.skinId,
    required this.patternId,
    required this.trailId,
    required this.time,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bg = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [const Color(0xFF4FB6FF), const Color(0xFF1E7BC4)],
    ).createShader(Offset.zero & size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)),
      Paint()..shader = bg,
    );

    // Smooth 3D podium island
    final islandRect = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.66),
      width: size.width * 0.82,
      height: size.height * 0.36,
    );
    final island = RRect.fromRectAndRadius(islandRect, const Radius.circular(28));
    canvas.drawRRect(island.shift(const Offset(0, 10)), Paint()..color = color.deep);
    canvas.save();
    canvas.clipRRect(island);
    canvas.drawRect(islandRect, Paint()..color = color.fill);
    drawTerritoryPattern(canvas, islandRect, patternId, color);
    canvas.restore();
    canvas.drawRRect(island, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = color.rim);

    // Animated ribbon trail
    final head = Offset(size.width * 0.56, size.height * 0.45 + math.sin(time * 2.6) * 5);
    drawRibbonTrail(
      canvas,
      [
        Offset(size.width * 0.16, size.height * 0.68),
        Offset(size.width * 0.34, size.height * 0.54 + math.sin(time * 2.6 - 0.8) * 5),
        Offset(size.width * 0.46, size.height * 0.47 + math.cos(time * 2.6) * 4),
      ],
      head,
      trailId,
      color,
      time,
    );

    // Glossy bouncing skin puck
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.rotate(math.sin(time * 1.6) * 0.18);
    drawSkinPuck(canvas, skinId, color, radius: 34, time: time, squash: (math.sin(time * 3.4) * 0.25).clamp(0, 1));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PodiumPreviewPainter oldDelegate) => true;
}
