import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/catalog.dart';
import 'theme.dart';
import 'widgets.dart';

/// Clean Phase 1 Missions modal matching approved Screen 6.
class MissionsSheet extends StatefulWidget {
  final PlayerProfile profile;
  final VoidCallback onClose;
  final VoidCallback onGoPlay;

  const MissionsSheet({
    super.key,
    required this.profile,
    required this.onClose,
    required this.onGoPlay,
  });

  @override
  State<MissionsSheet> createState() => _MissionsSheetState();
}

class _MissionsSheetState extends State<MissionsSheet> {
  IconData _missionIcon(String kind) => switch (kind) {
    'flag' => Icons.flag_rounded,
    'swords' => Icons.close_rounded,
    'island' => Icons.public_rounded,
    'trophy' => Icons.emoji_events_rounded,
    _ => Icons.workspace_premium_rounded,
  };

  Color _missionColor(String kind) => switch (kind) {
    'flag' => ApexColors.skyBlue,
    'swords' => ApexColors.coral,
    'island' => ApexColors.goldDeep,
    'trophy' => ApexColors.amber,
    _ => ApexColors.mintDeep,
  };

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    p.syncMissionSnapshots();
    final doneCount = p.completedObjectivesCount;
    final canClaimChest = doneCount >= kQuests.length && !p.chestClaimed;

