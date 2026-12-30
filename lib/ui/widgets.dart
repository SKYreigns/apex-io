import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'theme.dart';

/// Chunky 3D-beveled arcade button with deep navy outline & press ledge.
class JuiceButton extends StatefulWidget {
  final VoidCallback? onTap;
  final Color color;
  final Color shadowColor;
  final Widget child;
  final double height;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color borderColor;
  final double borderWidth;

  const JuiceButton({
    super.key,
    required this.onTap,
    required this.color,
    required this.shadowColor,
    required this.child,
    this.height = 48,
    this.radius = 16,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
    this.borderColor = ApexColors.navy,
    this.borderWidth = 2.8,
  });

  @override
  State<JuiceButton> createState() => _JuiceButtonState();
}

class _JuiceButtonState extends State<JuiceButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final ledge = _down ? 1.0 : 4.5;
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
        duration: const Duration(milliseconds: 65),
        height: widget.height,
        transform: Matrix4.translationValues(0, _down ? 3.5 : 0, 0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(widget.color, Colors.white, enabled ? 0.24 : 0.0)!,
              widget.color,
              Color.lerp(widget.color, widget.shadowColor, 0.22)!,
            ],
            stops: const [0.0, 0.45, 1.0],
          ),
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(
            color: enabled ? widget.borderColor : widget.borderColor.withValues(alpha: 0.45),
            width: widget.borderWidth,
          ),
          boxShadow: [
            BoxShadow(
              color: enabled ? widget.shadowColor : widget.shadowColor.withValues(alpha: 0.4),
              offset: Offset(0, ledge),
              blurRadius: 0,
            ),
            const BoxShadow(
              color: Color(0x2E1F2436),
              offset: Offset(0, 8),
              blurRadius: 12,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular((widget.radius - widget.borderWidth).clamp(2.0, 40.0)),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 0,
                left: 6,
                right: 6,
                child: IgnorePointer(
                  child: Container(
                    height: (widget.height * 0.26).clamp(4.0, 14.0),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(widget.radius * 0.65),
                        bottom: const Radius.circular(20),
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: enabled ? 0.34 : 0.12),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: widget.padding,
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                  child: widget.child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Warm cream rounded pill badge with crisp deep-navy border and subtle 2.5D bevel.
class FrostedPill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color backgroundColor;
  final double radius;
  final double borderWidth;

  const FrostedPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    this.borderColor,
    this.backgroundColor = ApexColors.cream,
    this.radius = 18,
    this.borderWidth = 2.6,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(backgroundColor, Colors.white, 0.45)!,
            backgroundColor,
          ],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? ApexColors.navy, width: borderWidth),
        boxShadow: const [
          BoxShadow(color: Color(0x381F2436), offset: Offset(0, 3.8), blurRadius: 0),
          BoxShadow(color: Color(0x181F2436), offset: Offset(0, 7), blurRadius: 9),
        ],
      ),
      child: child,
    );
  }
}

/// Dark navy top-bar header or coin pill matching all approved screens.
class NavyPill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const NavyPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    this.radius = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: ApexColors.navy,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: ApexColors.navy, width: 2.5),
        boxShadow: const [
          BoxShadow(color: Color(0x381F2436), offset: Offset(0, 4), blurRadius: 0),
        ],
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
        child: child,
      ),
    );
  }
}

/// Standardized golden coin badge shown top-right across screens.
class CoinPill extends StatelessWidget {
  final int coins;
  const CoinPill({super.key, required this.coins});

  String _format(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final rev = s.length - i;
      buf.write(s[i]);
      if (rev > 1 && rev % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    return NavyPill(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: ApexColors.gold,
              shape: BoxShape.circle,
              border: Border.all(color: ApexColors.goldDeep, width: 2.2),
            ),
            alignment: Alignment.center,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ApexColors.goldLight, width: 1.8),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _format(coins),
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.3),
          ),
        ],
      ),
    );
  }
}

/// Square warm-cream back button with crisp chevron arrow.
class BackSquareButton extends StatelessWidget {
  final VoidCallback onTap;
  final double size;
  const BackSquareButton({super.key, required this.onTap, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: JuiceButton(
        height: size,
        radius: 14,
        color: ApexColors.cream,
        shadowColor: const Color(0xFFCCB9A0),
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: const Icon(Icons.chevron_left_rounded, color: ApexColors.navy, size: 30),
      ),
    );
  }
}

/// Clean outlined display title matching the APEX.io bold logo style.
class OutlinedTitle extends StatelessWidget {
  final String text;
  final double fontSize;
  final Color fillColor;
  final Color strokeColor;
  final double strokeWidth;

  const OutlinedTitle(
    this.text, {
    super.key,
    this.fontSize = 52,
    this.fillColor = ApexColors.cream,
    this.strokeColor = ApexColors.navy,
    this.strokeWidth = 9,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          text,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
            height: 1.0,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeJoin = StrokeJoin.round
              ..color = strokeColor,
          ),
        ),
        Text(
          text,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
            height: 1.0,
            color: fillColor,
          ),
        ),
      ],
    );
  }
}

/// Circular cooldown sweep ring (kept for optional future ability mode).
class RadialCooldownPainter extends CustomPainter {
  final double progress;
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
      Paint()..color = const Color(0xB31F2436),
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
