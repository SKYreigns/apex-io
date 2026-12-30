import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../data/catalog.dart';
import '../ui/theme.dart';

const Color _ink = ApexColors.navy;

/// Draws cohesive 2.5D sculpted collectible character figurines with grounded
/// ambient shadows, extruded underside depth, directional top-left sunlight
/// shading, rim gloss highlights, and crisp deep-navy outlines for all 25 heroes.
void drawSkinPuck(
  Canvas canvas,
  String skinId,
  EmpireColor col, {
  double radius = 18,
  double time = 0,
  double squash = 0,
  bool blink = false,
  double scaleX = 1.0,
  double scaleY = 1.0,
}) {
  canvas.save();
  final sx = (1.0 + squash * 0.10) * scaleX;
  final sy = (1.0 - squash * 0.08) * scaleY;
  final s = radius / 18.0;
  canvas.scale(s * sx, s * sy);

  // Dual grounded 2.5D contact shadow (soft wide ambient + crisp core)
  canvas.drawOval(
    const Rect.fromLTWH(-18.5, 9.5, 37, 13.5),
    Paint()
      ..color = const Color(0x281F2436)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8),
  );
  canvas.drawOval(
    const Rect.fromLTWH(-14.5, 11.5, 29, 8.5),
    Paint()..color = const Color(0x421F2436),
  );

  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = _ink;

  void drawBody() {
    switch (skinId) {
      case 'fox': _drawFox(canvas, col, stroke, time, blink); break;
      case 'wolf': _drawWolf(canvas, col, stroke, time, blink); break;
      case 'tiger': _drawTiger(canvas, col, stroke, time, blink); break;
      case 'panda': _drawPanda(canvas, col, stroke, time, blink); break;
      case 'raccoon': _drawRaccoon(canvas, col, stroke, blink); break;
      case 'rabbit': _drawRabbit(canvas, col, stroke, blink); break;
      case 'penguin': _drawPenguin(canvas, col, stroke, blink); break;
      case 'hammer': _drawHammer(canvas, col, stroke); break;
      case 'sword': _drawSword(canvas, col, stroke); break;
      case 'shield': _drawShield(canvas, col, stroke); break;
      case 'rocket': _drawRocket(canvas, col, stroke, time); break;
      case 'chest': _drawChest(canvas, col, stroke); break;
      case 'dragon': _drawDragon(canvas, col, stroke, time, blink); break;
      case 'ghost': _drawGhost(canvas, col, stroke, time, blink); break;
      case 'wizard': _drawWizard(canvas, col, stroke, blink); break;
      case 'knight': _drawKnight(canvas, col, stroke); break;
      case 'monster': _drawMonster(canvas, col, stroke, blink); break;
      case 'strawberry': _drawStrawberry(canvas, stroke, blink); break;
      case 'burger': _drawBurger(canvas, stroke, blink); break;
      case 'avocado': _drawAvocado(canvas, stroke, blink); break;
      case 'pizza': _drawPizza(canvas, stroke, blink); break;
      case 'cactus': _drawCactus(canvas, stroke, blink); break;
      case 'mushroom': _drawMushroom(canvas, stroke, blink); break;
      case 'tree': _drawTree(canvas, stroke); break;
      case 'flower': _drawFlower(canvas, stroke, blink); break;
      default: _drawFox(canvas, col, stroke, time, blink);
    }
  }

  // Pass 1: 2.5D extruded underside thickness bevel
  const layerBounds = Rect.fromLTWH(-28, -28, 56, 56);
  canvas.save();
  canvas.translate(0.6, 2.8);
  canvas.saveLayer(
    layerBounds,
    Paint()..colorFilter = ColorFilter.mode(Color.lerp(col.deep, _ink, 0.55)!, BlendMode.srcIn),
  );
  drawBody();
  canvas.restore();
  canvas.restore();

  // Pass 2: Main character + 2.5D directional sunlight & glossy rim highlight
  canvas.saveLayer(layerBounds, Paint());
  drawBody();
  canvas.drawRect(
    layerBounds,
    Paint()
      ..blendMode = BlendMode.srcATop
      ..shader = const RadialGradient(
        center: Alignment(-0.38, -0.46),
        radius: 1.05,
        colors: [Color(0x42FFFFFF), Color(0x00FFFFFF), Color(0x361B2340)],
        stops: [0.0, 0.52, 1.0],
      ).createShader(const Rect.fromLTWH(-22, -22, 44, 42)),
  );
  canvas.drawArc(
    const Rect.fromLTWH(-12, -13, 24, 20),
    -math.pi * 0.92,
    math.pi * 0.55,
    false,
    Paint()
      ..blendMode = BlendMode.srcATop
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.2
      ..color = const Color(0x46FFFFFF),
  );
  canvas.restore();

  canvas.restore();
}

void _drawSimpleEyes(Canvas canvas, double lx, double rx, double y, {bool blink = false, double r = 1.9, Color color = _ink}) {
  if (blink) {
    final p = Paint()..color = color..strokeWidth = 2..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(lx - 2, y), Offset(lx + 2, y), p);
    canvas.drawLine(Offset(rx - 2, y), Offset(rx + 2, y), p);
    return;
  }
  canvas.drawCircle(Offset(lx, y), r, Paint()..color = color);
  canvas.drawCircle(Offset(rx, y), r, Paint()..color = color);
  canvas.drawCircle(Offset(lx - 0.5, y - 0.6), r * 0.35, Paint()..color = Colors.white);
  canvas.drawCircle(Offset(rx - 0.5, y - 0.6), r * 0.35, Paint()..color = Colors.white);
}