    return Material(
      color: const Color(0x991F2436),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Column(
            children: [
              // Top bar
              Row(
                children: [
                  BackSquareButton(onTap: widget.onClose),
                  const SizedBox(width: 10),
                  const NavyPill(
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    child: Text('MISSIONS', style: TextStyle(fontSize: 18, letterSpacing: 0.8)),
                  ),
                  const Spacer(),
                  CoinPill(coins: p.coins),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 740),
                    padding: const EdgeInsets.all(16),
                    decoration: apexCardDecoration(color: ApexColors.cream, radius: 26),
                    child: Column(
                      children: [
                        // Top objectives chest milestone bar
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: ApexColors.creamDeep,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: ApexColors.navy, width: 2),
                          ),
                          child: Row(
                            children: [
                              Text(
                                'OBJECTIVES  $doneCount / ${kQuests.length}',
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Container(
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color: ApexColors.navySoft,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: ApexColors.navy, width: 2),
                                  ),
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: (doneCount / kQuests.length).clamp(0.0, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: doneCount >= kQuests.length ? ApexColors.mint : ApexColors.skyBlue,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              GestureDetector(
                                onTap: canClaimChest
                                    ? () {
                                        p.chestClaimed = true;
                                        p.coins += PlayerProfile.objectiveChestReward;
                                        p.notifyAndSave();
                                        HapticFeedback.mediumImpact();
                                        setState(() {});
                                      }
                                    : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: p.chestClaimed
                                        ? ApexColors.mint
                                        : (canClaimChest ? ApexColors.gold : ApexColors.ivory),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: ApexColors.navy, width: 2),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        p.chestClaimed ? Icons.check_circle_rounded : Icons.card_giftcard_rounded,
                                        color: ApexColors.navy,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        p.chestClaimed ? 'DONE' : '+${PlayerProfile.objectiveChestReward}',
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: ListView.separated(
                            itemCount: kQuests.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final q = kQuests[i];
                              final cur = (p.questProgress[q.id] ?? 0).clamp(0, q.goal);
                              final done = cur >= q.goal;
                              final claimed = p.claimedQuests.contains(q.id);
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: ApexColors.ivory,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: done && !claimed ? ApexColors.mintDeep : ApexColors.navy,
                                    width: 2.2,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: _missionColor(q.iconKind).withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: ApexColors.navy, width: 1.8),
                                      ),
                                      child: Icon(_missionIcon(q.iconKind), color: _missionColor(q.iconKind), size: 24),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            q.title,
                                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                          ),
                                          const SizedBox(height: 5),
                                          Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              Container(
                                                height: 14,
                                                decoration: BoxDecoration(
                                                  color: ApexColors.navySoft,
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: ApexColors.navy, width: 1.6),
                                                ),
                                                alignment: Alignment.centerLeft,
                                                child: FractionallySizedBox(
                                                  widthFactor: (cur / q.goal).clamp(0.0, 1.0),
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      color: done ? ApexColors.mint : ApexColors.skyBlue,
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                '$cur / ${q.goal}',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w900,
                                                  color: done ? ApexColors.navy : Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.monetization_on_rounded, color: ApexColors.goldDeep, size: 19),
                                        const SizedBox(width: 3),
                                        Text(
                                          '+${q.reward}',
                                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 10),
                                    SizedBox(
                                      width: 82,
                                      child: JuiceButton(
                                        height: 36,
                                        radius: 12,
                                        padding: EdgeInsets.zero,
                                        color: claimed
                                            ? ApexColors.creamDeep
                                            : (done ? ApexColors.mint : ApexColors.cream),
                                        shadowColor: claimed
                                            ? const Color(0xFFB5A792)
                                            : (done ? ApexColors.mintDeep : const Color(0xFFCCB9A0)),
                                        onTap: claimed
                                            ? null
                                            : () {
                                                if (done) {
                                                  p.claimedQuests.add(q.id);
                                                  p.coins += q.reward;
                                                  p.notifyAndSave();
                                                  HapticFeedback.mediumImpact();
                                                  setState(() {});
                                                } else {
                                                  widget.onGoPlay();
                                                }
                                              },
                                        child: Text(
                                          claimed ? 'DONE' : (done ? 'CLAIM' : 'GO'),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            color: done && !claimed ? Colors.white : ApexColors.navy,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Defeat all rivals or cover 75% of each country to advance through every continent!',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: ApexColors.navySoft),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Simple Phase 1 Local Leaderboard / Ranks modal.
class RanksSheet extends StatelessWidget {
  final PlayerProfile profile;
  final VoidCallback onClose;

  const RanksSheet({
    super.key,
    required this.profile,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final rows = [
      (profile.name, profile.conqueredCountries.length, profile.bestPct, true),
      ('VEX', 12, 64.2, false),
      ('NOVA', 8, 52.8, false),
      ('MIRA', 5, 44.5, false),
      ('ATLAS', 3, 39.1, false),
    ]..sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : b.$3.compareTo(a.$3));

    return Material(
      color: const Color(0x991F2436),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Column(
            children: [
              Row(
                children: [
                  BackSquareButton(onTap: onClose),
                  const SizedBox(width: 10),
                  const NavyPill(
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    child: Text('RANKS', style: TextStyle(fontSize: 18, letterSpacing: 0.8)),
                  ),
                  const Spacer(),
                  CoinPill(coins: profile.coins),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 560),
                    padding: const EdgeInsets.all(16),
                    decoration: apexCardDecoration(color: ApexColors.cream, radius: 26),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _summaryChip('CONTINENTS', '${profile.conqueredContinents.length} / ${kContinentsDef.length}', ApexColors.skyBlue),
                            const SizedBox(width: 8),
                            _summaryChip('COUNTRIES', '${profile.conqueredCountries.length} / $kTotalCountriesCount', ApexColors.mintDeep),
                            const SizedBox(width: 8),
                            _summaryChip('BEST AREA', '${profile.bestPct.toStringAsFixed(1)}%', ApexColors.goldDeep),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: ListView.separated(
                            itemCount: rows.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 7),
                            itemBuilder: (_, i) {
                              final (name, countries, best, isYou) = rows[i];
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: isYou ? const Color(0xFFDFF0FF) : ApexColors.ivory,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: isYou ? ApexColors.skyBlue : ApexColors.navy, width: isYou ? 2.6 : 1.8),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 28,
                                      child: Text('#${i + 1}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: ApexColors.navy)),
                                    ),
                                    Expanded(
                                      child: Text(
                                        isYou ? '$name (YOU)' : name,
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                      ),
                                    ),
                                    Text('$countries countries', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: ApexColors.navySoft)),
                                    const SizedBox(width: 14),
                                    Text('${best.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: ApexColors.skyBlueDeep)),
                                  ],
                                ),
                              );
                            },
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
      ),
    );
  }

  Widget _summaryChip(String label, String val, Color col) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: ApexColors.ivory,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ApexColors.navy, width: 2),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: ApexColors.muted)),
          Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: col)),
        ],
      ),
    ),
  );
}
