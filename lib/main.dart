import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'data/catalog.dart';
import 'engine/game_engine.dart';
import 'render/game_painter.dart';
import 'ui/armory_sheet.dart';
import 'ui/hud_overlay.dart';
import 'ui/lobby_screen.dart';
import 'ui/missions_sheet.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';
import 'ui/world_atlas_sheet.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final profile = PlayerProfile();
  await profile.load();
  runApp(ApexIoApp(profile: profile));
}

class ApexIoApp extends StatelessWidget {
  final PlayerProfile profile;
  const ApexIoApp({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'APEX.io',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: ApexColors.oceanTop,
        colorScheme: ColorScheme.fromSeed(seedColor: ApexColors.skyBlue),
      ),
      home: GameShell(profile: profile),
    );
  }
}

class GameShell extends StatefulWidget {
  final PlayerProfile profile;
  const GameShell({super.key, required this.profile});

  @override
  State<GameShell> createState() => _GameShellState();
}

class _GameShellState extends State<GameShell> with SingleTickerProviderStateMixin {
  late final GameEngine _engine;
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;

  bool _showArmory = false;
  bool _showAtlas = false;
  bool _showMissions = false;
  bool _showRanks = false;
  bool _showSettings = false;
  String? _atlasInitialContinentId;

  Offset? _joyOrigin;
  Offset? _joyKnob;
  final FocusNode _focus = FocusNode();
  final Set<LogicalKeyboardKey> _pressed = {};

  @override
  void initState() {
    super.initState();
    _engine = GameEngine(widget.profile);
    _engine.addListener(_onEngineChanged);
    _ticker = createTicker(_onTick)..start();
  }

  void _onEngineChanged() {
    if (mounted) setState(() {});
  }

  void _onTick(Duration elapsed) {
    final dt = (_lastElapsed == Duration.zero)
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1000000.0).clamp(0.001, 0.05);
    _lastElapsed = elapsed;

    if (_engine.phase == MatchPhase.playing && _joyOrigin == null) {
      double kx = 0, ky = 0;
      if (_pressed.contains(LogicalKeyboardKey.arrowUp) || _pressed.contains(LogicalKeyboardKey.keyW)) ky -= 1;
      if (_pressed.contains(LogicalKeyboardKey.arrowDown) || _pressed.contains(LogicalKeyboardKey.keyS)) ky += 1;
      if (_pressed.contains(LogicalKeyboardKey.arrowLeft) || _pressed.contains(LogicalKeyboardKey.keyA)) kx -= 1;
      if (_pressed.contains(LogicalKeyboardKey.arrowRight) || _pressed.contains(LogicalKeyboardKey.keyD)) kx += 1;
      if (kx != 0 || ky != 0) _engine.steerAngle = math.atan2(ky, kx);
      _engine.dashInput = false;
    }

    _engine.tick(dt);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    _engine.removeListener(_onEngineChanged);
    _engine.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _anyModalOpen => _showArmory || _showAtlas || _showMissions || _showRanks || _showSettings;

  void _closeAllModals() {
    setState(() {
      _showArmory = false;
      _showAtlas = false;
      _showMissions = false;
      _showRanks = false;
      _showSettings = false;
    });
  }

  void _handlePlayFromHome() {
    if (widget.profile.needsContinentPick) {
      setState(() {
        _atlasInitialContinentId = null;
        _showAtlas = true;
      });
    } else {
      _engine.startMatch();
    }
  }

