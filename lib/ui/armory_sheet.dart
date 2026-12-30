import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/catalog.dart';
import '../engine/game_engine.dart';
import '../render/game_painter.dart';
import '../render/skin_painter.dart';
import 'theme.dart';
import 'widgets.dart';

/// Character Collection ("HEROES") screen matching approved Screen 5.
/// Features 25 cosmetic-only 2D illustrated sprites across 5 categories.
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
  CharacterCategory? _filter; // null = ALL
  late String _previewId;
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _previewId = widget.profile.skinId;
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
    final selectedSkin = kSkins.firstWhere((s) => s.id == _previewId, orElse: () => kSkins.first);
    final owned = p.ownedSkins.contains(selectedSkin.id);
    final equipped = p.skinId == selectedSkin.id;
    final filtered = _filter == null
        ? kSkins
        : kSkins.where((s) => s.category == _filter).toList();

    return Material(
      color: const Color(0xFFD5F2F8),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Soft scenic hill tint behind Heroes screen
          Positioned.fill(
            child: CustomPaint(painter: _SoftHillBgPainter()),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Column(
                children: [
                  // Top Bar
                  Row(
                    children: [
                      BackSquareButton(onTap: widget.onClose),
                      const SizedBox(width: 10),
                      const FrostedPill(
                        padding: EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        child: Text(
                          'HEROES',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: ApexColors.navy, letterSpacing: 0.6),
                        ),
                      ),
                      const Spacer(),
                      CoinPill(coins: p.coins),
                      const SizedBox(width: 8),
                      FrostedPill(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        child: Text(
                          '${p.ownedSkins.length} / ${kSkins.length}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: ApexColors.navy),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Row(
                      children: [
                        // Left Podium Showcase (~36%)
                        Expanded(
                          flex: 37,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                selectedSkin.name,
                                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: ApexColors.navy, letterSpacing: 0.8),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: selectedSkin.category.chipColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: ApexColors.navy, width: 2),
                                    ),
                                    child: Text(
                                      selectedSkin.category.singular,
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: selectedSkin.rarity.color,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: ApexColors.navy, width: 2),
                                    ),
                                    child: Text(
                                      selectedSkin.rarity.label,
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                              Expanded(
                                child: AnimatedBuilder(
                                  animation: _anim,
                                  builder: (_, _) => CustomPaint(
                                    size: Size.infinite,
                                    painter: PodiumPreviewPainter(
                                      color: p.color,
                                      skinId: selectedSkin.id,
                                      patternId: p.patternId,
                                      trailId: p.trailId,
                                      time: _anim.value * 6.28,
                                      showBackdrop: false,
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: ApexColors.cream,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: ApexColors.navy, width: 2),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.shield_outlined, size: 14, color: ApexColors.navy),
                                    SizedBox(width: 5),
                                    Text(
                                      'COSMETIC ONLY',
                                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: 212,
                                child: JuiceButton(
                                  height: 50,
                                  radius: 16,
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  color: equipped
                                      ? ApexColors.skyBlue
                                      : (owned ? ApexColors.mint : ApexColors.gold),
                                  shadowColor: equipped
                                      ? ApexColors.skyBlueDeep
                                      : (owned ? ApexColors.mintDeep : ApexColors.goldDeep),
                                  onTap: () {
                                    if (equipped) return;
                                    if (!owned) {
                                      if (p.coins < selectedSkin.price) {
                                        HapticFeedback.heavyImpact();
                                        return;
                                      }
                                      p.coins -= selectedSkin.price;
                                      p.ownedSkins.add(selectedSkin.id);
                                      HapticFeedback.mediumImpact();
                                    } else {
                                      HapticFeedback.selectionClick();
                                    }
                                    p.skinId = selectedSkin.id;
                                    p.notifyAndSave();
                                    widget.engine.syncPlayerCosmetics();
                                    setState(() {});
                                  },
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (equipped) const Icon(Icons.check_rounded, color: Colors.white, size: 20),
                                        if (equipped) const SizedBox(width: 6),
                                        if (!owned) const Icon(Icons.monetization_on_rounded, color: ApexColors.navy, size: 20),
                                        if (!owned) const SizedBox(width: 5),
                                        Text(
                                          equipped ? 'EQUIPPED' : (owned ? 'EQUIP' : '${selectedSkin.price}'),
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w900,
                                            color: owned ? Colors.white : ApexColors.navy,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Right Cream Collection Grid (~63%)
                        Expanded(
                          flex: 63,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: apexCardDecoration(color: ApexColors.cream, radius: 24),
                            child: Column(
                              children: [
                                // Category Filter Tabs
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      _filterChip('ALL', null),
                                      for (final cat in CharacterCategory.values) ...[
                                        const SizedBox(width: 6),
                                        _filterChip(cat.label, cat),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                // 4-column Sprite Grid
                                Expanded(
                                  child: GridView.builder(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 4,
                                      crossAxisSpacing: 8,
                                      mainAxisSpacing: 8,
                                      childAspectRatio: 0.96,
                                    ),
                                    itemCount: filtered.length,
                                    itemBuilder: (ctx, i) {
                                      final s = filtered[i];
                                      final isOwned = p.ownedSkins.contains(s.id);
                                      final isSelected = _previewId == s.id;
                                      final isEquipped = p.skinId == s.id;
                                      return GestureDetector(
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          setState(() => _previewId = s.id);
                                        },
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? const Color(0xFFFFF3CC)
                                                : (isOwned ? ApexColors.ivory : const Color(0xFFE7E2D8)),
                                            borderRadius: BorderRadius.circular(16),
                                            border: Border.all(
                                              color: isSelected ? ApexColors.goldDeep : ApexColors.navy,
                                              width: isSelected ? 3.2 : 2.0,
                                            ),
                                          ),
                                          child: Stack(
                                            children: [
                                              Column(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Expanded(
                                                    child: Center(
                                                      child: Opacity(
                                                        opacity: isOwned ? 1.0 : 0.55,
                                                        child: CustomPaint(
                                                          size: const Size(52, 52),
                                                          painter: _MiniSpritePainter(s.id, p.color),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  if (isOwned)
                                                    Padding(
                                                      padding: const EdgeInsets.only(bottom: 6),
                                                      child: Text(
                                                        s.name,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                                      ),
                                                    )
                                                  else
                                                    Container(
                                                      width: double.infinity,
                                                      padding: const EdgeInsets.symmetric(vertical: 3),
                                                      decoration: const BoxDecoration(
                                                        color: Color(0xFF94A3B8),
                                                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(13)),
                                                      ),
                                                      child: Row(
                                                        mainAxisAlignment: MainAxisAlignment.center,
                                                        children: [
                                                          const Icon(Icons.monetization_on_rounded, size: 12, color: ApexColors.gold),
                                                          const SizedBox(width: 3),
                                                          Text(
                                                            '${s.price}',
                                                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              if (isEquipped)
                                                Positioned(
                                                  right: 5,
                                                  bottom: 18,
                                                  child: Container(
                                                    width: 18,
                                                    height: 18,
                                                    decoration: BoxDecoration(
                                                      color: ApexColors.skyBlue,
                                                      shape: BoxShape.circle,
                                                      border: Border.all(color: ApexColors.navy, width: 1.6),
                                                    ),
                                                    child: const Icon(Icons.check_rounded, size: 12, color: Colors.white),
                                                  ),
                                                ),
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
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, CharacterCategory? cat) {
    final active = _filter == cat;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _filter = cat);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? ApexColors.navy : ApexColors.ivory,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ApexColors.navy, width: 2),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w900,
            color: active ? Colors.white : ApexColors.navy,
          ),
        ),
      ),
    );
  }
}

class _MiniSpritePainter extends CustomPainter {
  final String skinId;
  final EmpireColor color;
  _MiniSpritePainter(this.skinId, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height * 0.56);
    drawSkinPuck(canvas, skinId, color, radius: size.shortestSide * 0.36);
  }

  @override
  bool shouldRepaint(covariant _MiniSpritePainter old) => old.skinId != skinId || old.color.id != color.id;
}

class _SoftHillBgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sky = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFA7E3F5), Color(0xFFDDF6FA)],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..shader = sky);
    final sea = Rect.fromLTWH(0, size.height * 0.52, size.width, size.height * 0.48);
    canvas.drawRect(sea, Paint()..color = const Color(0xFF5DC4D8));
    final hill = Path()
      ..moveTo(0, size.height * 0.68)
      ..quadraticBezierTo(size.width * 0.25, size.height * 0.50, size.width * 0.58, size.height * 0.68)
      ..quadraticBezierTo(size.width * 0.85, size.height * 0.80, size.width, size.height * 0.62)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFF9CD87A));
  }

  @override
  bool shouldRepaint(covariant _SoftHillBgPainter oldDelegate) => false;
}
