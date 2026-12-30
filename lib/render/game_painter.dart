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

    // Compute visible world rect for frustum culling (keeps 40-bot arenas at 60 FPS!)
    final halfW = (size.width * 0.5) / scale + 110.0;
    final halfH = (size.height * 0.5) / scale + 110.0;
    final visibleWorld = Rect.fromCenter(center: engine.camPos, width: halfW * 2, height: halfH * 2);

    // 3. The Active Country Landmass (unified Taubin + Catmull-Rom smooth spline!)
    final countryPath = _getCountryPath();
    final foamPulse = math.sin(t * 2.2) * 3.5;

    // Animated outer shallow turquoise halo
    canvas.drawPath(
      countryPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 64 + foamPulse * 1.4
        ..color = biome.coastalShallow.withValues(alpha: 0.48),
    );
    // Gentle shoreline foam ribbon
    canvas.drawPath(
      countryPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 34 + foamPulse
        ..color = Colors.white.withValues(alpha: 0.34),
    );
    // Warm sandy beach ring
    canvas.drawPath(
      countryPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 20
        ..color = biome.sandBeach,
    );
    // Layered 2.5D cliff extrusion
    canvas.save();
    canvas.translate(0, 17);
    canvas.drawPath(countryPath, Paint()..color = const Color(0x2E0F172A));
    canvas.restore();
    canvas.save();
    canvas.translate(0, 13);
    canvas.drawPath(countryPath, Paint()..color = biome.landShadow);
    canvas.restore();
    canvas.save();
    canvas.translate(0, 6.5);
    canvas.drawPath(countryPath, Paint()..color = Color.lerp(biome.landShadow, biome.landBase, 0.45)!);
    canvas.restore();

    // Sunlit country surface gradient fill
    final bounds = countryPath.getBounds();
    final landGrad = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [biome.landHighlight, biome.landBase],
    ).createShader(bounds);
    canvas.drawPath(countryPath, Paint()..shader = landGrad);

    canvas.save();
    canvas.clipPath(countryPath);
    canvas.drawPath(
      countryPath.shift(const Offset(2.5, 2.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 8.0
        ..color = Colors.white.withValues(alpha: 0.24),
    );

    // Persistent previously-conquered territory overlay
    if (!engine.permanentSmoothPath.getBounds().isEmpty) {
      canvas.drawPath(
        engine.permanentSmoothPath,
        Paint()..color = const Color(0xFF2E9BFF).withValues(alpha: 0.22),
      );
      canvas.drawPath(
        engine.permanentSmoothPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.8
          ..color = const Color(0xFF1B6EC2).withValues(alpha: 0.48),
      );
    }

    // Subtle etched country name watermark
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

    _drawMountain(canvas, Offset(bounds.left + bounds.width * 0.28, bounds.top + bounds.height * 0.24), biome.mountainBase, biome.mountainSnow);
    _drawPine(canvas, Offset(bounds.left + bounds.width * 0.72, bounds.top + bounds.height * 0.30), biome.treeColor);
    _drawPine(canvas, Offset(bounds.left + bounds.width * 0.66, bounds.top + bounds.height * 0.74), biome.treeColor);

    // 4. Smooth 2.5D Flowing Ribbon Territories (frustum-culled for 40-bot perf!)
    for (final ent in engine.entities) {
      if (!ent.alive || ent.smoothBounds.isEmpty || !ent.smoothBounds.overlaps(visibleWorld)) continue;
      final col = ent.color;
      final path = ent.smoothPath;

      canvas.save();
      canvas.translate(0, 9.5);
      canvas.drawPath(path, Paint()..color = const Color(0x280F172A));
      canvas.restore();
      canvas.save();
      canvas.translate(0, 7.5);
      canvas.drawPath(path, Paint()..color = col.deep);
      canvas.restore();
      canvas.save();
      canvas.translate(0, 3.8);
      canvas.drawPath(path, Paint()..color = Color.lerp(col.deep, col.fill, 0.50)!);
      canvas.restore();

      canvas.save();
      canvas.clipPath(path);
      final grad = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [col.light.withValues(alpha: 0.94), col.fill.withValues(alpha: 0.90)],
      ).createShader(ent.smoothBounds);
      canvas.drawRect(ent.smoothBounds, Paint()..shader = grad);
      drawTerritoryPattern(canvas, ent.smoothBounds, ent.patternId, col);
      canvas.drawPath(
        path.shift(const Offset(1.5, 1.5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 4.6
          ..color = Colors.white.withValues(alpha: 0.24),
      );
      canvas.restore();

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3.2
          ..color = col.rim.withValues(alpha: 0.90),
      );
    }

    // 4b. Liquid-Paint Capture Wave Animations (strictly inside awarded deltaPath!)
    for (final anim in engine.captureAnims) {
      if (!anim.deltaBounds.overlaps(visibleWorld)) continue;
      final rawP = anim.progress;
      final eased = 1.0 - math.pow(1.0 - rawP, 3.0).toDouble();
      final waveRadius = anim.maxRadius * eased;
      final settleAlpha = (1.0 - rawP).clamp(0.0, 1.0);

      canvas.save();
      canvas.clipPath(anim.deltaPath);
      final veilPath = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(anim.deltaBounds.inflate(8))
        ..addOval(Rect.fromCircle(center: anim.origin, radius: waveRadius));
      canvas.save();
      canvas.clipPath(veilPath);
      canvas.drawRect(anim.deltaBounds.inflate(10), Paint()..shader = landGrad);
      canvas.restore();

      final sheenGrad = RadialGradient(
        center: Alignment(
          ((anim.origin.dx - anim.deltaBounds.center.dx) / math.max(1.0, anim.deltaBounds.width * 0.5)).clamp(-2.0, 2.0),
          ((anim.origin.dy - anim.deltaBounds.center.dy) / math.max(1.0, anim.deltaBounds.height * 0.5)).clamp(-2.0, 2.0),
        ),
        radius: 1.4,
        colors: [
          Colors.white.withValues(alpha: 0.36 * settleAlpha),
          anim.lightColor.withValues(alpha: 0.20 * settleAlpha),
          Colors.transparent,
        ],
      ).createShader(anim.deltaBounds.inflate(16));
      canvas.drawCircle(anim.origin, waveRadius, Paint()..shader = sheenGrad);

      if (settleAlpha > 0.04) {
        canvas.drawCircle(
          anim.origin,
          waveRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9.0 * settleAlpha + 2.5
            ..color = Colors.white.withValues(alpha: 0.62 * settleAlpha)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
        );
        canvas.drawCircle(
          anim.origin,
          waveRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8
            ..color = anim.rimColor.withValues(alpha: 0.78 * settleAlpha),
        );
      }
      canvas.restore();

      if (settleAlpha > 0.06) {
        canvas.drawPath(
          anim.deltaPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 4.4 * settleAlpha + 1.2
            ..color = Colors.white.withValues(alpha: 0.50 * settleAlpha),
        );
      }
    }

    canvas.restore(); // End country surface clip

    // Crisp continuous navy-tinted coastline ink border
    canvas.drawPath(
      countryPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 5.0
        ..color = const Color(0xFF1F2436).withValues(alpha: 0.38),
    );

    // 5. Shockwaves & Capture Ripples
    for (final s in engine.shockwaves) {
      if (!visibleWorld.inflate(s.maxRadius).contains(s.pos)) continue;
      canvas.drawCircle(
        s.pos,
        s.radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.0
          ..color = s.color.withValues(alpha: (s.alpha * 0.68).clamp(0, 1)),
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

    // 8. Smooth Catmull-Rom Ribbon Trails
    for (final ent in engine.entities) {
      if (!ent.alive || ent.trail.isEmpty) continue;
      drawRibbonTrail(canvas, ent.trail, ent.pos, ent.trailId, ent.color, t);
    }

    // 9. Boost / Glide Motion Afterimages
    for (final a in engine.afterimages) {
      if (!visibleWorld.contains(a.pos)) continue;
      final f = (a.life / a.maxLife).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(a.pos.dx, a.pos.dy);
      canvas.rotate(a.angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-18, -11, 32, 22), const Radius.circular(11)),
        Paint()..color = a.color.withValues(alpha: f * 0.36),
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

    // 11. Entities (frustum-culled, player prominent & drawn last on top!)
    final lb = engine.getLeaderboard();
    final leaderId = lb.isNotEmpty ? lb.first.id : -1;
    final ordered = [...engine.entities]..sort((a, b) => a.isPlayer ? 1 : (b.isPlayer ? -1 : 0));

    for (final ent in ordered) {
      if (!ent.alive || (!ent.isPlayer && !visibleWorld.contains(ent.pos))) continue;
      final renderR = ent.isPlayer ? GameEngine.playerRenderRadius : GameEngine.botRenderRadius;
      final runBob = math.sin(ent.runPhase * 2.2) * (ent.isPlayer ? 2.4 : 1.6);

      canvas.save();
      canvas.translate(ent.pos.dx, ent.pos.dy);

      // Subtle high-visibility halo under player character (independent of collision!)
      if (ent.isPlayer) {
        final ringPulse = 0.5 + 0.5 * math.sin(t * 3.5);
        canvas.drawCircle(
          Offset.zero,
          renderR + 6 + ringPulse * 2.0,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2
            ..color = Colors.white.withValues(alpha: 0.78),
        );
        canvas.drawCircle(
          Offset.zero,
          renderR + 8 + ringPulse * 2.0,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = ent.color.deep.withValues(alpha: 0.55),
        );
      }

      // Shield & freeze status rings
      if (ent.shieldTimer > 0) {
        final sp = 0.5 + 0.5 * math.sin(t * 7);
        canvas.drawCircle(Offset.zero, renderR + 9 + sp * 2.5, Paint()..color = const Color(0x28F59E0B));
        canvas.drawCircle(
          Offset.zero,
          renderR + 9 + sp * 2.5,
          Paint()..style = PaintingStyle.stroke..strokeWidth = 3.5..color = const Color(0xFFF59E0B),
        );
      }
      if (ent.freezeTimer > 0) {
        canvas.drawCircle(
          Offset.zero,
          renderR + 7,
          Paint()..style = PaintingStyle.stroke..strokeWidth = 3.5..color = const Color(0xFF38BDF8),
        );
      }

      // Outer-boundary glide & boost directional speed streaks
      final streakStrength = math.max(ent.glideBlend * 0.75, ent.boostIntensity);
      if (streakStrength > 0.20) {
        canvas.save();
        canvas.rotate(ent.angle);
        final sa = (streakStrength * 0.80).clamp(0.0, 0.80);
        final spPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.8 + ent.boostIntensity * 1.4
          ..color = Colors.white.withValues(alpha: sa);
        final off = (t * (90 + ent.boostIntensity * 110)) % 14;
        final len = 14.0 + ent.boostIntensity * 18.0;
        canvas.drawLine(Offset(-renderR - off, -13), Offset(-renderR - off - len, -13), spPaint);
        canvas.drawLine(Offset(-renderR - off * 0.75, 13), Offset(-renderR - off * 0.75 - len, 13), spPaint);
        if (ent.boostIntensity > 0.30) {
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: renderR + 7),
            -0.85,
            1.70,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = 4.0
              ..color = ent.color.light.withValues(alpha: sa),
          );
        }
        canvas.restore();
      }

      // 2.5D character sprite with velocity-synced bob, turning lean & boost anticipation/stretch!
      canvas.save();
      canvas.translate(0, runBob);
      canvas.rotate(ent.angle + ent.turnLean * 0.14);
      drawSkinPuck(
        canvas,
        ent.skinId,
        ent.color,
        radius: renderR,
        time: t,
        squash: ent.squash,
        blink: ent.blinking,
        scaleX: ent.boostScaleX,
        scaleY: ent.boostScaleY,
      );
      canvas.restore();

      // Leader Crown floating above #1
      if (ent.id == leaderId) {
        _drawStarText(canvas, Offset(0, -renderR - 18), '👑', 19, Colors.white);
      }

      // Crisp rounded nameplate pill
      final namePainter = TextPainter(
        text: TextSpan(
          text: ent.name,
          style: TextStyle(
            fontSize: ent.isPlayer ? 13.0 : 11.0,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF0F172A),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pillY = renderR + 15;
      final pill = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, pillY), width: namePainter.width + 14, height: 18),
        const Radius.circular(9),
      );
      canvas.drawRRect(pill, Paint()..color = Colors.white.withValues(alpha: ent.isPlayer ? 0.96 : 0.78));
      namePainter.paint(canvas, Offset(-namePainter.width / 2, pillY - namePainter.height / 2));

      canvas.restore();
    }

    // 12. Particles (frustum-culled)
    for (final pt in engine.particles) {
      if (!visibleWorld.contains(pt.pos)) continue;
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

    // Subtle screen-space radial speed lines during player boost bursts!
    if (p != null && p.alive && p.boostIntensity > 0.25 && engine.phase == MatchPhase.playing) {
      final speedAlpha = ((p.boostIntensity - 0.25) * 0.32).clamp(0.0, 0.24);
      final linePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.4
        ..color = Colors.white.withValues(alpha: speedAlpha);
      final cx = size.width * 0.5;
      final cy = size.height * 0.5;
      final maxR = math.sqrt(cx * cx + cy * cy);
      for (var i = 0; i < 12; i++) {
        final ang = (i * math.pi * 2 / 12) + math.sin(t * 9 + i) * 0.05;
        final r0 = maxR * (0.68 + ((t * 3 + i * 0.17) % 0.14));
        final r1 = maxR * 1.02;
        canvas.drawLine(
          Offset(cx + math.cos(ang) * r0, cy + math.sin(ang) * r0),
          Offset(cx + math.cos(ang) * r1, cy + math.sin(ang) * r1),
          linePaint,
        );
      }
    }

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
