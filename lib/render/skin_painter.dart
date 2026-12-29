import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../data/catalog.dart';

/// Draws silky 3D toy-studio character pucks for all 10 custom skins.
void drawSkinPuck(
  Canvas canvas,
  String skinId,
  EmpireColor col, {
  double radius = 18,
  double time = 0,
  double squash = 0,
  bool blink = false,
}) {
  canvas.save();
  final sx = 1.0 + squash * 0.14;
  final sy = 1.0 - squash * 0.11;
  final s = radius / 18.0;
  canvas.scale(s * sx, s * sy);

  // Glossy extruded 3D clay body side thickness
  final bodyRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-16, -15, 32, 30),
    Radius.circular(skinId == 'cube' ? 11 : (skinId == 'astro' || skinId == 'galaxy' ? 16 : 10)),
  );
  final deepRect = bodyRect.shift(const Offset(0, 4.5));

  // Soft base contact shadow
  canvas.drawOval(
    const Rect.fromLTWH(-17, -11, 34, 31),
    Paint()..color = const Color(0x360F172A)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );

  // Extruded bottom thickness
  canvas.drawRRect(deepRect, Paint()..color = col.deep);

  // Main surface gradient
  final grad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [col.light, col.fill, col.deep],
    stops: const [0.0, 0.55, 1.0],
  ).createShader(bodyRect.outerRect);

  final rimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6
    ..color = Colors.white;

  // Skin-specific silhouettes & accessories
  switch (skinId) {
    case 'ninja':
      // Flowing headband scarf tails behind puck
      final wave = math.sin(time * 9) * 3.5;
      final scarf = Path()
        ..moveTo(-14, -7)
        ..quadraticBezierTo(-24, -12 + wave, -30, -5 + wave * 1.2)
        ..lineTo(-27, 0 + wave)
        ..lineTo(-14, -2)
        ..close();
      canvas.drawPath(scarf, Paint()..color = col.fill);
      final scarf2 = Path()
        ..moveTo(-14, 1)
        ..quadraticBezierTo(-25, 4 - wave, -31, 10 - wave * 0.8)
        ..lineTo(-25, 13)
        ..lineTo(-14, 7)
        ..close();
      canvas.drawPath(scarf2, Paint()..color = col.deep);
      canvas.drawRRect(bodyRect, Paint()..color = const Color(0xFF1E293B));
      canvas.drawRRect(bodyRect, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.6..color = col.light);
      // Ninja eye slit
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(1, -9, 13, 18), const Radius.circular(5)),
        Paint()..color = const Color(0xFFFDE68A),
      );
      _drawEyes(canvas, 7.5, 0, blink: blink, eyeColor: const Color(0xFF0F172A));
      break;

    case 'fox':
      _drawEar(canvas, const Offset(-8, -14), const Offset(-17, -25), const Offset(2, -14), col.fill, col.light);
      _drawEar(canvas, const Offset(-8, 14), const Offset(-17, 25), const Offset(2, 14), col.fill, col.light);
      canvas.drawRRect(bodyRect, Paint()..shader = grad);
      canvas.drawRRect(bodyRect, rimPaint);
      // Tactical cyber visor
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(1, -11, 13, 22), const Radius.circular(6)),
        Paint()..color = const Color(0xFF0F172A),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(4, -8, 6.5, 16), const Radius.circular(3.5)),
        Paint()..color = const Color(0xFF38BDF8),
      );
      break;

    case 'neko':
      _drawEar(canvas, const Offset(-6, -13), const Offset(-13, -24), const Offset(5, -13), col.fill, const Color(0xFFFFD6E7));
      _drawEar(canvas, const Offset(-6, 13), const Offset(-13, 24), const Offset(5, 13), col.fill, const Color(0xFFFFD6E7));
      canvas.drawRRect(bodyRect, Paint()..shader = grad);
      canvas.drawRRect(bodyRect, rimPaint);
      _drawGloss(canvas);
      _drawEyes(canvas, 6.5, 0, blink: blink, kawaii: true);
      final wPaint = Paint()..color = Colors.white..strokeWidth = 1.6..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(10, -2), const Offset(17, -5), wPaint);
      canvas.drawLine(const Offset(10, 2), const Offset(17, 5), wPaint);
      break;

    case 'cube':
      canvas.drawRRect(bodyRect, Paint()..shader = grad);
      canvas.drawRRect(bodyRect, rimPaint);
      _drawGloss(canvas, big: true);
      _drawEyes(canvas, 6.5, 0, blink: blink, big: true);
      break;

    case 'crown':
      canvas.drawRRect(bodyRect, Paint()..shader = grad);
      canvas.drawRRect(
        bodyRect,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFFFACC15),
      );
      final crown = Path()
        ..moveTo(-10, -8)
        ..lineTo(-5, -13)
        ..lineTo(0, -8)
        ..lineTo(5, -13)
        ..lineTo(10, -8)
        ..lineTo(10, 8)
        ..lineTo(-10, 8)
        ..close();
      canvas.drawPath(crown, Paint()..color = const Color(0xFFFACC15));
      canvas.drawPath(crown, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = const Color(0xFFB45309));
      _drawEyes(canvas, 8, 0, blink: blink);
      break;

    case 'shark':
      // Dorsal & side fins
      final fin1 = Path()..moveTo(-2, -14)..lineTo(-9, -26)..lineTo(7, -14)..close();
      final fin2 = Path()..moveTo(-2, 14)..lineTo(-9, 26)..lineTo(7, 14)..close();
      canvas.drawPath(fin1, Paint()..color = col.deep);
      canvas.drawPath(fin2, Paint()..color = col.deep);
      canvas.drawRRect(bodyRect, Paint()..shader = grad);
      canvas.drawRRect(bodyRect, rimPaint);
      // Cheek grin
      final teeth = Path()..moveTo(5, -6)..lineTo(16, 0)..lineTo(5, 6)..close();
      canvas.drawPath(teeth, Paint()..color = Colors.white);
      _drawEyes(canvas, 5, 0, blink: blink, fierce: true);
      break;

    case 'dragon':
      final horn1 = Path()..moveTo(-6, -13)..lineTo(-17, -25)..lineTo(3, -14)..close();
      final horn2 = Path()..moveTo(-6, 13)..lineTo(-17, 25)..lineTo(3, 14)..close();
      canvas.drawPath(horn1, Paint()..color = const Color(0xFFFBBF24));
      canvas.drawPath(horn2, Paint()..color = const Color(0xFFFBBF24));
      canvas.drawRRect(bodyRect, Paint()..shader = grad);
      canvas.drawRRect(bodyRect, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.6..color = const Color(0xFFFDE047));
      _drawEyes(canvas, 7, 0, blink: blink, eyeColor: const Color(0xFFFEF08A), fierce: true);
      break;

    case 'astro':
      // Oxygen pack
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-22, -10, 9, 20), const Radius.circular(4)),
        Paint()..color = const Color(0xFFCBD5E1),
      );
      canvas.drawCircle(const Offset(0, 4), 16, Paint()..color = const Color(0xFF94A3B8));
      canvas.drawCircle(const Offset(0, 0), 16, Paint()..color = const Color(0xFFF8FAFC));
      canvas.drawCircle(
        const Offset(0, 0),
        16,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 2.8..color = col.fill,
      );
      // Curved reflective visor dome
      canvas.drawOval(
        const Rect.fromLTWH(-2, -11, 16, 22),
        Paint()..color = const Color(0xFF0F172A),
      );
      canvas.drawOval(
        const Rect.fromLTWH(2, -8, 6, 10),
        Paint()..color = const Color(0xFF7DD3FC).withValues(alpha: 0.78),
      );
      break;

    case 'galaxy':
      // Orbiting starlight ring
      canvas.save();
      canvas.rotate(time * 1.1);
      canvas.drawOval(
        const Rect.fromLTWH(-25, -9, 50, 18),
        Paint()..style = PaintingStyle.stroke..strokeWidth = 2.8..color = const Color(0xFFFDE047),
      );
      canvas.restore();
      final cosmic = RadialGradient(
        center: const Alignment(-0.3, -0.3),
        radius: 0.9,
        colors: [Colors.white, col.light, col.fill, const Color(0xFF1E1B4B)],
        stops: const [0.0, 0.3, 0.7, 1.0],
      ).createShader(const Rect.fromLTWH(-16, -16, 32, 32));
      canvas.drawCircle(const Offset(0, 0), 16, Paint()..shader = cosmic);
      _drawEyes(canvas, 6.5, 0, blink: blink, eyeColor: const Color(0xFFFEF08A), big: true);
      break;

    default: // 'apex' commander
      canvas.drawRRect(bodyRect, Paint()..shader = grad);
      canvas.drawRRect(bodyRect, rimPaint);
      _drawGloss(canvas);
      // Crisp commander chevron emblem
      final chev = Path()
        ..moveTo(-7, -8)
        ..lineTo(0, 0)
        ..lineTo(-7, 8);
      canvas.drawPath(
        chev,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 3.2..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..color = Colors.white.withValues(alpha: 0.9),
      );
      _drawEyes(canvas, 8, 0, blink: blink);
  }

  canvas.restore();
}