void _drawBandana(Canvas canvas, Color c, Paint stroke, {double y = 7}) {
  final band = Path()
    ..moveTo(-10, y - 2)
    ..quadraticBezierTo(0, y + 6, 10, y - 2)
    ..lineTo(8, y + 4)
    ..lineTo(0, y + 8)
    ..lineTo(-8, y + 4)
    ..close();
  canvas.drawPath(band, Paint()..color = c);
  canvas.drawPath(band, stroke);
}

void _drawFox(Canvas canvas, EmpireColor col, Paint stroke, double time, bool blink) {
  final wag = math.sin(time * 7) * 2.0;
  // Fluffy tail with cream tip
  final tail = Path()
    ..moveTo(-8, 6)
    ..quadraticBezierTo(-22, 0 + wag, -19, -12 + wag)
    ..quadraticBezierTo(-11, -9 + wag, -7, 2)
    ..close();
  canvas.drawPath(tail, Paint()..color = const Color(0xFFF07830));
  final tailTip = Path()
    ..moveTo(-19, -12 + wag)
    ..quadraticBezierTo(-16, -7 + wag, -12, -6 + wag)
    ..quadraticBezierTo(-15, -3 + wag, -17, -4 + wag)
    ..close();
  canvas.drawPath(tailTip, Paint()..color = ApexColors.cream);
  canvas.drawPath(tail, stroke);

  // Body
  final body = RRect.fromRectAndRadius(const Rect.fromLTWH(-11, 2, 22, 13), const Radius.circular(7));
  canvas.drawRRect(body, Paint()..color = const Color(0xFFF07830));
  canvas.drawRRect(body, stroke);

  // Pointed ears
  final lEar = Path()..moveTo(-10, -7)..lineTo(-14, -19)..lineTo(-2, -11)..close();
  final rEar = Path()..moveTo(2, -11)..lineTo(13, -19)..lineTo(10, -7)..close();
  canvas.drawPath(lEar, Paint()..color = const Color(0xFFF07830));
  canvas.drawPath(rEar, Paint()..color = const Color(0xFFF07830));
  canvas.drawPath(Path()..moveTo(-9, -9)..lineTo(-11.5, -15.5)..lineTo(-5, -10.5)..close(), Paint()..color = ApexColors.cream);
  canvas.drawPath(Path()..moveTo(4, -10.5)..lineTo(11, -15.5)..lineTo(9, -9)..close(), Paint()..color = ApexColors.cream);
  canvas.drawPath(lEar, stroke);
  canvas.drawPath(rEar, stroke);

  // Head
  final head = RRect.fromRectAndRadius(const Rect.fromLTWH(-12, -12, 24, 19), const Radius.circular(9));
  canvas.drawRRect(head, Paint()..color = const Color(0xFFF07830));
  // Cream cheeks/snout
  final snout = Path()
    ..moveTo(-11, 0)
    ..quadraticBezierTo(-4, -2, 0, -4)
    ..quadraticBezierTo(4, -2, 11, 0)
    ..quadraticBezierTo(9, 7, 0, 7)
    ..quadraticBezierTo(-9, 7, -11, 0)
    ..close();
  canvas.drawPath(snout, Paint()..color = ApexColors.cream);
  canvas.drawRRect(head, stroke);

  _drawSimpleEyes(canvas, -5, 5, -3.5, blink: blink, r: 2.1);
  // Nose
  canvas.drawCircle(const Offset(0, 1.8), 2.1, Paint()..color = _ink);
  // Team bandana
  _drawBandana(canvas, col.fill, stroke, y: 7.5);
}

void _drawWolf(Canvas canvas, EmpireColor col, Paint stroke, double time, bool blink) {
  final wag = math.sin(time * 6) * 1.8;
  final tail = Path()
    ..moveTo(-8, 6)
    ..quadraticBezierTo(-20, 4 + wag, -18, -7 + wag)
    ..quadraticBezierTo(-10, -4, -7, 3)
    ..close();
  canvas.drawPath(tail, Paint()..color = const Color(0xFF8B96A6));
  canvas.drawPath(tail, stroke);

  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-11, 2, 22, 13), const Radius.circular(7)), Paint()..color = const Color(0xFF8B96A6));
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-11, 2, 22, 13), const Radius.circular(7)), stroke);

  final lEar = Path()..moveTo(-10, -7)..lineTo(-13, -18)..lineTo(-3, -11)..close();
  final rEar = Path()..moveTo(3, -11)..lineTo(13, -18)..lineTo(10, -7)..close();
  canvas.drawPath(lEar, Paint()..color = const Color(0xFF6B7685));
  canvas.drawPath(rEar, Paint()..color = const Color(0xFF6B7685));
  canvas.drawPath(lEar, stroke);
  canvas.drawPath(rEar, stroke);

  final head = RRect.fromRectAndRadius(const Rect.fromLTWH(-12, -12, 24, 19), const Radius.circular(8));
  canvas.drawRRect(head, Paint()..color = const Color(0xFF8B96A6));
  canvas.drawOval(const Rect.fromLTWH(-9, -1, 18, 8), Paint()..color = const Color(0xFFE5EAF0));
  canvas.drawRRect(head, stroke);
  _drawSimpleEyes(canvas, -5, 5, -3.5, blink: blink);
  // Focused brows
  canvas.drawLine(const Offset(-8, -7), const Offset(-3, -5.5), Paint()..color = _ink..strokeWidth = 1.8..strokeCap = StrokeCap.round);
  canvas.drawLine(const Offset(8, -7), const Offset(3, -5.5), Paint()..color = _ink..strokeWidth = 1.8..strokeCap = StrokeCap.round);
  canvas.drawCircle(const Offset(0, 1.8), 2.2, Paint()..color = _ink);
  _drawBandana(canvas, col.fill, stroke, y: 7.5);
}

