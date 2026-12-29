import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/catalog.dart';
import '../data/world_map.dart';
import '../engine/game_engine.dart';
import '../render/skin_painter.dart';
import 'theme.dart';
import 'widgets.dart';

/// Hierarchical World Conquest Atlas:
///   Level 1: 6 Real-World Continents (pick starting continent, unlock next after conquering!)
///   Level 2: Sequential Country Stage Map inside the selected continent
///   Card: Country Stage Preview showing the exact playable country silhouette & objective.
class WorldAtlasSheet extends StatefulWidget {
  final PlayerProfile profile;
  final GameEngine engine;
  final VoidCallback onClose;
  final ValueChanged<String> onPlayCountry;
  final String? initialContinentId;

  const WorldAtlasSheet({
    super.key,
    required this.profile,
    required this.engine,
    required this.onClose,
    required this.onPlayCountry,
    this.initialContinentId,
  });

  @override
  State<WorldAtlasSheet> createState() => _WorldAtlasSheetState();
}

class _WorldAtlasSheetState extends State<WorldAtlasSheet> {
  String? _openContinentId;
  String? _selectedCountryId;
  String? _lockedToast;

  @override
  void initState() {
    super.initState();
    _openContinentId = widget.initialContinentId ?? widget.profile.activeContinentId;
    if (_openContinentId != null) {
      final cont = findContinent(_openContinentId!);
      _selectedCountryId = widget.profile.nextCountryInContinent(cont.id)?.id ?? cont.countries.first.id;
    }
  }

