import 'package:material_ui/material_ui.dart';
import '../engine/game_engine.dart';
import '../render/game_painter.dart';
import 'theme.dart';
import 'widgets.dart';

/// Minimal Phase 1 Classic Gameplay HUD matching approved Screen 2:
/// Top-left compact leaderboard | Top-center % & timer | Top-right minimap + pause
/// Bottom-left translucent virtual joystick | Bottom-right unobstructed!
class HudOverlay extends StatelessWidget {
  final GameEngine engine;
  final Offset? joyOrigin;
  final Offset? joyKnob;

  const HudOverlay({
    super.key,
    required this.engine,
    this.joyOrigin,
    this.joyKnob,
  });

  @override
  Widget build(BuildContext context) {
    final p = engine.player;
    final pct = p != null ? (engine.cellCounts[p.id] / (engine.playableCells > 0 ? engine.playableCells : 1) * 100) : 0.0;
    final lb = engine.getLeaderboard();
    final rank = engine.getPlayerRank();
    final mins = (engine.modeTimeLeft ~/ 60).toString().padLeft(2, '0');
    final secs = (engine.modeTimeLeft.toInt() % 60).toString().padLeft(2, '0');
    final energyFrac = p != null ? (p.energy / 100.0).clamp(0.0, 1.0) : 0.0;
    final canBoost = p?.canBoost ?? false;
    final isBoosting = p?.isBoosting ?? false;

    return Stack(
      children: [
        // Idle virtual joystick hint bottom-left
        if (joyOrigin == null)
          Positioned(
            left: 24,
            bottom: 22,
            child: IgnorePointer(
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: ApexColors.cream.withValues(alpha: 0.36),
                  shape: BoxShape.circle,
                  border: Border.all(color: ApexColors.cream.withValues(alpha: 0.80), width: 3),
                ),
                child: Center(
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: ApexColors.skyBlue.withValues(alpha: 0.70),
                      shape: BoxShape.circle,
                      border: Border.all(color: ApexColors.cream, width: 2.5),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Dynamic active virtual joystick
        if (joyOrigin != null && joyKnob != null)
          Positioned(
            left: joyOrigin!.dx - 46,
            top: joyOrigin!.dy - 46,
            child: IgnorePointer(
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: ApexColors.cream.withValues(alpha: 0.48),
                  shape: BoxShape.circle,
                  border: Border.all(color: ApexColors.cream, width: 3),
                ),
                child: Center(
                  child: Transform.translate(
                    offset: joyKnob!,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: ApexColors.skyBlue,
                        shape: BoxShape.circle,
                        border: Border.all(color: ApexColors.navy, width: 2.2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // BOTTOM-RIGHT: Dedicated tactile Boost control with radial energy gauge
        Positioned(
          right: 22,
          bottom: 20,
          child: GestureDetector(
            onTap: engine.triggerBoost,
            child: AnimatedScale(
              duration: const Duration(milliseconds: 90),
              scale: isBoosting ? 1.12 : (canBoost ? 1.0 : 0.94),
              child: SizedBox(
                width: 78,
                height: 78,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 78,
                      height: 78,
                      child: CustomPaint(
                        painter: RadialCooldownPainter(
                          progress: 1.0 - energyFrac,
                          color: isBoosting ? ApexColors.gold : ApexColors.mint,
                        ),
                      ),
                    ),
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isBoosting
                              ? const [Color(0xFFFFE169), ApexColors.gold]
                              : (canBoost
                                  ? const [Color(0xFF5AF2B4), ApexColors.mint]
                                  : [ApexColors.creamDeep, const Color(0xFFBBA88D)]),
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(color: ApexColors.navy, width: 3.0),
                        boxShadow: [
                          BoxShadow(
                            color: isBoosting ? ApexColors.goldDeep : (canBoost ? ApexColors.mintDeep : const Color(0xFF8C7C65)),
                            offset: const Offset(0, 4),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            size: 28,
                            color: isBoosting || !canBoost ? ApexColors.navy : Colors.white,
                          ),
                          Text(
                            'BOOST',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              color: isBoosting || !canBoost ? ApexColors.navy : Colors.white,
                              height: 0.9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // TOP-LEFT: Compact navy leaderboard
                    Container(
                      width: 162,
                      padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                      decoration: BoxDecoration(
                        color: ApexColors.navy.withValues(alpha: 0.86),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: ApexColors.navy, width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'APEX.io',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white70, letterSpacing: 0.6),
                              ),
                              const Spacer(),
                              Text(
                                '#$rank/${lb.length}',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: ApexColors.gold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ...lb.take(4).toList().asMap().entries.map((entry) {
                            final i = entry.key;
                            final e = entry.value;
                            final ep = (engine.cellCounts[e.id] / (engine.playableCells > 0 ? engine.playableCells : 1) * 100).toStringAsFixed(1);
                            return Container(
                              margin: const EdgeInsets.only(bottom: 2.5),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: e.isPlayer ? ApexColors.skyBlue : Colors.transparent,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Row(
                                children: [
                                  Text('${i + 1}.', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
                                  const SizedBox(width: 5),
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(color: e.color.fill, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1)),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      e.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white),
                                    ),
                                  ),
                                  Text('$ep%', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white)),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),

                    // TOP-CENTER: Country name + Territory % + Status pills
                    Expanded(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Color(0xFF52B4FF), ApexColors.skyBlue],
                                ),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: ApexColors.navy, width: 2.8),
                                boxShadow: const [BoxShadow(color: ApexColors.navy, offset: Offset(0, 3.5), blurRadius: 0)],
                              ),
                              child: Text(
                                '${engine.activeCountryName.toUpperCase()}  •  ${pct.toStringAsFixed(1)}%',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white, height: 1.05),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (p != null && p.glideBlend > 0.18) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [Color(0xFF5AF2B4), ApexColors.mint],
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: ApexColors.navy, width: 1.8),
                                    ),
                                    child: Text(
                                      'GLIDE +${((p.currentSpeedMul - 1.0) * 100).round().clamp(1, 56)}%',
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ApexColors.coral,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: ApexColors.navy, width: 1.8),
                                  ),
                                  child: Text(
                                    'RIVALS: ${engine.aliveRivalsCount}',
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ApexColors.cream,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: ApexColors.navy, width: 1.8),
                                  ),
                                  child: Text(
                                    '$mins:$secs',
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                  ),
                                ),
                              ],
                            ),
                            if (engine.bannerText != null) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: engine.bannerColor,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: ApexColors.navy, width: 2),
                                ),
                                child: Text(
                                  engine.bannerText!,
                                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // TOP-RIGHT: Circular Minimap + Pause button
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 96,
                          height: 96,
                          child: CustomPaint(painter: MinimapPainter(engine)),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: JuiceButton(
                            height: 44,
                            radius: 14,
                            color: ApexColors.cream,
                            shadowColor: const Color(0xFFCCB9A0),
                            padding: EdgeInsets.zero,
                            onTap: engine.togglePause,
                            child: const Icon(Icons.pause_rounded, color: ApexColors.navy, size: 26),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