void _drawTiger(Canvas canvas, EmpireColor col, Paint stroke, double time, bool blink) {
  canvas.drawCircle(const Offset(-10, -11), 5, Paint()..color = const Color(0xFFF59E3A));
  canvas.drawCircle(const Offset(10, -11), 5, Paint()..color = const Color(0xFFF59E3A));
  canvas.drawCircle(const Offset(-10, -11), 5, stroke);
  canvas.drawCircle(const Offset(10, -11), 5, stroke);

  final head = RRect.fromRectAndRadius(const Rect.fromLTWH(-13, -12, 26, 22), const Radius.circular(10));
  canvas.drawRRect(head, Paint()..color = const Color(0xFFF59E3A));
  canvas.drawOval(const Rect.fromLTWH(-8, 0, 16, 8), Paint()..color = ApexColors.cream);
  // Stripes
  final sp = Paint()..color = _ink..strokeWidth = 2.0..strokeCap = StrokeCap.round;
  canvas.drawLine(const Offset(-11, -5), const Offset(-7, -4), sp);
  canvas.drawLine(const Offset(11, -5), const Offset(7, -4), sp);
  canvas.drawLine(const Offset(0, -11), const Offset(0, -7), sp);
  canvas.drawLine(const Offset(-4, -10), const Offset(-2.5, -7.5), sp);
  canvas.drawLine(const Offset(4, -10), const Offset(2.5, -7.5), sp);
  canvas.drawRRect(head, stroke);
  _drawSimpleEyes(canvas, -5.2, 5.2, -2.5, blink: blink);
  canvas.drawCircle(const Offset(0, 2.2), 2.0, Paint()..color = _ink);
  _drawBandana(canvas, col.fill, stroke, y: 10);
}

void _drawPanda(Canvas canvas, EmpireColor col, Paint stroke, double time, bool blink) {
  canvas.drawCircle(const Offset(-10, -11), 5.2, Paint()..color = _ink);
  canvas.drawCircle(const Offset(10, -11), 5.2, Paint()..color = _ink);
  final head = RRect.fromRectAndRadius(const Rect.fromLTWH(-13, -11, 26, 22), const Radius.circular(11));
  canvas.drawRRect(head, Paint()..color = ApexColors.cream);
  canvas.drawRRect(head, stroke);
  // Eye patches
  canvas.drawOval(const Rect.fromLTWH(-9, -6, 7.5, 6), Paint()..color = _ink);
  canvas.drawOval(const Rect.fromLTWH(1.5, -6, 7.5, 6), Paint()..color = _ink);
  canvas.drawCircle(const Offset(-5.2, -3.2), 1.6, Paint()..color = Colors.white);
  canvas.drawCircle(const Offset(5.2, -3.2), 1.6, Paint()..color = Colors.white);
  canvas.drawOval(const Rect.fromLTWH(-2.4, 1.5, 4.8, 3.2), Paint()..color = _ink);
  _drawBandana(canvas, col.fill, stroke, y: 10);
}

void _drawRaccoon(Canvas canvas, EmpireColor col, Paint stroke, bool blink) {
  final lEar = Path()..moveTo(-11, -7)..lineTo(-13, -17)..lineTo(-4, -10)..close();
  final rEar = Path()..moveTo(4, -10)..lineTo(13, -17)..lineTo(11, -7)..close();
  canvas.drawPath(lEar, Paint()..color = const Color(0xFF9CA3AF));
  canvas.drawPath(rEar, Paint()..color = const Color(0xFF9CA3AF));
  canvas.drawPath(lEar, stroke);
  canvas.drawPath(rEar, stroke);
  final head = RRect.fromRectAndRadius(const Rect.fromLTWH(-13, -11, 26, 22), const Radius.circular(10));
  canvas.drawRRect(head, Paint()..color = const Color(0xFF9CA3AF));
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-11, -6.5, 22, 7.5), const Radius.circular(4)), Paint()..color = const Color(0xFF374151));
  canvas.drawOval(const Rect.fromLTWH(-7, 1.5, 14, 7.5), Paint()..color = ApexColors.cream);
  canvas.drawRRect(head, stroke);
  _drawSimpleEyes(canvas, -5, 5, -2.8, blink: blink, color: Colors.white);
  canvas.drawCircle(const Offset(0, 3), 2.0, Paint()..color = _ink);
  _drawBandana(canvas, col.fill, stroke, y: 10);
}

