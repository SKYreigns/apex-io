import 'package:material_ui/material_ui.dart';
import '../data/catalog.dart';
import '../engine/game_engine.dart';
import '../render/game_painter.dart';
import '../render/skin_painter.dart';
import 'theme.dart';
import 'widgets.dart';

class LobbyOverlay extends StatelessWidget {
  final PlayerProfile profile;
  final GameEngine engine;
  final VoidCallback onPlay;
  final VoidCallback onOpenArmory;
  final VoidCallback onOpenAtlas;
  final VoidCallback? onOpenModes;
  final VoidCallback onOpenMissions;
  final VoidCallback onOpenRanks;
  final VoidCallback onOpenSettings;

  const LobbyOverlay({
    super.key,
    required this.profile,
    required this.engine,
    required this.onPlay,
    required this.onOpenArmory,
    required this.onOpenAtlas,
    this.onOpenModes,
    required this.onOpenMissions,
    required this.onOpenRanks,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final cm = p.conquest;
    final country = p.currentCountryRecord;
    final cont = p.currentContinentRecord;
    final countryPct = (cm != null && country != null) ? cm.countryPermanentPct(country.id) : 0.0;
    final badgeTitle = country != null
        ? '${country.flagEmoji} ${country.name}  •  ${countryPct.toStringAsFixed(0)}%'
        : 'WORLD CONQUEST  •  0%';
    final badgeFrac = (cm != null && cont != null)
        ? (countryPct >= 99.5 ? cm.continentCompletionPct(cont.id) / 100.0 : countryPct / 100.0)
        : 0.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Sunlit 2.5D illustrated miniature island kingdom backdrop
        const _LobbyScenicBackdrop(),

        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Column(
              children: [
                // Top Bar: Profile pill (left) | Coins + Settings (right)
                Row(
                  children: [
                    _ProfilePill(profile: p),
                    const Spacer(),
                    CoinPill(coins: p.coins),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: JuiceButton(
                        height: 44,
                        radius: 14,
                        color: ApexColors.cream,
                        shadowColor: const Color(0xFFCCB9A0),
                        padding: EdgeInsets.zero,
                        onTap: onOpenSettings,
                        child: const Icon(Icons.settings_rounded, color: ApexColors.navy, size: 24),
                      ),
                    ),
                  ],
                ),

                // Center Area: APEX.io logo + Podium + Continent/Country stage badge
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            OutlinedTitle('APEX', fontSize: 50, fillColor: ApexColors.cream, strokeWidth: 9),
                            OutlinedTitle('.io', fontSize: 50, fillColor: ApexColors.gold, strokeWidth: 9),
                          ],
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: onOpenArmory,
                          child: SizedBox(
                            width: 240,
                            height: 148,
                            child: CustomPaint(
                              painter: PodiumPreviewPainter(
                                color: p.color,
                                skinId: p.skinId,
                                patternId: p.patternId,
                                trailId: p.trailId,
                                time: engine.time,
                                showBackdrop: false,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: onOpenAtlas,
                          child: FrostedPill(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            radius: 16,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  badgeTitle,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: ApexColors.navy,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                SizedBox(
                                  width: 170,
                                  height: 9,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: ApexColors.navySoft,
                                        border: Border.all(color: ApexColors.navy, width: 1.5),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: badgeFrac.clamp(0.0, 1.0),
                                        child: Container(
                                          color: badgeFrac >= 1.0 ? ApexColors.mint : ApexColors.skyBlue,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Bottom Bar: 4 Secondary Nav buttons (left) | Giant PLAY CTA (right)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _NavTile(
                      icon: Icons.map_rounded,
                      label: 'MAP',
                      iconColor: ApexColors.skyBlueDeep,
                      onTap: onOpenAtlas,
                    ),
                    const SizedBox(width: 10),
                    _NavTile(
                      icon: Icons.pets_rounded,
                      label: 'HEROES',
                      iconColor: ApexColors.amberDeep,
                      onTap: onOpenArmory,
                    ),
                    const SizedBox(width: 10),
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _NavTile(
                          icon: Icons.assignment_rounded,
                          label: 'MISSIONS',
                          iconColor: ApexColors.navySoft,
                          onTap: onOpenMissions,
                        ),
                        if (p.hasClaimableQuest)
                          Positioned(
                            top: -4,
                            right: -4,
                            child: Container(
                              width: 15,
                              height: 15,
                              decoration: BoxDecoration(
                                color: ApexColors.coral,
                                shape: BoxShape.circle,
                                border: Border.all(color: ApexColors.navy, width: 2),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 10),
                    _NavTile(
                      icon: Icons.emoji_events_rounded,
                      label: 'RANKS',
                      iconColor: ApexColors.goldDeep,
                      onTap: onOpenRanks,
                    ),
                    const Spacer(),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (onOpenModes != null) ...[
                          GestureDetector(
                            onTap: onOpenModes,
                            child: FrostedPill(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              radius: 14,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(engine.activeModeDef.icon, size: 14, color: engine.activeModeDef.accentDeep),
                                  const SizedBox(width: 5),
                                  Text(
                                    engine.activeModeDef.title,
                                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.unfold_more_rounded, size: 14, color: ApexColors.muted),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        SizedBox(
                          width: 210,
                          child: JuiceButton(
                            height: 64,
                            radius: 22,
                            color: ApexColors.mint,
                            shadowColor: ApexColors.mintDeep,
                            onTap: onPlay,
                            child: const Text(
                              'PLAY',
                              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfilePill extends StatelessWidget {
  final PlayerProfile profile;
  const _ProfilePill({required this.profile});

  @override
  Widget build(BuildContext context) {
    return FrostedPill(
      padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
      radius: 28,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFD9F3FA),
              shape: BoxShape.circle,
              border: Border.all(color: ApexColors.navy, width: 2.5),
            ),
            child: ClipOval(
              child: CustomPaint(
                painter: _AvatarHeadPainter(profile.skinId, profile.color),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                profile.name,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: ApexColors.navy, height: 1.05),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: ApexColors.gold,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ApexColors.navy, width: 1.5),
                    ),
                    child: Text(
                      'LV ${profile.level}',
                      style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 68,
                    height: 9,
                    decoration: BoxDecoration(
                      color: ApexColors.navySoft,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: ApexColors.navy, width: 1.5),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: profile.levelProgress.clamp(0.08, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: ApexColors.skyBlue,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AvatarHeadPainter extends CustomPainter {
  final String skinId;
  final EmpireColor color;
  _AvatarHeadPainter(this.skinId, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height * 0.56);
    drawSkinPuck(canvas, skinId, color, radius: size.shortestSide * 0.36);
  }

  @override
  bool shouldRepaint(covariant _AvatarHeadPainter old) => old.skinId != skinId || old.color.id != color.id;
}

class _NavTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color iconColor;
  final VoidCallback onTap;

  const _NavTile({
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 74,
      child: JuiceButton(
        height: 66,
        radius: 18,
        color: ApexColors.cream,
        shadowColor: const Color(0xFFCCB9A0),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 26),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: ApexColors.navy, letterSpacing: 0.2),
            ),
          ],
        ),
      ),
    );
  }
}

class _LobbyScenicBackdrop extends StatelessWidget {
  const _LobbyScenicBackdrop();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _IslandKingdomPainter());
  }
}

class _IslandKingdomPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Bright sky gradient
    final sky = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF98DCF2), Color(0xFFD5F4F8)],
    ).createShader(Rect.fromLTWH(0, 0, w, h * 0.56));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.56), Paint()..shader = sky);

    // Soft clouds
    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.85);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.14, h * 0.28), width: w * 0.16, height: h * 0.14), cloud);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.86, h * 0.26), width: w * 0.18, height: h * 0.15), cloud);

    // Distant ocean
    final sea = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF47C5D9), Color(0xFF289FC4)],
    ).createShader(Rect.fromLTWH(0, h * 0.44, w, h * 0.56));
    canvas.drawRect(Rect.fromLTWH(0, h * 0.44, w, h * 0.56), Paint()..shader = sea);

    // Foam curves
    final foam = Paint()..color = const Color(0xFFA9ECF4)..style = PaintingStyle.stroke..strokeWidth = 6;
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.72), width: w * 0.86, height: h * 0.62), foam);

    // Left sunlit sandy beach + island hill
    final beach = Path()
      ..moveTo(w * 0.08, h * 0.88)
      ..quadraticBezierTo(w * 0.26, h * 0.42, w * 0.68, h * 0.46)
      ..quadraticBezierTo(w * 0.96, h * 0.50, w * 1.04, h * 0.78)
      ..lineTo(w * 1.04, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(beach, Paint()..color = ApexColors.sand);

    final grass = Path()
      ..moveTo(w * 0.14, h * 0.94)
      ..quadraticBezierTo(w * 0.28, h * 0.46, w * 0.72, h * 0.42)
      ..quadraticBezierTo(w * 0.96, h * 0.44, w * 1.04, h * 0.70)
      ..lineTo(w * 1.04, h)
      ..lineTo(w * 0.20, h)
      ..close();
    canvas.drawPath(grass, Paint()..color = const Color(0xFF9AD975));

    // Distant castle silhouette (left)
    final cBase = Offset(w * 0.24, h * 0.41);
    final st = Paint()..color = const Color(0xFFC8C5BC);
    final outline = Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = ApexColors.navy;
    final keep = Rect.fromCenter(center: cBase, width: 46, height: 34);
    canvas.drawRect(keep, st);
    canvas.drawRect(keep, outline);
    final tower = Rect.fromCenter(center: cBase + const Offset(0, -18), width: 22, height: 28);
    canvas.drawRect(tower, st);
    canvas.drawRect(tower, outline);
    // Blue banner on castle
    canvas.drawLine(cBase + const Offset(0, -32), cBase + const Offset(0, -48), outline);
    canvas.drawPath(
      Path()
        ..moveTo(cBase.dx, cBase.dy - 48)
        ..lineTo(cBase.dx + 14, cBase.dy - 44)
        ..lineTo(cBase.dx, cBase.dy - 40)
        ..close(),
      Paint()..color = ApexColors.skyBlue,
    );

    // Fluttering sky-blue player flag on right hill
    final fp = Offset(w * 0.80, h * 0.36);
    canvas.drawLine(fp, fp + const Offset(0, 56), Paint()..color = const Color(0xFF8C6239)..strokeWidth = 4..strokeCap = StrokeCap.round);
    final flag = Path()
      ..moveTo(fp.dx + 2, fp.dy)
      ..lineTo(fp.dx + 44, fp.dy + 6)
      ..lineTo(fp.dx + 34, fp.dy + 15)
      ..lineTo(fp.dx + 44, fp.dy + 24)
      ..lineTo(fp.dx + 2, fp.dy + 26)
      ..close();
    canvas.drawPath(flag, Paint()..color = ApexColors.skyBlue);
    canvas.drawPath(flag, outline);

    // Pine trees
    for (final pt in [
      Offset(w * 0.72, h * 0.45),
      Offset(w * 0.76, h * 0.49),
      Offset(w * 0.89, h * 0.56),
      Offset(w * 0.17, h * 0.48),
      Offset(w * 0.94, h * 0.61),
    ]) {
      final p = Path()..moveTo(pt.dx - 11, pt.dy + 16)..lineTo(pt.dx, pt.dy - 14)..lineTo(pt.dx + 11, pt.dy + 16)..close();
      canvas.drawPath(p, Paint()..color = const Color(0xFF55A25A));
      canvas.drawPath(p, outline);
    }
  }

  @override
  bool shouldRepaint(covariant _IslandKingdomPainter oldDelegate) => false;
}