void _drawEar(Canvas canvas, Offset a, Offset tip, Offset b, Color outer, Color inner) {
  final path = Path()..moveTo(a.dx, a.dy)..lineTo(tip.dx, tip.dy)..lineTo(b.dx, b.dy)..close();
  canvas.drawPath(path, Paint()..color = outer);
  canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Colors.white);
  final innerPath = Path()
    ..moveTo(a.dx * 0.75 + tip.dx * 0.25, a.dy * 0.75 + tip.dy * 0.25)
    ..lineTo(tip.dx * 0.85, tip.dy * 0.85)
    ..lineTo(b.dx * 0.75 + tip.dx * 0.25, b.dy * 0.75 + tip.dy * 0.25)
    ..close();
  canvas.drawPath(innerPath, Paint()..color = inner);
}

void _drawGloss(Canvas canvas, {bool big = false}) {
  canvas.drawOval(
    Rect.fromLTWH(-11, -12, big ? 16 : 12, big ? 7 : 5),
    Paint()..color = Colors.white.withValues(alpha: 0.42),
  );
}

void _drawEyes(
  Canvas canvas,
  double x,
  double y, {
  bool blink = false,
  bool big = false,
  bool kawaii = false,
  bool fierce = false,
  Color eyeColor = const Color(0xFF0F172A),
}) {
  final dy = fierce ? 7.0 : 6.0;
  if (blink) {
    final p = Paint()..color = eyeColor..strokeWidth = 2..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(x - 1, y - dy - 2.5), Offset(x - 1, y - dy + 2.5), p);
    canvas.drawLine(Offset(x - 1, y + dy - 2.5), Offset(x - 1, y + dy + 2.5), p);
    return;
  }
  final r = big ? 4.3 : 3.4;
  canvas.drawCircle(Offset(x, y - dy), r, Paint()..color = Colors.white);
  canvas.drawCircle(Offset(x, y + dy), r, Paint()..color = Colors.white);
  canvas.drawCircle(Offset(x + 1.2, y - dy), r * 0.56, Paint()..color = eyeColor);
  canvas.drawCircle(Offset(x + 1.2, y + dy), r * 0.56, Paint()..color = eyeColor);
  if (kawaii || big) {
    canvas.drawCircle(Offset(x + 2.0, y - dy - 1.1), 1.0, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(x + 2.0, y + dy - 1.1), 1.0, Paint()..color = Colors.white);
  }
}