void _drawRabbit(Canvas canvas, EmpireColor col, Paint stroke, bool blink) {
  final lEar = RRect.fromRectAndRadius(const Rect.fromLTWH(-9, -23, 6.5, 15), const Radius.circular(4));
  final rEar = RRect.fromRectAndRadius(const Rect.fromLTWH(2.5, -23, 6.5, 15), const Radius.circular(4));
  canvas.drawRRect(lEar, Paint()..color = ApexColors.cream);
  canvas.drawRRect(rEar, Paint()..color = ApexColors.cream);
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-7.3, -20, 3.2, 10), const Radius.circular(2)), Paint()..color = const Color(0xFFF6A6B2));
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(4.2, -20, 3.2, 10), const Radius.circular(2)), Paint()..color = const Color(0xFFF6A6B2));
  canvas.drawRRect(lEar, stroke);
  canvas.drawRRect(rEar, stroke);
  final head = RRect.fromRectAndRadius(const Rect.fromLTWH(-12, -10, 24, 21), const Radius.circular(11));
  canvas.drawRRect(head, Paint()..color = ApexColors.cream);
  canvas.drawRRect(head, stroke);
  _drawSimpleEyes(canvas, -4.5, 4.5, -1.5, blink: blink);
  canvas.drawCircle(const Offset(0, 3), 1.9, Paint()..color = const Color(0xFFEC7A8C));
  _drawBandana(canvas, col.fill, stroke, y: 10);
}

void _drawPenguin(Canvas canvas, EmpireColor col, Paint stroke, bool blink) {
  final body = const Rect.fromLTWH(-12, -13, 24, 26);
  canvas.drawOval(body, Paint()..color = const Color(0xFF2B344A));
  canvas.drawOval(const Rect.fromLTWH(-8.5, -4, 17, 16), Paint()..color = ApexColors.cream);
  canvas.drawOval(body, stroke);
  final beak = Path()..moveTo(-4, -3)..lineTo(4, -3)..lineTo(0, 3)..close();
  canvas.drawPath(beak, Paint()..color = const Color(0xFFFFB020));
  canvas.drawPath(beak, stroke);
  _drawSimpleEyes(canvas, -4.5, 4.5, -6.5, blink: blink, r: 1.8, color: Colors.white);
  _drawBandana(canvas, col.fill, stroke, y: 6);
}

void _drawHammer(Canvas canvas, EmpireColor col, Paint stroke) {
  canvas.save();
  canvas.rotate(-0.5);
  final handle = RRect.fromRectAndRadius(const Rect.fromLTWH(-3, -6, 6, 22), const Radius.circular(2.5));
  canvas.drawRRect(handle, Paint()..color = const Color(0xFFB87643));
  canvas.drawRRect(handle, stroke);
  final head = RRect.fromRectAndRadius(const Rect.fromLTWH(-13, -15, 26, 13), const Radius.circular(4));
  canvas.drawRRect(head, Paint()..color = const Color(0xFF94A3B8));
  canvas.drawRect(const Rect.fromLTWH(-11, -13, 22, 4), Paint()..color = const Color(0xFFCBD5E1));
  canvas.drawRRect(head, stroke);
  canvas.restore();
}

void _drawSword(Canvas canvas, EmpireColor col, Paint stroke) {
  canvas.save();
  canvas.rotate(0.65);
  final blade = Path()..moveTo(-4, 6)..lineTo(-4, -14)..lineTo(0, -21)..lineTo(4, -14)..lineTo(4, 6)..close();
  canvas.drawPath(blade, Paint()..color = const Color(0xFFE2E8F0));
  canvas.drawLine(const Offset(0, -17), const Offset(0, 5), Paint()..color = Colors.white..strokeWidth = 1.6);
  canvas.drawPath(blade, stroke);
  final guard = RRect.fromRectAndRadius(const Rect.fromLTWH(-9, 4, 18, 4.5), const Radius.circular(2));
  canvas.drawRRect(guard, Paint()..color = ApexColors.gold);
  canvas.drawRRect(guard, stroke);
  final grip = RRect.fromRectAndRadius(const Rect.fromLTWH(-2.6, 8, 5.2, 8), const Radius.circular(2));
  canvas.drawRRect(grip, Paint()..color = col.fill);
  canvas.drawRRect(grip, stroke);
  canvas.restore();
}

void _drawShield(Canvas canvas, EmpireColor col, Paint stroke) {
  final sh = Path()
    ..moveTo(0, -16)
    ..lineTo(13, -11)
    ..lineTo(12, 3)
    ..quadraticBezierTo(8, 13, 0, 17)
    ..quadraticBezierTo(-8, 13, -12, 3)
    ..lineTo(-13, -11)
    ..close();
  canvas.drawPath(sh, Paint()..color = const Color(0xFFCBD5E1));
  final inner = Path()
    ..moveTo(0, -12)
    ..lineTo(9, -8.5)
    ..lineTo(8.5, 2)
    ..quadraticBezierTo(5.5, 9.5, 0, 12.5)
    ..quadraticBezierTo(-5.5, 9.5, -8.5, 2)
    ..lineTo(-9, -8.5)
    ..close();
  canvas.drawPath(inner, Paint()..color = col.fill);
  canvas.drawPath(sh, stroke);
  canvas.drawPath(inner, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = ApexColors.cream);
}

