import 'package:material_ui/material_ui.dart';
import '../data/catalog.dart';
import '../engine/game_engine.dart';
import '../render/game_painter.dart';
import 'widgets.dart';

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
    final pct = p != null ? (engine.cellCounts[p.id] / GameEngine.totalCells * 100) : 0.0;
    final lb = engine.getLeaderboard();
    final rank = engine.getPlayerRank();

    return Stack(
      children: [
        // Floating Dynamic Thumb Joystick indicator
        if (joyOrigin != null && joyKnob != null)
          Positioned(
            left: joyOrigin!.dx - 46,
            top: joyOrigin!.dy - 46,
            child: IgnorePointer(
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 2.5),
                ),
                child: Center(
                  child: Transform.translate(
                    offset: joyKnob!,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.88),
                        shape: BoxShape.circle,
                        boxShadow: const [BoxShadow(color: Color(0x330F172A), blurRadius: 6, offset: Offset(0, 3))],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                // Top Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Stats + Kill Feed
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            FrostedPill(
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _statCol('AREA', '${pct.toStringAsFixed(1)}%', const Color(0xFF0F172A)),
                                  _divider(),
                                  _statCol('KO', '${engine.runKills}', const Color(0xFFDC2626)),
                                  _divider(),
                                  _statCol('COINS', '+${engine.runCoins}', const Color(0xFFD97706)),
                                  if (engine.profile.mode == GameMode.blitz) ...[
                                    _divider(),
                                    _statCol(
                                      'TIME',
                                      '${engine.modeTimeLeft ~/ 60}:${(engine.modeTimeLeft.toInt() % 60).toString().padLeft(2, '0')}',
                                      const Color(0xFF2563EB),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (p != null && p.combo >= 2 && p.comboTimer > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFACC15),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.white, width: 2),
                                  boxShadow: const [BoxShadow(color: Color(0xFFB45309), offset: Offset(0, 3), blurRadius: 0)],
                                ),
                                child: Text('×${p.combo} COMBO!', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF451A03))),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        // Kill Feed
                        ...engine.feed.take(3).map(
                          (f) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(10),
                                border: Border(left: BorderSide(color: f.color, width: 4)),
                              ),
                              child: Text(f.text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Top-Center Event Toast
                    Expanded(
                      child: Center(
                        child: engine.bannerText != null
                            ? Container(
                                margin: const EdgeInsets.only(top: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                                decoration: BoxDecoration(
                                  color: engine.bannerColor,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white, width: 2.5),
                                  boxShadow: const [BoxShadow(color: Color(0x330F172A), offset: Offset(0, 4), blurRadius: 8)],
                                ),
                                child: Text(
                                  engine.bannerText!,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.6),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),

                    // Top-Right Ranking + Pause
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FrostedPill(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('TOP 4', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF64748B))),
                                  const SizedBox(width: 8),
                                  Text('#$rank', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF2563EB))),
                                ],
                              ),
                              const SizedBox(height: 3),
                              ...lb.take(4).toList().asMap().entries.map((entry) {
                                final idx = entry.key;
                                final e = entry.value;
                                final ep = (engine.cellCounts[e.id] / GameEngine.totalCells * 100).toStringAsFixed(1);
                                return SizedBox(
                                  width: 118,
                                  child: Row(
                                    children: [
                                      Container(width: 8, height: 8, decoration: BoxDecoration(color: e.color.fill, shape: BoxShape.circle)),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          '${idx == 0 ? '👑 ' : ''}${e.name}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 11, fontWeight: e.isPlayer ? FontWeight.w900 : FontWeight.w700, color: const Color(0xFF0F172A)),
                                        ),
                                      ),
                                      Text('$ep%', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        JuiceButton(
                          height: 40,
                          radius: 14,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          color: const Color(0xFF334155),
                          shadowColor: const Color(0xFF0F172A),
                          onTap: engine.togglePause,
                          child: const Text('⏸', style: TextStyle(fontSize: 16)),
                        ),
                      ],
                    ),
                  ],
                ),

                const Spacer(),

                // Bottom Row: Minimap + Ergonomic Circular Thumb Ability Dock
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Live World Atlas Minimap
                    Container(
                      width: 126,
                      height: 84,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [BoxShadow(color: Color(0x380F172A), offset: Offset(0, 4), blurRadius: 10)],
                      ),
                      child: CustomPaint(painter: MinimapPainter(engine)),
                    ),
                    const Spacer(),
                    if (p != null) ...[
                      _abilityCircle(
                        icon: '❄',
                        label: 'EMP',
                        color: const Color(0xFF0EA5E9),
                        cd: p.cdEmp,
                        maxCd: GameEngine.cdEmpMax,
                        onTap: engine.triggerEmp,
                      ),
                      const SizedBox(width: 10),
                      _abilityCircle(
                        icon: '🛡',
                        label: 'SHD',
                        color: const Color(0xFFF59E0B),
                        cd: p.cdShield,
                        maxCd: GameEngine.cdShieldMax,
                        onTap: engine.triggerShield,
                      ),
                      const SizedBox(width: 10),
                      _abilityCircle(
                        icon: '🌀',
                        label: 'WRP',
                        color: const Color(0xFF8B5CF6),
                        cd: p.cdRecall,
                        maxCd: GameEngine.cdRecallMax,
                        onTap: engine.triggerRecall,
                      ),
                      const SizedBox(width: 12),
                      // Primary large circular Dash / Boost thumb button
                      GestureDetector(
                        onTapDown: (_) => engine.dashInput = true,
                        onTapUp: (_) => engine.dashInput = false,
                        onTapCancel: () => engine.dashInput = false,
                        child: SizedBox(
                          width: 78,
                          height: 78,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: const Size(78, 78),
                                painter: RadialCooldownPainter(progress: 1 - (p.energy / 100), color: const Color(0xFF10B981)),
                              ),
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Color(0xFF34D399), Color(0xFF059669)],
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 3),
                                  boxShadow: const [BoxShadow(color: Color(0xFF047857), offset: Offset(0, 4), blurRadius: 0)],
                                ),
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text('⚡', style: TextStyle(fontSize: 22, height: 1.0)),
                                    Text('BOOST', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _statCol(String label, String val, Color color) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Color(0xFF64748B))),
      Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color, height: 1.05)),
    ],
  );

  Widget _divider() => Container(width: 1.5, height: 26, margin: const EdgeInsets.symmetric(horizontal: 10), color: const Color(0xFFE2E8F0));

  Widget _abilityCircle({
    required String icon,
    required String label,
    required Color color,
    required double cd,
    required double maxCd,
    required VoidCallback onTap,
  }) {
    final ready = cd <= 0;
    return GestureDetector(
      onTap: ready ? onTap : null,
      child: SizedBox(
        width: 58,
        height: 58,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.8),
                boxShadow: const [BoxShadow(color: Color(0x380F172A), offset: Offset(0, 4), blurRadius: 4)],
              ),
              child: ready
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(icon, style: const TextStyle(fontSize: 18, height: 1.0)),
                        Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Colors.white)),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
            if (!ready)
              ClipOval(
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(color: const Color(0x8A0F172A)),
                      CustomPaint(
                        size: const Size(58, 58),
                        painter: RadialCooldownPainter(progress: cd / maxCd, color: Colors.white),
                      ),
                      Text(
                        cd < 1 ? cd.toStringAsFixed(1) : '${cd.ceil()}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          shadows: [Shadow(color: Color(0xAA000000), blurRadius: 4)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
