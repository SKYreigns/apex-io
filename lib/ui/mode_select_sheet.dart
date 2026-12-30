import 'package:material_ui/material_ui.dart';
import '../data/catalog.dart';
import '../engine/game_engine.dart';
import 'theme.dart';
import 'widgets.dart';

/// Polished Mode Selection screen with visually distinct 2.5D mode cards,
/// clear descriptions, bot/arena tags, active selection states, and quick PLAY.
class ModeSelectSheet extends StatelessWidget {
  final GameEngine engine;
  final VoidCallback onClose;
  final ValueChanged<GameModeId> onPlayMode;

  const ModeSelectSheet({
    super.key,
    required this.engine,
    required this.onClose,
    required this.onPlayMode,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final activeCountry = engine.activeCountryRecord;
        final arenaLabel = activeCountry != null
            ? '${activeCountry.arenaTierLabel} • ${activeCountry.scaledBotCount} BOTS'
            : '${engine.currentRivalCount} BOTS';

        return Material(
          color: const Color(0xFFBCEAF5),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      BackSquareButton(onTap: onClose),
                      const SizedBox(width: 10),
                      const FrostedPill(
                        padding: EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        child: Text(
                          'GAME MODES',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: ApexColors.navy,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const Spacer(),
                      FrostedPill(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        child: Text(
                          '${engine.activeCountryName.toUpperCase()}  •  $arenaLabel',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: Row(
                      children: [
                        for (var i = 0; i < kGameModes.length; i++) ...[
                          if (i > 0) const SizedBox(width: 14),
                          Expanded(
                            child: _ModeCard(
                              mode: kGameModes[i],
                              selected: engine.activeMode == kGameModes[i].id,
                              onSelect: () => engine.setGameMode(kGameModes[i].id),
                              onPlay: () => onPlayMode(kGameModes[i].id),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ModeCard extends StatelessWidget {
  final GameModeDef mode;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onPlay;

  const _ModeCard({
    required this.mode,
    required this.selected,
    required this.onSelect,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: selected
                ? [const Color(0xFFFFFCF5), const Color(0xFFFFF3CC)]
                : [Colors.white, ApexColors.cream],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? mode.accentDeep : ApexColors.navy,
            width: selected ? 4.0 : 2.8,
          ),
          boxShadow: [
            BoxShadow(
              color: selected ? mode.accentDeep.withValues(alpha: 0.45) : const Color(0x381F2436),
              offset: const Offset(0, 6),
              blurRadius: 0,
            ),
          ],
        ),
        child: Column(
          children: [
            // Tag + Selected badge
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: mode.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: mode.accentDeep, width: 1.4),
                  ),
                  child: Text(
                    mode.tag,
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: mode.accentDeep),
                  ),
                ),
                const Spacer(),
                if (selected)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: mode.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: ApexColors.navy, width: 1.8),
                    ),
                    child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                  ),
              ],
            ),
            const Spacer(),
            // 2.5D mode emblem
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color.lerp(mode.accent, Colors.white, 0.25)!, mode.accent],
                ),
                shape: BoxShape.circle,
                border: Border.all(color: ApexColors.navy, width: 3.0),
                boxShadow: [
                  BoxShadow(color: mode.accentDeep, offset: const Offset(0, 5), blurRadius: 0),
                ],
              ),
              child: Icon(mode.icon, color: Colors.white, size: 38),
            ),
            const SizedBox(height: 12),
            Text(
              mode.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: ApexColors.navy, letterSpacing: 0.3),
            ),
            const SizedBox(height: 2),
            Text(
              mode.subtitle,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: mode.accentDeep),
            ),
            const SizedBox(height: 8),
            Text(
              mode.description,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ApexColors.muted, height: 1.25),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: JuiceButton(
                height: 44,
                radius: 14,
                color: selected ? ApexColors.mint : mode.accent,
                shadowColor: selected ? ApexColors.mintDeep : mode.accentDeep,
                onTap: onPlay,
                child: Text(
                  selected ? 'PLAY NOW' : 'SELECT & PLAY',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