void _drawRocket(Canvas canvas, EmpireColor col, Paint stroke, double time) {
  canvas.save();
  canvas.rotate(0.6);
  // Flame
  final f = 1.0 + math.sin(time * 22) * 0.2;
  final flame = Path()..moveTo(-5, 11)..lineTo(0, 11 + 10 * f)..lineTo(5, 11)..close();
  canvas.drawPath(flame, Paint()..color = const Color(0xFFFF9F43));
  canvas.drawPath(flame, stroke);
  // Fins
  final lFin = Path()..moveTo(-6, 3)..lineTo(-13, 12)..lineTo(-6, 10)..close();
  final rFin = Path()..moveTo(6, 3)..lineTo(13, 12)..lineTo(6, 10)..close();
  canvas.drawPath(lFin, Paint()..color = ApexColors.coral);
  canvas.drawPath(rFin, Paint()..color = ApexColors.coral);
  canvas.drawPath(lFin, stroke);
  canvas.drawPath(rFin, stroke);
  // Fuselage
  final body = Path()
    ..moveTo(0, -17)
    ..quadraticBezierTo(9, -8, 8, 11)
    ..lineTo(-8, 11)
    ..quadraticBezierTo(-9, -8, 0, -17)
    ..close();
  canvas.drawPath(body, Paint()..color = ApexColors.cream);
  final nose = Path()..moveTo(0, -17)..quadraticBezierTo(5.5, -11, 6, -7)..lineTo(-6, -7)..quadraticBezierTo(-5.5, -11, 0, -17)..close();
  canvas.drawPath(nose, Paint()..color = ApexColors.coral);
  canvas.drawPath(body, stroke);
  canvas.drawCircle(const Offset(0, -1), 4.0, Paint()..color = ApexColors.skyBlue);
  canvas.drawCircle(const Offset(0, -1), 4.0, stroke);
  canvas.restore();
}

void _drawChest(Canvas canvas, EmpireColor col, Paint stroke) {
  final box = RRect.fromRectAndRadius(const Rect.fromLTWH(-13, -6, 26, 18), const Radius.circular(4));
  canvas.drawRRect(box, Paint()..color = const Color(0xFFB87643));
  final lid = RRect.fromRectAndRadius(const Rect.fromLTWH(-14, -12, 28, 9), const Radius.circular(5));
  canvas.drawRRect(lid, Paint()..color = const Color(0xFFD08C4E));
  canvas.drawRect(const Rect.fromLTWH(-13, -4, 26, 3), Paint()..color = ApexColors.gold);
  canvas.drawRRect(box, stroke);
  canvas.drawRRect(lid, stroke);
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3.5, -4, 7, 7), const Radius.circular(2)), Paint()..color = ApexColors.gold);
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3.5, -4, 7, 7), const Radius.circular(2)), stroke);
}

void _drawDragon(Canvas canvas, EmpireColor col, Paint stroke, double time, bool blink) {
  // Wings
  final lw = Path()..moveTo(-9, -1)..lineTo(-20, -10)..lineTo(-16, 4)..close();
  final rw = Path()..moveTo(9, -1)..lineTo(20, -10)..lineTo(16, 4)..close();
  canvas.drawPath(lw, Paint()..color = const Color(0xFF4AB096));
  canvas.drawPath(rw, Paint()..color = const Color(0xFF4AB096));
  canvas.drawPath(lw, stroke);
  canvas.drawPath(rw, stroke);
  // Horns
  final lh = Path()..moveTo(-7, -10)..lineTo(-11, -19)..lineTo(-3, -12)..close();
  final rh = Path()..moveTo(3, -12)..lineTo(11, -19)..lineTo(7, -10)..close();
  canvas.drawPath(lh, Paint()..color = ApexColors.gold);
  canvas.drawPath(rh, Paint()..color = ApexColors.gold);
  canvas.drawPath(lh, stroke);
  canvas.drawPath(rh, stroke);
  final body = RRect.fromRectAndRadius(const Rect.fromLTWH(-11, -11, 22, 23), const Radius.circular(9));
  canvas.drawRRect(body, Paint()..color = const Color(0xFF3FA685));
  canvas.drawOval(const Rect.fromLTWH(-6, 1, 12, 9), Paint()..color = const Color(0xFFF3E2B3));
  canvas.drawRRect(body, stroke);
  _drawSimpleEyes(canvas, -4.5, 4.5, -4, blink: blink, color: ApexColors.goldLight);
}

