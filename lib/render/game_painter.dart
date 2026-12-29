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
  String? _cachedCountryId;
  Path? _cachedCountryPath;

  GamePainter(this.engine) : super(repaint: null);

  Path _getCountryPath() {
    final id = engine.activeCountryId;
    if (_cachedCountryId != id || _cachedCountryPath == null) {
      _cachedCountryId = id;
      final db = engine.profile.worldDb;
      _cachedCountryPath = db != null
          ? db.buildLocalArenaPath(id, GameEngine.worldSize)
          : buildCountryPath(id, GameEngine.worldSize);
    }
    return _cachedCountryPath!;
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

    // 2. Rounded Illustrated Ocean Board
    final boardRect = RRect.fromRectAndRadius(
      Offset.zero & world,
      const Radius.circular(64),
    );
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
    for (var i = 0; i < 20; i++) {
      final wx = ((i * 211 + t * 14) % (world.width - 100)) + 50;
      final wy = ((i * 149) % (world.height - 100)) + 50;
      final wp = Path()
        ..moveTo(wx - 22, wy)
        ..quadraticBezierTo(wx - 11, wy - 6, wx, wy)
        ..quadraticBezierTo(wx + 11, wy + 6, wx + 22, wy);
      canvas.drawPath(wp, wavePaint);
    }

    _drawCompassRose(canvas, Offset(world.width * 0.12, world.height * 0.80), 48, t);

    // 3. The Active Country Landmass (Natural Earth 50m authoritative geometry!)
    final countryPath = _getCountryPath();

    // Shallow turquoise coastal halo
    canvas.drawPath(
      countryPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 58
        ..color = biome.coastalShallow.withValues(alpha: 0.55),
    );
    // Warm sandy beach ring
    canvas.drawPath(
      countryPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 22
        ..color = biome.sandBeach,
    );
    // 3D cliff thickness
    canvas.save();
    canvas.translate(0, 14);
    canvas.drawPath(countryPath, Paint()..color = biome.landShadow);
    canvas.restore();

    // Sunlit country surface gradient fill
    final bounds = countryPath.getBounds();
    final landGrad = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [biome.landHighlight, biome.landBase],
    ).createShader(bounds);
    canvas.drawPath(countryPath, Paint()..shader = landGrad);

    // Persistent previously-conquered territory overlay (clipped cleanly to country!)
    if (!engine.permanentSmoothPath.getBounds().isEmpty) {
      canvas.save();
      canvas.clipPath(countryPath);
      canvas.drawPath(
        engine.permanentSmoothPath,
        Paint()..color = const Color(0xFF2E9BFF).withValues(alpha: 0.24),
      );
      canvas.drawPath(
        engine.permanentSmoothPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..color = const Color(0xFF1B6EC2).withValues(alpha: 0.55),
      );
      canvas.restore();
    }

    // Subtle etched coastline ink border
    canvas.drawPath(
      countryPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 5.5
        ..color = const Color(0xFF1F2436).withValues(alpha: 0.35),
    );

    // Subtle country name watermark etched inside center of landmass
    final tp = TextPainter(
      text: TextSpan(
        text: engine.activeCountryName.toUpperCase(),
        style: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w900,
          letterSpacing: 5.0,
          color: const Color(0xFF1F2436).withValues(alpha: 0.11),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(bounds.center.dx - tp.width / 2, bounds.center.dy - tp.height / 2));

    // Tiny decorative border pine/mountain hints safely inside coastal rim
    _drawMountain(canvas, Offset(bounds.left + bounds.width * 0.28, bounds.top + bounds.height * 0.24), biome.mountainBase, biome.mountainSnow);
    _drawPine(canvas, Offset(bounds.left + bounds.width * 0.72, bounds.top + bounds.height * 0.30), biome.treeColor);
    _drawPine(canvas, Offset(bounds.left + bounds.width * 0.66, bounds.top + bounds.height * 0.74), biome.treeColor);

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

bool phaseShowsCrown(GameEngine engine) => engine.phase == MatchPhase.playing;

/// Renders the circular navy-outlined live World Minimap in the top-right HUD.
class MinimapPainter extends CustomPainter {
  final GameEngine engine;
  MinimapPainter(this.engine);

  @override
  void paint(Canvas canvas, Size size) {
    final biome = engine.profile.biome;
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2;
    final clip = Path()..addOval(Rect.fromCircle(center: center, radius: r - 2));

    canvas.save();
    canvas.clipPath(clip);
    canvas.drawRect(Offset.zero & size, Paint()..color = biome.oceanDeep);

    final sx = size.width / GameEngine.worldW;
    final sy = size.height / GameEngine.worldH;
    canvas.scale(sx, sy);

    final db = engine.profile.worldDb;
    // Exact active country silhouette (shared source with World Map!)
    final mapPath = db != null
        ? db.buildLocalArenaPath(engine.activeCountryId, GameEngine.worldSize)
        : buildCountryPath(engine.activeCountryId, GameEngine.worldSize);
    canvas.drawPath(mapPath, Paint()..color = biome.landBase);
    if (!engine.permanentSmoothPath.getBounds().isEmpty) {
      canvas.drawPath(
        engine.permanentSmoothPath,
        Paint()..color = const Color(0xFF2E9BFF).withValues(alpha: 0.45),
      );
    }

    // Smooth colored empire blobs
    for (final e in engine.entities) {
      if (!e.alive || e.smoothBounds.isEmpty) continue;
      canvas.drawPath(e.smoothPath, Paint()..color = e.color.fill);
    }

    // Player marker
    final p = engine.player;
    if (p != null && p.alive) {
      canvas.drawCircle(p.pos, 72, Paint()..color = const Color(0xFFFFF8EE));
      canvas.drawCircle(p.pos, 48, Paint()..color = p.color.fill);
    }
    canvas.restore();

    // Thick deep-navy ink border + inner cream rim
    canvas.drawCircle(center, r - 2, Paint()..style = PaintingStyle.stroke..strokeWidth = 4.2..color = const Color(0xFFFFF8EE));
    canvas.drawCircle(center, r - 1, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.8..color = const Color(0xFF1F2436));
  }

  @override
  bool shouldRepaint(covariant MinimapPainter oldDelegate) => true;
}

/// Sunlit circular stone-and-grass podium showcase matching Home, Heroes & Victory screens!
class PodiumPreviewPainter extends CustomPainter {
  final EmpireColor color;
  final String skinId;
  final String patternId;
  final String trailId;
  final double time;
  final bool showBackdrop;
  final bool victoryPose;

  PodiumPreviewPainter({
    required this.color,
    required this.skinId,
    required this.patternId,
    required this.trailId,
    required this.time,
    this.showBackdrop = true,
    this.victoryPose = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (showBackdrop) {
      final bg = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0xFFBCEBF5), Color(0xFF83D3EA)],
      ).createShader(Offset.zero & size);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(22)),
        Paint()..shader = bg,
      );
      // Soft rolling green hill
      final hill = Path()
        ..moveTo(0, size.height * 0.72)
        ..quadraticBezierTo(size.width * 0.5, size.height * 0.56, size.width, size.height * 0.72)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(hill, Paint()..color = const Color(0xFF96D678));
    }

    final cx = size.width * 0.5;
    final py = size.height * 0.73;
    final rx = (size.width * 0.38).clamp(52.0, 118.0);
    final ry = rx * 0.32;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, py + 15), width: rx * 2.12, height: ry * 2.12),
      Paint()..color = const Color(0x301F2436),
    );
    // Stone base ring
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, py + 11), width: rx * 2.0, height: ry * 2.0),
      Paint()..color = const Color(0xFFB5B0A4),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, py + 11), width: rx * 2.0, height: ry * 2.0),
      Paint()..style = PaintingStyle.stroke..strokeWidth = 2.6..color = const Color(0xFF1F2436),
    );
    // Stone top rim
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, py), width: rx * 2.0, height: ry * 2.0),
      Paint()..color = const Color(0xFFD8D3C8),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, py), width: rx * 2.0, height: ry * 2.0),
      Paint()..style = PaintingStyle.stroke..strokeWidth = 2.6..color = const Color(0xFF1F2436),
    );
    // Inner lush grass disc
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, py), width: rx * 1.72, height: ry * 1.56),
      Paint()..color = const Color(0xFF9FE07A),
    );

    // Character sprite standing upright with subtle idle/victory bounce
    final bounce = victoryPose ? math.sin(time * 5.2).abs() * 6 : math.sin(time * 2.8) * 2.2;
    final spriteR = (size.shortestSide * 0.25).clamp(24.0, 56.0);
    canvas.save();
    canvas.translate(cx, py - spriteR * 0.72 - bounce);
    drawSkinPuck(
      canvas,
      skinId,
      color,
      radius: spriteR,
      time: time,
      squash: victoryPose ? (math.sin(time * 5.2) * 0.14).clamp(0, 1) : math.sin(time * 2.8) * 0.08,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PodiumPreviewPainter oldDelegate) => true;
}