/// Draws sleek seamless pattern overlays inside a clipped territory Path!
void drawTerritoryPattern(Canvas canvas, Rect bounds, String patternId, EmpireColor col) {
  if (patternId == 'gloss') return;
  final paint = Paint()
    ..color = Colors.white.withValues(alpha: 0.22)
    ..strokeWidth = 3.0
    ..style = PaintingStyle.stroke;

  if (patternId == 'stripes') {
    const gap = 22.0;
    paint.strokeWidth = 6.0;
    paint.color = Colors.white.withValues(alpha: 0.16);
    for (var x = bounds.left - bounds.height; x < bounds.right + bounds.height; x += gap) {
      canvas.drawLine(Offset(x, bounds.top), Offset(x + bounds.height, bounds.bottom), paint);
    }
  } else if (patternId == 'dots') {
    const gap = 22.0;
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.25);
    var row = 0;
    for (var y = (bounds.top / gap).floor() * gap; y <= bounds.bottom; y += gap) {
      final ox = row.isOdd ? gap * 0.5 : 0.0;
      for (var x = (bounds.left / gap).floor() * gap; x <= bounds.right; x += gap) {
        canvas.drawCircle(Offset(x + ox, y), 3.6, fill);
      }
      row++;
    }
  } else if (patternId == 'hex') {
    const r = 16.0;
    const dx = r * 1.732;
    const dy = r * 1.5;
    paint.strokeWidth = 1.6;
    paint.color = Colors.white.withValues(alpha: 0.2);
    var row = 0;
    for (var y = (bounds.top / dy).floor() * dy; y <= bounds.bottom + dy; y += dy) {
      final ox = row.isOdd ? dx * 0.5 : 0.0;
      for (var x = (bounds.left / dx).floor() * dx; x <= bounds.right + dx; x += dx) {
        final cx = x + ox;
        final hp = Path();
        for (var k = 0; k < 6; k++) {
          final a = math.pi / 3 * k + math.pi / 6;
          final px = cx + math.cos(a) * r * 0.92;
          final py = y + math.sin(a) * r * 0.92;
          if (k == 0) {
            hp.moveTo(px, py);
          } else {
            hp.lineTo(px, py);
          }
        }
        hp.close();
        canvas.drawPath(hp, paint);
      }
      row++;
    }
  } else if (patternId == 'diamonds') {
    const gap = 26.0;
    paint.strokeWidth = 1.8;
    paint.color = Colors.white.withValues(alpha: 0.22);
    for (var x = bounds.left - bounds.height; x < bounds.right + bounds.height; x += gap) {
      canvas.drawLine(Offset(x, bounds.top), Offset(x + bounds.height, bounds.bottom), paint);
      canvas.drawLine(Offset(x, bounds.bottom), Offset(x + bounds.height, bounds.top), paint);
    }
  } else if (patternId == 'stars') {
    const gap = 36.0;
    final fill = Paint()..color = const Color(0xFFFEF08A).withValues(alpha: 0.42);
    for (var y = (bounds.top / gap).floor() * gap; y <= bounds.bottom; y += gap) {
      for (var x = (bounds.left / gap).floor() * gap; x <= bounds.right; x += gap) {
        final jx = ((x * 13 + y * 7) % 17) - 8;
        final jy = ((x * 5 + y * 11) % 17) - 8;
        canvas.drawCircle(Offset(x + jx, y + jy), 2.5, fill);
      }
    }
  }
}