void _drawGhost(Canvas canvas, EmpireColor col, Paint stroke, double time, bool blink) {
  final bob = math.sin(time * 4) * 1.4;
  canvas.save();
  canvas.translate(0, bob);
  final body = Path()
    ..moveTo(-12, 8)
    ..lineTo(-12, -3)
    ..arcToPoint(const Offset(12, -3), radius: const Radius.circular(12))
    ..lineTo(12, 8)
    ..quadraticBezierTo(8, 14, 4, 9)
    ..quadraticBezierTo(0, 14, -4, 9)
    ..quadraticBezierTo(-8, 14, -12, 8)
    ..close();
  canvas.drawPath(body, Paint()..color = const Color(0xFFF4F8FC));
  canvas.drawPath(body, stroke);
  canvas.drawOval(const Rect.fromLTWH(-6.5, -6, 4.5, 6), Paint()..color = _ink);
  canvas.drawOval(const Rect.fromLTWH(2, -6, 4.5, 6), Paint()..color = _ink);
  canvas.drawOval(const Rect.fromLTWH(-2.2, 1.5, 4.4, 3.2), Paint()..color = _ink);
  canvas.restore();
}

void _drawWizard(Canvas canvas, EmpireColor col, Paint stroke, bool blink) {
  final face = RRect.fromRectAndRadius(const Rect.fromLTWH(-10, -4, 20, 16), const Radius.circular(8));
  canvas.drawRRect(face, Paint()..color = const Color(0xFFF7D6B5));
  canvas.drawRRect(face, stroke);
  // Beard
  final beard = Path()..moveTo(-9, 5)..quadraticBezierTo(0, 16, 9, 5)..lineTo(6, 3)..lineTo(-6, 3)..close();
  canvas.drawPath(beard, Paint()..color = ApexColors.cream);
  canvas.drawPath(beard, stroke);
  _drawSimpleEyes(canvas, -4, 4, 0, blink: blink);
  // Hat
  final brim = const Rect.fromLTWH(-15, -6, 30, 6);
  final cone = Path()..moveTo(-10, -4)..lineTo(2, -22)..lineTo(10, -4)..close();
  canvas.drawPath(cone, Paint()..color = const Color(0xFF6B5CE7));
  canvas.drawPath(cone, stroke);
  canvas.drawOval(brim, Paint()..color = const Color(0xFF5648C9));
  canvas.drawOval(brim, stroke);
  canvas.drawCircle(const Offset(1, -12), 2.5, Paint()..color = ApexColors.gold);
}

void _drawKnight(Canvas canvas, EmpireColor col, Paint stroke) {
  // Plume crest
  final plume = Path()..moveTo(-2, -13)..quadraticBezierTo(8, -22, 10, -12)..quadraticBezierTo(3, -10, -2, -13)..close();
  canvas.drawPath(plume, Paint()..color = col.fill);
  canvas.drawPath(plume, stroke);
  final helm = RRect.fromRectAndRadius(const Rect.fromLTWH(-12, -12, 24, 24), const Radius.circular(10));
  canvas.drawRRect(helm, Paint()..color = const Color(0xFFAAB8C6));
  canvas.drawRect(const Rect.fromLTWH(-10, -10, 7, 20), Paint()..color = const Color(0xFFD5E0EB));
  canvas.drawRRect(helm, stroke);
  // Visor grill
  final visor = RRect.fromRectAndRadius(const Rect.fromLTWH(-8.5, -2, 17, 10), const Radius.circular(3));
  canvas.drawRRect(visor, Paint()..color = _ink);
  for (var x = -4.5; x <= 4.5; x += 3.0) {
    canvas.drawLine(Offset(x, -1), Offset(x, 7), Paint()..color = const Color(0xFF64748B)..strokeWidth = 1.6);
  }
}

void _drawMonster(Canvas canvas, EmpireColor col, Paint stroke, bool blink) {
  final lh = Path()..moveTo(-9, -8)..lineTo(-14, -17)..lineTo(-4, -11)..close();
  final rh = Path()..moveTo(4, -11)..lineTo(14, -17)..lineTo(9, -8)..close();
  canvas.drawPath(lh, Paint()..color = ApexColors.cream);
  canvas.drawPath(rh, Paint()..color = ApexColors.cream);
  canvas.drawPath(lh, stroke);
  canvas.drawPath(rh, stroke);
  final body = RRect.fromRectAndRadius(const Rect.fromLTWH(-13, -11, 26, 23), const Radius.circular(11));
  canvas.drawRRect(body, Paint()..color = const Color(0xFF8B6CE8));
  canvas.drawRRect(body, stroke);
  _drawSimpleEyes(canvas, -5, 5, -3, blink: blink, color: ApexColors.goldLight, r: 2.3);
  final mouth = RRect.fromRectAndRadius(const Rect.fromLTWH(-7, 3, 14, 5), const Radius.circular(2));
  canvas.drawRRect(mouth, Paint()..color = _ink);
  canvas.drawRect(const Rect.fromLTWH(-5, 3, 3, 2.5), Paint()..color = ApexColors.cream);
  canvas.drawRect(const Rect.fromLTWH(2, 3, 3, 2.5), Paint()..color = ApexColors.cream);
}