  void _showLockedHint(String msg) {
    HapticFeedback.lightImpact();
    setState(() => _lockedToast = msg);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && _lockedToast == msg) setState(() => _lockedToast = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final openCont = _openContinentId != null ? findContinent(_openContinentId!) : null;
    final selectedCountry = (openCont != null && _selectedCountryId != null)
        ? openCont.countries.firstWhere((c) => c.id == _selectedCountryId, orElse: () => openCont.countries.first)
        : null;

    return Material(
      color: ApexColors.oceanBottom,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // === LEVEL 1: WORLD CONTINENTS VIEW ===
          if (openCont == null)
            LayoutBuilder(
              builder: (ctx, box) => Stack(
                children: [
                  CustomPaint(
                    size: Size(box.maxWidth, box.maxHeight),
                    painter: _WorldContinentsPainter(profile: p),
                  ),
                  for (final cont in kContinentsDef)
                    _buildContinentPin(cont, box.maxWidth, box.maxHeight, p),
                ],
              ),
            ),

          // === LEVEL 2: CONTINENT SEQUENTIAL COUNTRY STAGES ===
          if (openCont != null)
            LayoutBuilder(
              builder: (ctx, box) => Stack(
                children: [
                  // Softly tinted ocean + continent stage route backdrop
                  CustomPaint(
                    size: Size(box.maxWidth, box.maxHeight),
                    painter: _ContinentStageMapPainter(
                      continent: openCont,
                      profile: p,
                      selectedCountryId: _selectedCountryId,
                    ),
                  ),
                  // Interactive Country silhouette stage nodes
                  for (final country in openCont.countries)
                    _buildCountryStageNode(
                      country,
                      selectedCountry?.id == country.id,
                      selectedCountry != null ? box.maxWidth * 0.62 : box.maxWidth,
                      box.maxHeight,
                      p,
                    ),
                ],
              ),
            ),

          // === TOP HUD ===
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      BackSquareButton(
                        onTap: () {
                          if (openCont != null) {
                            setState(() {
                              _openContinentId = null;
                              _selectedCountryId = null;
                            });
                          } else {
                            widget.onClose();
                          }
                        },
                      ),
                      const SizedBox(width: 10),
                      NavyPill(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Text(
                          openCont != null ? openCont.name : 'WORLD CONQUEST',
                          style: const TextStyle(fontSize: 16, letterSpacing: 0.7),
                        ),
                      ),
                      const Spacer(),
                      FrostedPill(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              openCont != null
                                  ? '${p.conqueredInContinent(openCont.id)} / ${openCont.countries.length} COUNTRIES'
                                  : (p.needsContinentPick
                                      ? 'PICK A STARTING CONTINENT'
                                      : 'CONTINENTS: ${p.conqueredContinents.length} / ${kContinentsDef.length}'),
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              width: 158,
                              height: 9,
                              child: Row(
                                children: List.generate(
                                  openCont != null ? openCont.countries.length : kContinentsDef.length,
                                  (i) {
                                    final filled = openCont != null
                                        ? i < p.conqueredInContinent(openCont.id)
                                        : i < p.conqueredContinents.length;
                                    return Expanded(
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(horizontal: 1),
                                        decoration: BoxDecoration(
                                          color: filled ? ApexColors.skyBlue : ApexColors.navySoft,
                                          borderRadius: BorderRadius.circular(3),
                                          border: Border.all(color: ApexColors.navy, width: 1),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      CoinPill(coins: p.coins),
                    ],
                  ),
                  if (_lockedToast != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: ApexColors.navy,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: ApexColors.gold, width: 2),
                      ),
                      child: Text(
                        _lockedToast!,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: ApexColors.goldLight),
                      ),
                    ),
                  ],
                  const Spacer(),
                  // Bottom Legend
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: FrostedPill(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: openCont == null
                            ? const [
                                _LegendDot(color: ApexColors.skyBlue, label: 'CONQUERED'),
                                SizedBox(width: 12),
                                _LegendDot(color: ApexColors.gold, label: 'AVAILABLE'),
                                SizedBox(width: 12),
                                _LegendDot(color: Color(0xFF94A3B8), label: 'LOCKED'),
                              ]
                            : const [
                                _LegendDot(color: ApexColors.skyBlue, label: 'WON'),
                                SizedBox(width: 12),
                                _LegendDot(color: ApexColors.gold, label: 'CURRENT STAGE'),
                                SizedBox(width: 12),
                                _LegendDot(color: Color(0xFF94A3B8), label: 'LOCKED'),
                              ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // === RIGHT-SIDE COUNTRY STAGE CARD ===
          if (openCont != null && selectedCountry != null)
            SafeArea(
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 18, top: 64, bottom: 18),
                  child: _CountryStageCard(
                    continent: openCont,
                    country: selectedCountry,
                    status: p.getCountryStatus(selectedCountry),
                    onPlay: () {
                      p.activeContinentId = openCont.id;
                      p.activeCountryId = selectedCountry.id;
                      p.save();
                      widget.onPlayCountry(selectedCountry.id);
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildContinentPin(ContinentDef cont, double w, double h, PlayerProfile p) {
    final status = p.getContinentStatus(cont);
    final conquered = p.conqueredInContinent(cont.id);
    final total = cont.countries.length;

    final badgeColor = switch (status) {
      ContinentStatus.conquered => ApexColors.skyBlue,
      ContinentStatus.active => ApexColors.gold,
      ContinentStatus.available => ApexColors.goldLight,
      ContinentStatus.locked => const Color(0xFFCBD5E1),
    };
    final subText = switch (status) {
      ContinentStatus.conquered => '$conquered/$total • WON',
      ContinentStatus.active => '$conquered/$total • ACTIVE',
      ContinentStatus.available => 'START HERE',
      ContinentStatus.locked => 'LOCKED',
    };

    return Positioned(
      left: (cont.cx * w - 66).clamp(8, math.max(8, w - 136)),
      top: (cont.cy * h - 22).clamp(68, math.max(68, h - 84)),
      child: GestureDetector(
        onTap: () {
          if (status == ContinentStatus.locked) {
            final active = p.activeContinent;
            _showLockedHint(
              active != null ? 'Conquer ${active.name} first to unlock ${cont.name}!' : 'Continent locked',
            );
            return;
          }
          p.selectContinent(cont.id);
          HapticFeedback.selectionClick();
          setState(() {
            _openContinentId = cont.id;
            _selectedCountryId = p.nextCountryInContinent(cont.id)?.id ?? cont.countries.last.id;
          });
        },
        child: Container(
          width: 132,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ApexColors.navy, width: 2.4),
            boxShadow: const [BoxShadow(color: ApexColors.navy, offset: Offset(0, 3.5), blurRadius: 0)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (status == ContinentStatus.conquered)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(Icons.workspace_premium_rounded, size: 15, color: ApexColors.goldLight),
                    )
                  else if (status == ContinentStatus.locked)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(Icons.lock_rounded, size: 13, color: ApexColors.navySoft),
                    )
                  else if (status == ContinentStatus.available || status == ContinentStatus.active)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(Icons.flag_rounded, size: 14, color: ApexColors.navy),
                    ),
                  Flexible(
                    child: Text(
                      cont.shortName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        color: status == ContinentStatus.conquered ? Colors.white : ApexColors.navy,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                subText,
                style: TextStyle(
                  fontSize: 9.0,
                  fontWeight: FontWeight.w900,
                  color: status == ContinentStatus.conquered
                      ? Colors.white.withValues(alpha: 0.92)
                      : ApexColors.navySoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCountryStageNode(
    CountryStageDef country,
    bool isSelected,
    double areaW,
    double areaH,
    PlayerProfile p,
  ) {
    final status = p.getCountryStatus(country);
    final x = country.mapPos.dx * areaW;
    final y = country.mapPos.dy * areaH;
    final fillColor = switch (status) {
      CountryStatus.conquered => ApexColors.skyBlue,
      CountryStatus.current => ApexColors.gold,
      CountryStatus.locked => const Color(0xFFB5C0CD),
    };

    return Positioned(
      left: (x - 54).clamp(12, math.max(12, areaW - 116)),
      top: (y - 44).clamp(72, math.max(72, areaH - 110)),
      child: GestureDetector(
        onTap: () {
          if (status == CountryStatus.locked) {
            final prev = findContinent(country.continentId).countries[math.max(0, country.stageIndex - 1)];
            _showLockedHint('Win ${prev.name} first to unlock ${country.name}!');
            return;
          }
          HapticFeedback.selectionClick();
          setState(() => _selectedCountryId = country.id);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (status == CountryStatus.current)
              Container(
                margin: const EdgeInsets.only(bottom: 2),
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: ApexColors.gold,
                  shape: BoxShape.circle,
                  border: Border.all(color: ApexColors.navy, width: 2),
                ),
                child: ClipOval(
                  child: CustomPaint(painter: _PinSpritePainter(p.skinId, p.color)),
                ),
              ),
            Container(
              width: 84,
              height: 58,
              decoration: BoxDecoration(
                color: isSelected ? ApexColors.cream : Colors.white.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? ApexColors.goldDeep : ApexColors.navy,
                  width: isSelected ? 3.2 : 2.2,
                ),
                boxShadow: const [BoxShadow(color: Color(0x331F2436), offset: Offset(0, 3.5), blurRadius: 0)],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(66, 46),
                    painter: _MiniCountryPainter(country.id, fillColor),
                  ),
                  if (status == CountryStatus.locked)
                    const Icon(Icons.lock_rounded, color: ApexColors.navy, size: 22),
                  if (status == CountryStatus.conquered)
                    Positioned(
                      right: 4,
                      top: 3,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: ApexColors.mint,
                          shape: BoxShape.circle,
                          border: Border.all(color: ApexColors.navy, width: 1.5),
                        ),
                        child: const Icon(Icons.check_rounded, size: 12, color: ApexColors.navy),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: status == CountryStatus.current ? ApexColors.gold : ApexColors.cream,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ApexColors.navy, width: 1.6),
              ),
              child: Text(
                '${country.stageIndex + 1}. ${country.name}',
                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountryStageCard extends StatelessWidget {
  final ContinentDef continent;
  final CountryStageDef country;
  final CountryStatus status;
  final VoidCallback onPlay;

  const _CountryStageCard({
    required this.continent,
    required this.country,
    required this.status,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final isFinal = country.isCapital;
    final fillColor = status == CountryStatus.conquered ? ApexColors.skyBlue : ApexColors.neutralGrass;

    return Container(
      width: 316,
      padding: const EdgeInsets.all(16),
      decoration: apexCardDecoration(color: ApexColors.cream, radius: 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: isFinal ? ApexColors.coral : ApexColors.skyBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${continent.name}  •  STAGE ${country.stageIndex + 1} / ${continent.countries.length}',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.4),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            country.name,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: ApexColors.navy),
          ),
          const SizedBox(height: 8),
          // Actual playable country map silhouette preview
          Container(
            height: 92,
            width: double.infinity,
            decoration: BoxDecoration(
              color: ApexColors.oceanTop.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ApexColors.navy, width: 2),
            ),
            child: Center(
              child: CustomPaint(
                size: const Size(140, 82),
                painter: _MiniCountryPainter(country.id, fillColor),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: ApexColors.ivory,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ApexColors.navy, width: 1.6),
            ),
            child: Text(
              'Defeat all ${country.rivalCount} rivals or cover 75% of ${country.name}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: ApexColors.navy),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _rewardChip(Icons.monetization_on_rounded, ApexColors.goldDeep, '+${country.rewardCoins}'),
              const SizedBox(width: 8),
              _rewardChip(Icons.star_rounded, ApexColors.gold, '+${country.rewardXp} XP'),
              const SizedBox(width: 8),
              _rewardChip(Icons.bolt_rounded, ApexColors.coral, country.difficultyLabel),
            ],
          ),
          if (isFinal) ...[
            const SizedBox(height: 8),
            Text(
              'Continent Bonus: +${continent.bonusCoins} Coins & ${continent.rewardLabel}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: ApexColors.skyBlueDeep),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: JuiceButton(
              height: 50,
              radius: 16,
              color: status == CountryStatus.conquered ? ApexColors.skyBlue : ApexColors.mint,
              shadowColor: status == CountryStatus.conquered ? ApexColors.skyBlueDeep : ApexColors.mintDeep,
              onTap: onPlay,
              child: Text(
                status == CountryStatus.conquered ? 'REPLAY MAP' : 'CONQUER',
                style: const TextStyle(fontSize: 17, letterSpacing: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rewardChip(IconData icon, Color color, String label) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: ApexColors.ivory,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: ApexColors.navy, width: 1.6),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: ApexColors.navy),
            ),
          ),
        ],
      ),
    ),
  );
}

class _WorldContinentsPainter extends CustomPainter {
  final PlayerProfile profile;
  _WorldContinentsPainter({required this.profile});

  @override
  void paint(Canvas canvas, Size size) {
    final sea = const RadialGradient(
      center: Alignment.center,
      radius: 0.95,
      colors: [ApexColors.oceanTop, ApexColors.oceanBottom],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..shader = sea);

    // Subtle wave arcs
    final wave = Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Colors.white.withValues(alpha: 0.18);
    for (var i = 0; i < 16; i++) {
      final wx = ((i * 173) % math.max(1, size.width.toInt() - 40)) + 20.0;
      final wy = ((i * 97) % math.max(1, size.height.toInt() - 40)) + 20.0;
      canvas.drawArc(Rect.fromCenter(center: Offset(wx, wy), width: 32, height: 10), 0, math.pi, false, wave);
    }

    // Sea-lane connections
    final lane = Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = Colors.white.withValues(alpha: 0.35);
    for (final (a, b) in kWorldRoads) {
      canvas.drawLine(Offset(a.dx * size.width, a.dy * size.height), Offset(b.dx * size.width, b.dy * size.height), lane);
    }

    for (final c in kContinents) {
      final cont = findContinent(c.continentId);
      final status = profile.getContinentStatus(cont);
      final path = c.buildSmoothPath(size);

      // Coastal glow
      canvas.drawPath(
        path,
        Paint()..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeWidth = 18..color = ApexColors.coastalFoam.withValues(alpha: 0.5),
      );
      // Drop cliff
      canvas.save();
      canvas.translate(0, 6);
      canvas.drawPath(path, Paint()..color = const Color(0xFF7B8575));
      canvas.restore();

      final fillColor = switch (status) {
        ContinentStatus.conquered => ApexColors.skyBlue.withValues(alpha: 0.92),
        ContinentStatus.active => ApexColors.neutralGrass,
        ContinentStatus.available => ApexColors.neutralGrassLight,
        ContinentStatus.locked => const Color(0xFFB4BFA8),
      };
      canvas.drawPath(path, Paint()..color = fillColor);

      final borderColor = switch (status) {
        ContinentStatus.conquered => ApexColors.skyBlueDeep,
        ContinentStatus.active => ApexColors.gold,
        ContinentStatus.available => ApexColors.gold,
        ContinentStatus.locked => ApexColors.navy.withValues(alpha: 0.45),
      };
      canvas.drawPath(
        path,
        Paint()..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeWidth = status == ContinentStatus.locked ? 2.5 : 4.2..color = borderColor,
      );

      for (final tp in c.trees) {
        final p = Offset(tp.dx * size.width, tp.dy * size.height);
        canvas.drawCircle(p, 5.5, Paint()..color = const Color(0xFF428447).withValues(alpha: status == ContinentStatus.locked ? 0.5 : 0.9));
      }
      for (final mp in c.mountains) {
        final p = Offset(mp.dx * size.width, mp.dy * size.height);
        final m = Path()..moveTo(p.dx - 10, p.dy + 7)..lineTo(p.dx, p.dy - 9)..lineTo(p.dx + 10, p.dy + 7)..close();
        canvas.drawPath(m, Paint()..color = const Color(0xFF8B99A5).withValues(alpha: status == ContinentStatus.locked ? 0.5 : 0.9));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WorldContinentsPainter old) => true;
}

class _ContinentStageMapPainter extends CustomPainter {
  final ContinentDef continent;
  final PlayerProfile profile;
  final String? selectedCountryId;

  _ContinentStageMapPainter({
    required this.continent,
    required this.profile,
    this.selectedCountryId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final areaW = selectedCountryId != null ? size.width * 0.62 : size.width;
    final bg = const RadialGradient(
      center: Alignment(-0.2, 0.0),
      radius: 1.0,
      colors: [ApexColors.oceanTop, ApexColors.oceanBottom],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..shader = bg);

    // Draw sequential dashed stage path connecting Country 1 -> 2 -> 3 -> ...
    final pathPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = ApexColors.cream.withValues(alpha: 0.92);
    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = ApexColors.navy;

    for (var i = 0; i < continent.countries.length - 1; i++) {
      final a = continent.countries[i];
      final b = continent.countries[i + 1];
      final pa = Offset(a.mapPos.dx * areaW, a.mapPos.dy * size.height);
      final pb = Offset(b.mapPos.dx * areaW, b.mapPos.dy * size.height);
      canvas.drawLine(pa, pb, outlinePaint);
      canvas.drawLine(
        pa,
        pb,
        pathPaint..color = profile.conqueredCountries.contains(a.id) ? ApexColors.mint : ApexColors.cream,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ContinentStageMapPainter old) => true;
}

class _MiniCountryPainter extends CustomPainter {
  final String countryId;
  final Color fill;
  _MiniCountryPainter(this.countryId, this.fill);

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildCountryPath(countryId, size);
    canvas.save();
    canvas.translate(0, 3);
    canvas.drawPath(path, Paint()..color = ApexColors.navy.withValues(alpha: 0.25));
    canvas.restore();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeWidth = 2.0..color = ApexColors.navy,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniCountryPainter old) => old.countryId != countryId || old.fill != fill;
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: ApexColors.navy, width: 1.6)),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: ApexColors.navy)),
      ],
    );
  }
}

class _PinSpritePainter extends CustomPainter {
  final String skinId;
  final EmpireColor color;
  _PinSpritePainter(this.skinId, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height * 0.58);
    drawSkinPuck(canvas, skinId, color, radius: size.shortestSide * 0.34);
  }

  @override
  bool shouldRepaint(covariant _PinSpritePainter old) => old.skinId != skinId || old.color.id != color.id;
}