  void _handleKey(KeyEvent e) {
    if (e is KeyDownEvent) {
      _pressed.add(e.logicalKey);
      if (e.logicalKey == LogicalKeyboardKey.keyP || e.logicalKey == LogicalKeyboardKey.escape) {
        if (_anyModalOpen) {
          _closeAllModals();
        } else {
          _engine.togglePause();
        }
      }
    } else if (e is KeyUpEvent) {
      _pressed.remove(e.logicalKey);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: KeyboardListener(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _handleKey,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Fullscreen Live Country-Shaped Arena Canvas
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) {
                if (_engine.phase != MatchPhase.playing) return;
                setState(() {
                  _joyOrigin = d.localPosition;
                  _joyKnob = Offset.zero;
                });
              },
              onPanUpdate: (d) {
                if (_engine.phase != MatchPhase.playing || _joyOrigin == null) return;
                final delta = d.localPosition - _joyOrigin!;
                final dist = delta.distance;
                const maxR = 38.0;
                final clamped = dist > maxR ? delta / dist * maxR : delta;
                if (dist > 8) _engine.steerAngle = math.atan2(delta.dy, delta.dx);
                setState(() => _joyKnob = clamped);
              },
              onPanEnd: (_) => setState(() {
                _joyOrigin = null;
                _joyKnob = null;
              }),
              onPanCancel: () => setState(() {
                _joyOrigin = null;
                _joyKnob = null;
              }),
              child: CustomPaint(
                painter: GamePainter(_engine),
                isComplex: true,
                willChange: true,
              ),
            ),

            // Home Screen
            if (_engine.phase == MatchPhase.lobby && !_anyModalOpen)
              LobbyOverlay(
                profile: widget.profile,
                engine: _engine,
                onPlay: _handlePlayFromHome,
                onOpenArmory: () => setState(() => _showArmory = true),
                onOpenAtlas: () => setState(() {
                  _atlasInitialContinentId = null;
                  _showAtlas = true;
                }),
                onOpenMissions: () => setState(() => _showMissions = true),
                onOpenRanks: () => setState(() => _showRanks = true),
                onOpenSettings: () => setState(() => _showSettings = true),
              ),

            // Minimal Gameplay HUD
            if (_engine.phase == MatchPhase.playing)
              HudOverlay(engine: _engine, joyOrigin: _joyOrigin, joyKnob: _joyKnob),

            // Pause Modal
            if (_engine.phase == MatchPhase.paused) _buildPauseModal(),

            // Match Victory / Results Screen
            if (_engine.phase == MatchPhase.gameOver && !_anyModalOpen) _buildGameOverModal(),

            // HEROES Character Collection
            if (_showArmory)
              ArmorySheet(
                profile: widget.profile,
                engine: _engine,
                onClose: () => setState(() => _showArmory = false),
              ),

            // Hierarchical World Conquest Map (Continents -> Countries)
            if (_showAtlas)
              WorldAtlasSheet(
                profile: widget.profile,
                engine: _engine,
                initialContinentId: _atlasInitialContinentId,
                onClose: () => setState(() => _showAtlas = false),
                onPlayCountry: (countryId) {
                  setState(() => _showAtlas = false);
                  _engine.startMatch(countryId: countryId);
                },
              ),

            // Missions Screen
            if (_showMissions)
              MissionsSheet(
                profile: widget.profile,
                onClose: () => setState(() => _showMissions = false),
                onGoPlay: () {
                  setState(() => _showMissions = false);
                  _handlePlayFromHome();
                },
              ),

            // Ranks Leaderboard
            if (_showRanks)
              RanksSheet(
                profile: widget.profile,
                onClose: () => setState(() => _showRanks = false),
              ),

            // Settings Modal
            if (_showSettings) _buildSettingsModal(),
          ],
        ),
      ),
    );
  }

  Widget _buildPauseModal() {
    return Material(
      color: const Color(0x881F2436),
      child: Center(
        child: Container(
          width: 300,
          padding: const EdgeInsets.all(22),
          decoration: apexCardDecoration(color: ApexColors.cream, radius: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('PAUSED', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: ApexColors.navy)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: JuiceButton(
                  color: ApexColors.mint,
                  shadowColor: ApexColors.mintDeep,
                  onTap: _engine.togglePause,
                  child: const Text('RESUME', style: TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: JuiceButton(
                  color: ApexColors.skyBlue,
                  shadowColor: ApexColors.skyBlueDeep,
                  onTap: () => _engine.startMatch(),
                  child: const Text('RESTART', style: TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: JuiceButton(
                  color: ApexColors.creamDeep,
                  shadowColor: const Color(0xFFBBA88D),
                  onTap: _engine.returnToLobby,
                  child: const Text('HOME', style: TextStyle(fontSize: 16, color: ApexColors.navy)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsModal() {
    final p = widget.profile;
    final ctrl = TextEditingController(text: p.name);
    return Material(
      color: const Color(0x881F2436),
      child: Center(
        child: Container(
          width: 330,
          padding: const EdgeInsets.all(20),
          decoration: apexCardDecoration(color: ApexColors.cream, radius: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Text('SETTINGS', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: ApexColors.navy)),
                  const Spacer(),
                  BackSquareButton(size: 36, onTap: () => setState(() => _showSettings = false)),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: ApexColors.ivory,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ApexColors.navy, width: 2),
                ),
                child: TextField(
                  controller: ctrl,
                  maxLength: 14,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: ApexColors.navy),
                  decoration: const InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                    labelText: 'Player Name',
                    labelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ApexColors.muted),
                  ),
                  onSubmitted: (v) {
                    p.name = v.trim().isEmpty ? 'KAI' : v.trim().toUpperCase();
                    p.notifyAndSave();
                    _engine.syncPlayerCosmetics();
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('SOUND FX', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: ApexColors.navy)),
                  const Spacer(),
                  JuiceButton(
                    height: 36,
                    radius: 12,
                    color: p.muted ? ApexColors.coral : ApexColors.mint,
                    shadowColor: p.muted ? ApexColors.coralDeep : ApexColors.mintDeep,
                    onTap: () {
                      p.muted = !p.muted;
                      p.notifyAndSave();
                      setState(() {});
                    },
                    child: Text(p.muted ? 'OFF' : 'ON', style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: JuiceButton(
                  height: 44,
                  color: ApexColors.skyBlue,
                  shadowColor: ApexColors.skyBlueDeep,
                  onTap: () {
                    p.name = ctrl.text.trim().isEmpty ? 'KAI' : ctrl.text.trim().toUpperCase();
                    p.notifyAndSave();
                    _engine.syncPlayerCosmetics();
                    setState(() => _showSettings = false);
                  },
                  child: const Text('SAVE', style: TextStyle(fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Match Victory / Results Screen showing Country & Continent Stage progression.
  Widget _buildGameOverModal() {
    final res = _engine.lastMatchResult;
    final won = res?.won ?? _engine.runWon;
    final rank = res?.rank ?? _engine.getPlayerRank();
    final finalPct = res?.finalPct ?? _engine.runPeakPct;
    final elims = res?.eliminations ?? _engine.runKills;
    final totalRivals = res?.totalRivals ?? _engine.currentRivalCount;
    final coins = res?.coinsEarned ?? _engine.runCoins;
    final xp = res?.xpEarned ?? _engine.runXp;
    final countryName = res?.countryName ?? _engine.activeCountry.name;
    final contName = res?.continentName ?? _engine.activeContinent.name;
    final contId = res?.continentId ?? _engine.activeContinent.id;
    final totalStages = res?.totalStages ?? _engine.activeContinent.countries.length;
    final conqueredInCont = widget.profile.conqueredInContinent(contId);
    final contWon = res?.continentJustConquered ?? false;
    final worldWon = res?.worldConquered ?? false;
    final nextCountryId = res?.nextCountryId;
    final nextCountryName = res?.nextCountryName;

    final ribbonText = worldWon
        ? 'WORLD CONQUERED!'
        : contWon
            ? '$contName WON!'
            : (won ? 'COUNTRY WON!' : 'DEFEATED');
    final primaryBtnLabel = contWon
        ? 'NEXT CONTINENT'
        : (won && nextCountryId != null ? 'NEXT COUNTRY' : (won ? 'WORLD MAP' : 'TRY AGAIN'));

    return Material(
      color: const Color(0x991F2436),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Golden top ribbon banner
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 8),
                    decoration: BoxDecoration(
                      color: won ? ApexColors.gold : ApexColors.coral,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: ApexColors.navy, width: 3.2),
                      boxShadow: const [BoxShadow(color: ApexColors.navy, offset: Offset(0, 4), blurRadius: 0)],
                    ),
                    child: OutlinedTitle(
                      ribbonText,
                      fontSize: 24,
                      fillColor: Colors.white,
                      strokeWidth: 5,
                    ),
                  ),
                  if (won)
                    const Positioned(
                      top: -20,
                      child: Icon(Icons.workspace_premium_rounded, color: ApexColors.gold, size: 32),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // Main warm cream results card
              Container(
                width: 610,
                padding: const EdgeInsets.all(20),
                decoration: apexCardDecoration(color: ApexColors.cream, radius: 26),
                child: Row(
                  children: [
                    // Left column: character podium + rank badge
                    SizedBox(
                      width: 175,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 155,
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: PodiumPreviewPainter(
                                color: widget.profile.color,
                                skinId: widget.profile.skinId,
                                patternId: widget.profile.patternId,
                                trailId: widget.profile.trailId,
                                time: _engine.time,
                                showBackdrop: false,
                                victoryPose: won,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                            decoration: BoxDecoration(
                              color: won ? ApexColors.skyBlue : ApexColors.coral,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: ApexColors.navy, width: 2.2),
                            ),
                            child: Text(
                              won ? '$countryName WON' : 'RANK #$rank',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Right column: stats + rewards + continent stage progress
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              _resultStat('TERRITORY', '${finalPct.toStringAsFixed(1)}%', ApexColors.navy),
                              const SizedBox(width: 8),
                              _resultStat('RIVALS KO', '$elims / $totalRivals', ApexColors.coralDeep),
                              const SizedBox(width: 8),
                              _resultStat('STAGE', '${res?.stageNumber ?? 1} / $totalStages', ApexColors.skyBlueDeep),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _rewardPill(Icons.monetization_on_rounded, ApexColors.goldDeep, '+$coins'),
                              const SizedBox(width: 10),
                              _rewardPill(Icons.star_rounded, ApexColors.gold, '+$xp XP'),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Continent Stage Progression Box
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: ApexColors.ivory,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: ApexColors.navy, width: 2),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '$contName PROGRESS  •  $conqueredInCont / $totalStages COUNTRIES',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: ApexColors.navy, letterSpacing: 0.4),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: List.generate(totalStages, (i) {
                                    final cleared = i < conqueredInCont;
                                    return Expanded(
                                      child: Container(
                                        height: 14,
                                        margin: const EdgeInsets.symmetric(horizontal: 2),
                                        decoration: BoxDecoration(
                                          color: cleared ? ApexColors.mint : ApexColors.creamDeep,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: ApexColors.navy, width: 1.8),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  contWon
                                      ? 'All countries conquered! Choose your next continent.'
                                      : (won && nextCountryName != null
                                          ? 'NEXT UNLOCKED: $nextCountryName'
                                          : 'Conquer $countryName to unlock the next country.'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    color: won ? ApexColors.mintDeep : ApexColors.navySoft,
                                  ),
                                ),
                                if (res != null && res.unlockedRewards.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    res.unlockedRewards.join(' • '),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: ApexColors.skyBlueDeep),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Bottom action buttons
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 190,
                    child: JuiceButton(
                      height: 52,
                      radius: 16,
                      color: ApexColors.skyBlue,
                      shadowColor: ApexColors.skyBlueDeep,
                      onTap: () {
                        _engine.returnToLobby();
                        setState(() {
                          _atlasInitialContinentId = contWon ? null : contId;
                          _showAtlas = true;
                        });
                      },
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.map_rounded, size: 20, color: Colors.white),
                          SizedBox(width: 8),
                          Text('WORLD MAP', style: TextStyle(fontSize: 16)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  SizedBox(
                    width: 210,
                    child: JuiceButton(
                      height: 52,
                      radius: 16,
                      color: ApexColors.mint,
                      shadowColor: ApexColors.mintDeep,
                      onTap: () {
                        if (contWon) {
                          _engine.returnToLobby();
                          setState(() {
                            _atlasInitialContinentId = null;
                            _showAtlas = true;
                          });
                        } else if (won && nextCountryId != null) {
                          _engine.startMatch(countryId: nextCountryId);
                        } else {
                          _engine.startMatch(countryId: res?.countryId);
                        }
                      },
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(primaryBtnLabel, style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultStat(String label, String val, Color color) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        color: ApexColors.ivory,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ApexColors.navy, width: 1.8),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: ApexColors.muted)),
          const SizedBox(height: 2),
          Text(val, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    ),
  );

  Widget _rewardPill(IconData icon, Color color, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF0C2),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: ApexColors.navy, width: 1.8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: ApexColors.navy)),
      ],
    ),
  );
}
