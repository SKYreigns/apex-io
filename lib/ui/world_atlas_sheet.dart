import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/catalog.dart';
import '../data/world_map.dart';
import '../engine/game_engine.dart';
import 'widgets.dart';

class WorldAtlasSheet extends StatefulWidget {
  final PlayerProfile profile;
  final GameEngine engine;
  final VoidCallback onClose;

  const WorldAtlasSheet({
    super.key,
    required this.profile,
    required this.engine,
    required this.onClose,
  });

  @override
  State<WorldAtlasSheet> createState() => _WorldAtlasSheetState();
}

class _WorldAtlasSheetState extends State<WorldAtlasSheet> {
  int _tab = 0; // 0 = World Map & Biomes, 1 = Quests

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return Material(
      color: const Color(0x990B1A30),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 470),
          margin: const EdgeInsets.all(14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F8FC),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white, width: 3.5),
            boxShadow: const [BoxShadow(color: Color(0x450F172A), blurRadius: 28, offset: Offset(0, 12))],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Text('🌍 WORLD CONQUEST ATLAS', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                  const Spacer(),
                  JuiceButton(
                    height: 34,
                    radius: 12,
                    color: _tab == 0 ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1),
                    shadowColor: _tab == 0 ? const Color(0xFF1D4ED8) : const Color(0xFF94A3B8),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onTap: () => setState(() => _tab = 0),
                    child: Text('Atlas & Maps', style: TextStyle(fontSize: 12, color: _tab == 0 ? Colors.white : const Color(0xFF334155))),
                  ),
                  const SizedBox(width: 6),
                  JuiceButton(
                    height: 34,
                    radius: 12,
                    color: _tab == 1 ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                    shadowColor: _tab == 1 ? const Color(0xFFB45309) : const Color(0xFF94A3B8),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onTap: () => setState(() => _tab = 1),
                    child: Text('Quests', style: TextStyle(fontSize: 12, color: _tab == 1 ? Colors.white : const Color(0xFF334155))),
                  ),
                  const SizedBox(width: 8),
                  JuiceButton(
                    height: 36,
                    radius: 12,
                    color: const Color(0xFFEF4444),
                    shadowColor: const Color(0xFFB91C1C),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onTap: widget.onClose,
                    child: const Text('✕'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(child: _tab == 0 ? _buildAtlasTab(p) : _buildQuestsTab(p)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAtlasTab(PlayerProfile p) {
    return Row(
      children: [
        // Live mini interactive world conquest progress map
        Expanded(
          flex: 6,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: CustomPaint(
              size: Size.infinite,
              painter: _CampaignMapPainter(p),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Biomes & Conquered badge count
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'REGIONS CONQUERED: ${p.conqueredRegions.length} / ${kWorldRegions.length}',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Color(0xFF475569)),
              ),
              const SizedBox(height: 8),
              const Text('WORLD MAP THEME', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.separated(
                  itemCount: kBiomes.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 7),
                  itemBuilder: (_, i) {
                    final b = kBiomes[i];
                    final sel = p.biomeId == b.id;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          p.biomeId = b.id;
                          p.notifyAndSave();
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: sel ? const Color(0xFFE0F2FE) : Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: sel ? const Color(0xFF0284C7) : const Color(0xFFCBD5E1), width: sel ? 2.5 : 1.5),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [b.oceanMid, b.landBase]),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(b.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                                  Text(b.subtitle, style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                            if (sel) const Text('✓', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF0284C7))),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuestsTab(PlayerProfile p) {
    return ListView.separated(
      itemCount: kQuests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final q = kQuests[i];
        final cur = (p.questProgress[q.id] ?? 0).clamp(0, q.goal);
        final done = cur >= q.goal;
        final claimed = p.claimedQuests.contains(q.id);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: done && !claimed ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1), width: 2),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(q.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                    Text(q.desc, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: cur / q.goal,
                        minHeight: 8,
                        backgroundColor: const Color(0xFFE2E8F0),
                        valueColor: AlwaysStoppedAnimation<Color>(done ? const Color(0xFF10B981) : const Color(0xFF2563EB)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              JuiceButton(
                height: 38,
                radius: 12,
                color: claimed ? const Color(0xFF94A3B8) : (done ? const Color(0xFF10B981) : const Color(0xFFF59E0B)),
                shadowColor: claimed ? const Color(0xFF64748B) : (done ? const Color(0xFF047857) : const Color(0xFFB45309)),
                onTap: (done && !claimed)
                    ? () {
                        p.claimedQuests.add(q.id);
                        p.coins += q.reward;
                        p.notifyAndSave();
                        HapticFeedback.mediumImpact();
                        setState(() {});
                      }
                    : null,
                child: Text(claimed ? 'DONE ✓' : (done ? 'CLAIM +${q.reward}' : '🪙 ${q.reward}'), style: const TextStyle(fontSize: 12)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CampaignMapPainter extends CustomPainter {
  final PlayerProfile profile;
  _CampaignMapPainter(this.profile);

  @override
  void paint(Canvas canvas, Size size) {
    final b = profile.biome;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = LinearGradient(colors: [b.oceanMid, b.oceanDeep]).createShader(Offset.zero & size),
    );
    for (final c in kContinents) {
      final path = c.buildSmoothPath(size);
      final conquered = profile.conqueredRegions.contains(c.regionId);
      canvas.drawPath(
        path,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = b.coastalShallow.withValues(alpha: 0.45),
      );
      canvas.drawPath(path, Paint()..color = conquered ? profile.color.fill : b.landBase);
      canvas.drawPath(
        path,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = conquered ? Colors.white : b.sandBeach,
      );
    }
    for (final reg in kWorldRegions) {
      final p = Offset(reg.cx * size.width, reg.cy * size.height);
      final conquered = profile.conqueredRegions.contains(reg.id);
      if (conquered) {
        final tp = TextPainter(
          text: const TextSpan(text: '👑', style: TextStyle(fontSize: 14)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2 + 10));
      }
      final lbl = TextPainter(
        text: TextSpan(
          text: reg.shortName,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w900,
            color: conquered ? Colors.white : const Color(0xFF0F172A),
            shadows: [Shadow(color: conquered ? const Color(0x990F172A) : Colors.white, blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      lbl.paint(canvas, p - Offset(lbl.width / 2, lbl.height / 2 - 4));
    }
  }

  @override
  bool shouldRepaint(covariant _CampaignMapPainter old) => true;
}
