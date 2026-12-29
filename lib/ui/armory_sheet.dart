import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/catalog.dart';
import '../engine/game_engine.dart';
import '../render/game_painter.dart';
import 'widgets.dart';

class ArmorySheet extends StatefulWidget {
  final PlayerProfile profile;
  final GameEngine engine;
  final VoidCallback onClose;

  const ArmorySheet({
    super.key,
    required this.profile,
    required this.engine,
    required this.onClose,
  });

  @override
  State<ArmorySheet> createState() => _ArmorySheetState();
}

class _ArmorySheetState extends State<ArmorySheet> with SingleTickerProviderStateMixin {
  int _tab = 0; // 0 = Skins, 1 = Patterns, 2 = Trails
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return Material(
      color: const Color(0x990B1A30),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 780, maxHeight: 480),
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
              // Header
              Row(
                children: [
                  const Text('🎨 ARMORY & SKINS', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F172A), letterSpacing: 0.5)),
                  const Spacer(),
                  FrostedPill(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text('🪙 ${p.coins}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFFB45309))),
                  ),
                  const SizedBox(width: 8),
                  JuiceButton(
                    height: 38,
                    radius: 14,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    color: const Color(0xFFEF4444),
                    shadowColor: const Color(0xFFB91C1C),
                    onTap: widget.onClose,
                    child: const Text('✕', style: TextStyle(fontSize: 16)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  children: [
                    // Left 3D Animated Podium Showcase
                    SizedBox(
                      width: 220,
                      child: Column(
                        children: [
                          Expanded(
                            child: AnimatedBuilder(
                              animation: _anim,
                              builder: (_, _) => CustomPaint(
                                size: Size.infinite,
                                painter: PodiumPreviewPainter(
                                  color: p.color,
                                  skinId: p.skinId,
                                  patternId: p.patternId,
                                  trailId: p.trailId,
                                  time: _anim.value * 6.28,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(p.skin.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                          Text('${p.pattern.name} • ${p.trail.name}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: 130,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 7,
                              alignment: WrapAlignment.center,
                              children: kEmpireColors.map((c) {
                                final sel = p.colorIdx == c.id;
                                return GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      p.colorIdx = c.id;
                                      p.notifyAndSave();
                                      widget.engine.syncPlayerCosmetics();
                                    });
                                  },
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: c.fill,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: sel ? const Color(0xFF0F172A) : Colors.white, width: sel ? 3 : 2),
                                      boxShadow: [BoxShadow(color: c.deep, offset: const Offset(0, 2), blurRadius: 0)],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    // Right Catalog Tabs + Cards
                    Expanded(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              _tabBtn(0, 'Skins (${kSkins.length})'),
                              const SizedBox(width: 8),
                              _tabBtn(1, 'Patterns (${kPatterns.length})'),
                              const SizedBox(width: 8),
                              _tabBtn(2, 'Trails (${kTrails.length})'),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Expanded(child: _buildGrid()),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabBtn(int idx, String label) {
    final active = _tab == idx;
    return Expanded(
      child: JuiceButton(
        height: 36,
        radius: 13,
        padding: EdgeInsets.zero,
        color: active ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1),
        shadowColor: active ? const Color(0xFF1D4ED8) : const Color(0xFF94A3B8),
        onTap: () => setState(() => _tab = idx),
        child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: active ? Colors.white : const Color(0xFF334155))),
      ),
    );
  }

  Widget _buildGrid() {
    final p = widget.profile;
    final items = _tab == 0
        ? kSkins.map((s) => (s.id, s.name, s.rarity.label, s.rarity.color, s.price, p.ownedSkins.contains(s.id), p.skinId == s.id)).toList()
        : _tab == 1
            ? kPatterns.map((s) => (s.id, s.name, s.desc, const Color(0xFF0284C7), s.price, p.ownedPatterns.contains(s.id), p.patternId == s.id)).toList()
            : kTrails.map((s) => (s.id, s.name, s.desc, const Color(0xFF7C3AED), s.price, p.ownedTrails.contains(s.id), p.trailId == s.id)).toList();

    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 6),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1.5,
      ),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final (id, name, sub, badgeColor, price, owned, eq) = items[i];
        return GestureDetector(
          onTap: () {
            if (!owned) {
              if (p.coins < price) {
                HapticFeedback.heavyImpact();
                return;
              }
              p.coins -= price;
              if (_tab == 0) {
                p.ownedSkins.add(id);
              } else if (_tab == 1) {
                p.ownedPatterns.add(id);
              } else {
                p.ownedTrails.add(id);
              }
              HapticFeedback.mediumImpact();
            } else {
              HapticFeedback.selectionClick();
            }
            if (_tab == 0) {
              p.skinId = id;
            } else if (_tab == 1) {
              p.patternId = id;
            } else {
              p.trailId = id;
            }
            p.notifyAndSave();
            widget.engine.syncPlayerCosmetics();
            setState(() {});
          },
          child: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: eq ? const Color(0xFFE0F2FE) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: eq ? const Color(0xFF0284C7) : const Color(0xFFCBD5E1),
                width: eq ? 2.5 : 1.5,
              ),
              boxShadow: const [BoxShadow(color: Color(0x160F172A), offset: Offset(0, 3), blurRadius: 0)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: badgeColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
                      child: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: badgeColor)),
                    ),
                    const SizedBox(height: 4),
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                  ],
                ),
                Text(
                  eq ? 'EQUIPPED' : (owned ? 'EQUIP' : '🪙 $price'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: eq ? const Color(0xFF0284C7) : (owned ? const Color(0xFF059669) : const Color(0xFFD97706)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
