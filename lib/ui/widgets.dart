import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Tactile Play Store 3D pill button with thick bottom bevel & press animation.
class JuiceButton extends StatefulWidget {
  final VoidCallback? onTap;
  final Color color;
  final Color shadowColor;
  final Widget child;
  final double height;
  final double radius;
  final EdgeInsetsGeometry padding;

  const JuiceButton({
    super.key,
    required this.onTap,
    required this.color,
    required this.shadowColor,
    required this.child,
    this.height = 48,
    this.radius = 18,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  State<JuiceButton> createState() => _JuiceButtonState();
}

class _JuiceButtonState extends State<JuiceButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final offset = _down ? 1.0 : 4.5;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: enabled
          ? () {
              HapticFeedback.lightImpact();
              widget.onTap!();
            }
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        height: widget.height,
        transform: Matrix4.translationValues(0, _down ? 3.5 : 0, 0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(widget.color, Colors.white, enabled ? 0.16 : 0.0)!,
              widget.color,
            ],
          ),
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: Colors.white.withValues(alpha: enabled ? 0.45 : 0.18), width: 2),
          boxShadow: [
            BoxShadow(
              color: widget.shadowColor,
              offset: Offset(0, offset),
              blurRadius: 0,
            ),
            BoxShadow(
              color: const Color(0x280F172A),
              offset: Offset(0, offset + 4),
              blurRadius: 10,
            ),
          ],
        ),
        padding: widget.padding,
        alignment: Alignment.center,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Crisp frosted bright pill badge used throughout the sunlit HUD & Lobby.
class FrostedPill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final double radius;

  const FrostedPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    this.borderColor,
    this.radius = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0x280F172A), offset: Offset(0, 4), blurRadius: 10),
        ],
      ),
      child: child,
    );
  }
}

/// Circular cooldown sweep ring for the mobile thumb ability buttons.
class RadialCooldownPainter extends CustomPainter {
  final double progress; // 0 = ready, 1 = full cooldown
  final Color color;
  RadialCooldownPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final rect = Offset.zero & size;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0, 1),
      true,
      Paint()..color = const Color(0xB30F172A),
    );
    canvas.drawArc(
      rect.deflate(2),
      -math.pi / 2,
      math.pi * 2 * (1 - progress.clamp(0, 1)),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant RadialCooldownPainter old) => old.progress != progress;
}
