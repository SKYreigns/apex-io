import 'package:material_ui/material_ui.dart';
import '../data/catalog.dart';
import '../engine/game_engine.dart';
import '../render/game_painter.dart';
import 'widgets.dart';

class LobbyOverlay extends StatefulWidget {
  final PlayerProfile profile;
  final GameEngine engine;
  final VoidCallback onPlay;
  final VoidCallback onOpenArmory;
  final VoidCallback onOpenAtlas;

  const LobbyOverlay({
    super.key,
    required this.profile,
    required this.engine,
    required this.onPlay,
    required this.onOpenArmory,
    required this.onOpenAtlas,
  });

  @override
  State<LobbyOverlay> createState() => _LobbyOverlayState();
}

class _LobbyOverlayState extends State<LobbyOverlay> {
  late final TextEditingController _nameCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.profile.name);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(
          children: [
            // Top Play Store Bar
            Row(
              children: [
                FrostedPill(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🪙', style: TextStyle(fontSize: 16)),
                      const SizedBox(width: 6),
                      Text(
                        '${p.coins}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFFB45309)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FrostedPill(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Text(
                    '🌍 ${p.conqueredRegions.length}/${kWorldRegions.length}',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0369A1)),
                  ),
                ),
                const Spacer(),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    JuiceButton(
                      height: 42,
                      radius: 15,
                      color: const Color(0xFF0EA5E9),
                      shadowColor: const Color(0xFF0369A1),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      onTap: widget.onOpenAtlas,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [Text('🗺', style: TextStyle(fontSize: 15)), SizedBox(width: 6), Text('WORLD', style: TextStyle(fontSize: 12.5))],
                      ),
                    ),
                    if (p.hasClaimableQuest)
                      Positioned(
                        top: -4,
                        right: -4,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 8),
                JuiceButton(
                  height: 42,
                  radius: 15,
                  color: const Color(0xFF8B5CF6),
                  shadowColor: const Color(0xFF6D28D9),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  onTap: widget.onOpenArmory,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [Text('🎨', style: TextStyle(fontSize: 15)), SizedBox(width: 6), Text('SKINS', style: TextStyle(fontSize: 12.5))],
                  ),
                ),
              ],
            ),

            const Spacer(),

            // Sculpted Play Store Title + Compact Live Avatar Row
            Column(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      'APEX.IO',
                      style: TextStyle(
                        fontSize: 54,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        height: 1.0,
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 10
                          ..strokeJoin = StrokeJoin.round
                          ..color = const Color(0xFF0F2942),
                      ),
                    ),
                    const Text(
                      'APEX.IO',
                      style: TextStyle(
                        fontSize: 54,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        height: 1.0,
                        color: Colors.white,
                        shadows: [Shadow(color: Color(0x660F172A), offset: Offset(0, 6), blurRadius: 12)],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFACC15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [BoxShadow(color: Color(0xFFB45309), offset: Offset(0, 3), blurRadius: 0)],
                  ),
                  child: const Text(
                    'WORLD CONQUEST EDITION',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: Color(0xFF451A03)),
                  ),
                ),
              ],
            ),

            const Spacer(),

            // Bottom Action Bar: Preview Pill + Name + Modes + Giant PLAY button!
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Mini Live Skin Card (taps into Armory)
                GestureDetector(
                  onTap: widget.onOpenArmory,
                  child: Container(
                    width: 116,
                    height: 92,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [BoxShadow(color: Color(0x380F172A), offset: Offset(0, 5), blurRadius: 12)],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: CustomPaint(
                        painter: PodiumPreviewPainter(
                          color: p.color,
                          skinId: p.skinId,
                          patternId: p.patternId,
                          trailId: p.trailId,
                          time: widget.engine.time,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Name & Mode Pills
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Name Input Pill
                      Container(
                        constraints: const BoxConstraints(maxWidth: 260),
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [BoxShadow(color: Color(0x280F172A), offset: Offset(0, 4), blurRadius: 8)],
                        ),
                        alignment: Alignment.center,
                        child: TextField(
                          controller: _nameCtrl,
                          maxLength: 14,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                          decoration: const InputDecoration(
                            counterText: '',
                            border: InputBorder.none,
                            isDense: true,
                            hintText: 'Your Name',
                            hintStyle: TextStyle(color: Color(0xFF94A3B8)),
                          ),
                          onChanged: (v) {
                            p.name = v.trim().isEmpty ? 'Commander' : v.trim();
                            widget.engine.syncPlayerCosmetics();
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Mode selector pills (compact side-by-side row)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: GameMode.values.map((m) {
                          final sel = p.mode == m;
                          return IntrinsicWidth(
                            child: JuiceButton(
                              height: 36,
                              radius: 13,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              color: sel ? const Color(0xFF2563EB) : Colors.white.withValues(alpha: 0.92),
                              shadowColor: sel ? const Color(0xFF1D4ED8) : const Color(0xFF94A3B8),
                              onTap: () => setState(() {
                                p.mode = m;
                                p.notifyAndSave();
                              }),
                              child: Text(
                                m.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: sel ? Colors.white : const Color(0xFF1E293B),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                // Giant Tactile PLAY Button!
                JuiceButton(
                  height: 68,
                  radius: 24,
                  color: const Color(0xFF10B981),
                  shadowColor: const Color(0xFF047857),
                  padding: const EdgeInsets.symmetric(horizontal: 36),
                  onTap: () {
                    p.name = _nameCtrl.text.trim().isEmpty ? 'Commander' : _nameCtrl.text.trim();
                    p.save();
                    widget.onPlay();
                  },
                  child: const Text('PLAY ▶', style: TextStyle(fontSize: 22, letterSpacing: 1.0)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