void _drawStrawberry(Canvas canvas, Paint stroke, bool blink) {
  final body = Path()
    ..moveTo(0, 14)
    ..quadraticBezierTo(-13, 6, -12, -5)
    ..quadraticBezierTo(-11, -11, 0, -10)
    ..quadraticBezierTo(11, -11, 12, -5)
    ..quadraticBezierTo(13, 6, 0, 14)
    ..close();
  canvas.drawPath(body, Paint()..color = const Color(0xFFFF4B5C));
  // Seeds
  final sp = Paint()..color = ApexColors.goldLight;
  for (final pt in const [Offset(-6, -1), Offset(6, -1), Offset(-4, 6), Offset(4, 6), Offset(0, 9)]) {
    canvas.drawCircle(pt, 1.3, sp);
  }
  canvas.drawPath(body, stroke);
  // Leaf crown
  final leaf = Path()..moveTo(-9, -9)..lineTo(-4, -14)..lineTo(0, -10)..lineTo(4, -14)..lineTo(9, -9)..lineTo(0, -5)..close();
  canvas.drawPath(leaf, Paint()..color = const Color(0xFF3CCF68));
  canvas.drawPath(leaf, stroke);
  _drawSimpleEyes(canvas, -4, 4, -2.5, blink: blink);
}

void _drawBurger(Canvas canvas, Paint stroke, bool blink) {
  final topBun = Path()..moveTo(-13, -1)..arcToPoint(const Offset(13, -1), radius: const Radius.circular(13))..close();
  canvas.drawPath(topBun, Paint()..color = const Color(0xFFE69F4C));
  canvas.drawPath(topBun, stroke);
  final lettuce = RRect.fromRectAndRadius(const Rect.fromLTWH(-14, -1, 28, 4.5), const Radius.circular(2.5));
  canvas.drawRRect(lettuce, Paint()..color = const Color(0xFF47C96B));
  canvas.drawRRect(lettuce, stroke);
  final patty = RRect.fromRectAndRadius(const Rect.fromLTWH(-13, 3, 26, 5.5), const Radius.circular(3));
  canvas.drawRRect(patty, Paint()..color = const Color(0xFF7B4327));
  canvas.drawRRect(patty, stroke);
  final botBun = RRect.fromRectAndRadius(const Rect.fromLTWH(-12.5, 8, 25, 5.5), const Radius.circular(3));
  canvas.drawRRect(botBun, Paint()..color = const Color(0xFFE69F4C));
  canvas.drawRRect(botBun, stroke);
  _drawSimpleEyes(canvas, -4.5, 4.5, -5.5, blink: blink);
}

void _drawAvocado(Canvas canvas, Paint stroke, bool blink) {
  final outer = Path()
    ..moveTo(0, -15)
    ..quadraticBezierTo(11, -7, 12, 3)
    ..quadraticBezierTo(12, 14, 0, 14)
    ..quadraticBezierTo(-12, 14, -12, 3)
    ..quadraticBezierTo(-11, -7, 0, -15)
    ..close();
  canvas.drawPath(outer, Paint()..color = const Color(0xFF4C8E3E));
  final inner = Path()
    ..moveTo(0, -11.5)
    ..quadraticBezierTo(8, -5, 9, 3)
    ..quadraticBezierTo(9, 11, 0, 11)
    ..quadraticBezierTo(-9, 11, -9, 3)
    ..quadraticBezierTo(-8, -5, 0, -11.5)
    ..close();
  canvas.drawPath(inner, Paint()..color = const Color(0xFFC5E87D));
  canvas.drawPath(outer, stroke);
  canvas.drawCircle(const Offset(0, 4.5), 5.2, Paint()..color = const Color(0xFF8A542F));
  canvas.drawCircle(const Offset(0, 4.5), 5.2, stroke);
  _drawSimpleEyes(canvas, -3.5, 3.5, -4, blink: blink);
}

void _drawPizza(Canvas canvas, Paint stroke, bool blink) {
  final slice = Path()..moveTo(0, 15)..lineTo(-13, -10)..quadraticBezierTo(0, -16, 13, -10)..close();
  canvas.drawPath(slice, Paint()..color = const Color(0xFFFFD13B));
  final crust = Path()..moveTo(-13, -10)..quadraticBezierTo(0, -16, 13, -10)..lineTo(11, -6)..quadraticBezierTo(0, -11, -11, -6)..close();
  canvas.drawPath(crust, Paint()..color = const Color(0xFFD98A3C));
  canvas.drawCircle(const Offset(-4, 2), 2.5, Paint()..color = ApexColors.coral);
  canvas.drawCircle(const Offset(4.5, -1), 2.5, Paint()..color = ApexColors.coral);
  canvas.drawPath(slice, stroke);
  _drawSimpleEyes(canvas, -3.8, 3.8, -5.5, blink: blink, r: 1.6);
}

void _drawCactus(Canvas canvas, Paint stroke, bool blink) {
  final lArm = RRect.fromRectAndRadius(const Rect.fromLTWH(-15, -5, 7, 11), const Radius.circular(3.5));
  final rArm = RRect.fromRectAndRadius(const Rect.fromLTWH(8, -7, 7, 11), const Radius.circular(3.5));
  canvas.drawRRect(lArm, Paint()..color = const Color(0xFF4CA86B));
  canvas.drawRRect(rArm, Paint()..color = const Color(0xFF4CA86B));
  canvas.drawRRect(lArm, stroke);
  canvas.drawRRect(rArm, stroke);
  final trunk = RRect.fromRectAndRadius(const Rect.fromLTWH(-9, -15, 18, 28), const Radius.circular(9));
  canvas.drawRRect(trunk, Paint()..color = const Color(0xFF59BD7A));
  canvas.drawRRect(trunk, stroke);
  _drawSimpleEyes(canvas, -3.5, 3.5, -4, blink: blink);
  // Pot base
  final pot = Path()..moveTo(-9, 8)..lineTo(9, 8)..lineTo(7, 15)..lineTo(-7, 15)..close();
  canvas.drawPath(pot, Paint()..color = const Color(0xFFD97B4A));
  canvas.drawPath(pot, stroke);
}