/// Renders silky 3D extruded ribbon trails with custom animated FX.
void drawRibbonTrail(
  Canvas canvas,
  List<Offset> points,
  Offset head,
  String trailStyle,
  EmpireColor col,
  double time,
) {
  if (points.isEmpty) return;
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (var i = 1; i < points.length; i++) {
    final prev = points[i - 1];
    final cur = points[i];
    final mid = Offset((prev.dx + cur.dx) * 0.5, (prev.dy + cur.dy) * 0.5);
    path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
  }
  path.lineTo(head.dx, head.dy);

  // Soft grounded shadow under ribbon
  canvas.save();
  canvas.translate(0, 6);
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 17
      ..color = const Color(0x2B0F172A),
  );
  canvas.restore();

  // Deeper 3D ribbon edge
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 16
      ..color = col.deep.withValues(alpha: 0.72),
  );

  // Glossy main ribbon fill
  if (trailStyle == 'rainbow') {
    final shift = (time * 0.4) % 1.0;
    final grad = SweepGradient(
      colors: const [
        Color(0xFFFF4B6E), Color(0xFFFFA726), Color(0xFF19C37D),
        Color(0xFF2B8CFF), Color(0xFF8E5CFF), Color(0xFFFF4B6E),
      ],
      transform: GradientRotation(shift * math.pi * 2),
    ).createShader(path.getBounds().inflate(30));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 12
        ..shader = grad,
    );
  } else {
    final coreColor = switch (trailStyle) {
      'electric' => const Color(0xFF38BDF8),
      'ember' => const Color(0xFFFF6D00),
      'frost' => const Color(0xFF7DD3FC),
      _ => col.fill,
    };
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 12
        ..color = coreColor,
    );
  }

  // Animated bright center shimmer line / dashes
  final highlightColor = switch (trailStyle) {
    'electric' => const Color(0xFFFEF08A),
    'ember' => const Color(0xFFFEF08A),
    'frost' => Colors.white,
    _ => Colors.white.withValues(alpha: 0.72),
  };

  if (trailStyle == 'chevron' || trailStyle == 'electric' || trailStyle == 'ember' || trailStyle == 'frost') {
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = trailStyle == 'electric' ? 3.5 : 4.0
      ..color = highlightColor;
    for (final metric in path.computeMetrics()) {
      final len = metric.length;
      final step = 22.0;
      final offset = (time * 95) % step;
      for (var d = offset; d < len; d += step) {
        final end = math.min(len, d + 9.0);
        canvas.drawPath(metric.extractPath(d, end), dashPaint);
      }
    }
  } else {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 4.2
        ..color = highlightColor,
    );
  }
}