void _drawMushroom(Canvas canvas, Paint stroke, bool blink) {
  final stem = RRect.fromRectAndRadius(const Rect.fromLTWH(-7, -1, 14, 15), const Radius.circular(5));
  canvas.drawRRect(stem, Paint()..color = ApexColors.cream);
  canvas.drawRRect(stem, stroke);
  final cap = Path()..moveTo(-15, 1)..arcToPoint(const Offset(15, 1), radius: const Radius.circular(15))..close();
  canvas.drawPath(cap, Paint()..color = const Color(0xFFFF5A5F));
  canvas.drawCircle(const Offset(-7, -6), 2.8, Paint()..color = ApexColors.cream);
  canvas.drawCircle(const Offset(5, -8), 3.2, Paint()..color = ApexColors.cream);
  canvas.drawCircle(const Offset(1, -2.5), 2.0, Paint()..color = ApexColors.cream);
  canvas.drawPath(cap, stroke);
  _drawSimpleEyes(canvas, -3.2, 3.2, 5.5, blink: blink, r: 1.6);
}

void _drawTree(Canvas canvas, Paint stroke) {
  final trunk = RRect.fromRectAndRadius(const Rect.fromLTWH(-4, 2, 8, 13), const Radius.circular(2));
  canvas.drawRRect(trunk, Paint()..color = const Color(0xFF9C6644));
  canvas.drawRRect(trunk, stroke);
  final tier1 = Path()..moveTo(-14, 5)..lineTo(0, -10)..lineTo(14, 5)..close();
  final tier2 = Path()..moveTo(-11, -3)..lineTo(0, -18)..lineTo(11, -3)..close();
  canvas.drawPath(tier1, Paint()..color = const Color(0xFF3E9454));
  canvas.drawPath(tier1, stroke);
  canvas.drawPath(tier2, Paint()..color = const Color(0xFF56B86C));
  canvas.drawPath(tier2, stroke);
}

void _drawFlower(Canvas canvas, Paint stroke, bool blink) {
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3;
    final c = Offset(math.cos(a) * 9.5, math.sin(a) * 9.5 - 1);
    canvas.drawCircle(c, 5.8, Paint()..color = const Color(0xFFFF8AA1));
    canvas.drawCircle(c, 5.8, stroke);
  }
  canvas.drawCircle(const Offset(0, -1), 7.5, Paint()..color = ApexColors.gold);
  canvas.drawCircle(const Offset(0, -1), 7.5, stroke);
  _drawSimpleEyes(canvas, -3, 3, -1.8, blink: blink, r: 1.5);
}

/// Seamless pattern overlays clipped inside territory islands.
void drawTerritoryPattern(Canvas canvas, Rect bounds, String patternId, EmpireColor col) {
  if (patternId == 'gloss') {
    // Subtle clean diagonal specular sheen matching Screen 2
    final p = Paint()..color = Colors.white.withValues(alpha: 0.14)..strokeWidth = 34;
    for (var x = bounds.left - bounds.height; x < bounds.right + bounds.height; x += 130) {
      canvas.drawLine(Offset(x, bounds.bottom), Offset(x + bounds.height * 0.65, bounds.top), p);
    }
    return;
  }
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
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.24);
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

/// Renders crisp beveled exposed ribbon trails with optional cosmetic styles.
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

  // Subtle grounded contact shadow
  canvas.save();
  canvas.translate(0, 5);
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 17
      ..color = const Color(0x281F2436),
  );
  canvas.restore();

  // Deep navy outer ink edge for unmistakable visibility
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 17.5
      ..color = col.deep,
  );

  // Main ribbon fill
  if (trailStyle == 'rainbow') {
    final shift = (time * 0.35) % 1.0;
    final grad = SweepGradient(
      colors: const [
        Color(0xFFFF5A5F), Color(0xFFFF9F43), Color(0xFF2CE59B),
        Color(0xFF2E9BFF), Color(0xFF8B6CE8), Color(0xFFFF5A5F),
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
      'wave' => const Color(0xFF4FC3FF),
      'ember' => const Color(0xFFFF7A30),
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

  // Crisp light center sheen / animated dashes
  final highlightColor = switch (trailStyle) {
    'ember' => ApexColors.goldLight,
    'frost' => Colors.white,
    _ => Colors.white.withValues(alpha: 0.72),
  };

  if (trailStyle == 'chevron' || trailStyle == 'wave' || trailStyle == 'ember' || trailStyle == 'frost') {
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.6
      ..color = highlightColor;
    for (final metric in path.computeMetrics()) {
      final len = metric.length;
      const step = 22.0;
      final offset = (time * 90) % step;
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
        ..strokeWidth = 3.8
        ..color = highlightColor,
    );
  }
}
