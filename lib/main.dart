import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'data/catalog.dart';
import 'data/world_database.dart';
import 'engine/game_engine.dart';
import 'render/game_painter.dart';
import 'ui/armory_sheet.dart';
import 'ui/hud_overlay.dart';
import 'ui/lobby_screen.dart';
import 'ui/missions_sheet.dart';
import 'ui/mode_select_sheet.dart';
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
  final db = await WorldDatabase.loadFromAssets();
  profile.attachWorldDatabase(db);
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
  bool _showModes = false;
  bool _showMissions = false;
  bool _showRanks = false;
  bool _showSettings = false;
  String? _atlasInitialCountryId;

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

  bool get _anyModalOpen => _showArmory || _showAtlas || _showModes || _showMissions || _showRanks || _showSettings;

  void _closeAllModals() {
    setState(() {
      _showArmory = false;
      _showAtlas = false;
      _showModes = false;
      _showMissions = false;
      _showRanks = false;
      _showSettings = false;
    });
  }

  void _handleKey(KeyEvent e) {
    if (e is KeyDownEvent) {
      _pressed.add(e.logicalKey);
      if (e.logicalKey == LogicalKeyboardKey.space ||
          e.logicalKey == LogicalKeyboardKey.shiftLeft ||
          e.logicalKey == LogicalKeyboardKey.shiftRight) {
        _engine.triggerBoost();
      } else if (e.logicalKey == LogicalKeyboardKey.keyP || e.logicalKey == LogicalKeyboardKey.escape) {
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
            // Fullscreen Live Real-World Country Arena Canvas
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
                onPlay: () => _engine.startMatch(),
                onOpenArmory: () => setState(() => _showArmory = true),
                onOpenAtlas: () => setState(() {
                  _atlasInitialCountryId = widget.profile.conquest?.selectedCountryId;
                  _showAtlas = true;
                }),
                onOpenModes: () => setState(() => _showModes = true),
                onOpenMissions: () => setState(() => _showMissions = true),
                onOpenRanks: () => setState(() => _showRanks = true),
                onOpenSettings: () => setState(() => _showSettings = true),
              ),

            // Minimal Gameplay HUD
            if (_engine.phase == MatchPhase.playing)
              HudOverlay(engine: _engine, joyOrigin: _joyOrigin, joyKnob: _joyKnob),

            // Pause Modal
            if (_engine.phase == MatchPhase.paused) _buildPauseModal(),

            // Persistent Match Results & Country Completion Recommendations
            if (_engine.phase == MatchPhase.gameOver && !_anyModalOpen) _buildGameOverModal(),

            // HEROES Character Collection
            if (_showArmory)
              ArmorySheet(
                profile: widget.profile,
                engine: _engine,
                onClose: () => setState(() => _showArmory = false),
              ),

            // Real-World Zoomable Global Conquest Map (197 countries + Antarctica)
            if (_showAtlas)
              WorldAtlasSheet(
                profile: widget.profile,
                engine: _engine,
                initialCountryId: _atlasInitialCountryId,
                onClose: () => setState(() => _showAtlas = false),
                onPlayCountry: (countryId) {
                  setState(() => _showAtlas = false);
                  _engine.startMatch(countryId: countryId);
                },
              ),

            // Game Mode Selection
            if (_showModes)
              ModeSelectSheet(
                engine: _engine,
                onClose: () => setState(() => _showModes = false),
                onPlayMode: (mode) {
                  setState(() => _showModes = false);
                  _engine.startMatch(mode: mode);
                },
              ),

            // Missions Screen
            if (_showMissions)
              MissionsSheet(
                profile: widget.profile,
                onClose: () => setState(() => _showMissions = false),
                onGoPlay: () {
                  setState(() => _showMissions = false);
                  _engine.startMatch();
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

  /// Persistent Results & Country Completion screen with adjacent-country recommendations.
  Widget _buildGameOverModal() {
    final out = _engine.lastCommitOutcome;
    final wonCountry = out?.countryNewlyConquered ?? false;
    final totalPct = out?.totalPermanentPct ?? _engine.runPeakPct;
    final prevPct = out?.prevCountryPct ?? 0.0;
    final newPct = out?.newCapturePct ?? 0.0;
    final repeatPct = out?.repeatCapturePct ?? 0.0;
    final coinsEarned = out?.totalCoinsAwarded ?? _engine.runCoins;
    final repeatCoins = out?.repeatCaptureCoins ?? 0;
    final xpEarned = out?.totalXpAwarded ?? _engine.runXp;
    final recs = out?.nextRecommendations ?? const [];
    final countryName = out?.countryName ?? _engine.activeCountryName;
    final contName = out?.continentName ?? _engine.activeContinentName;

    final bannerLabel = wonCountry
        ? '$countryName 100%!'
        : (_engine.runWon ? 'VICTORY!' : 'PROGRESS SAVED');

    return Material(
      color: const Color(0x991F2436),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 7),
                decoration: BoxDecoration(
                  color: wonCountry || _engine.runWon ? ApexColors.gold : ApexColors.skyBlue,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: ApexColors.navy, width: 3.0),
                  boxShadow: const [BoxShadow(color: ApexColors.navy, offset: Offset(0, 4), blurRadius: 0)],
                ),
                child: OutlinedTitle(
                  bannerLabel.toUpperCase(),
                  fontSize: 22,
                  fillColor: Colors.white,
                  strokeWidth: 4.5,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: 640,
                padding: const EdgeInsets.all(16),
                decoration: apexCardDecoration(color: ApexColors.cream, radius: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Left column: podium + country name
                    SizedBox(
                      width: 158,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 136,
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: PodiumPreviewPainter(
                                color: widget.profile.color,
                                skinId: widget.profile.skinId,
                                patternId: widget.profile.patternId,
                                trailId: widget.profile.trailId,
                                time: _engine.time,
                                showBackdrop: false,
                                victoryPose: wonCountry || _engine.runWon,
                              ),
                            ),
                          ),
                          Text(
                            '$countryName ($contName)',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    // Right column: exact new vs repeat capture breakdown + next recommendations
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              _resultStat('PERMANENT', '${totalPct.toStringAsFixed(1)}%', ApexColors.skyBlueDeep),
                              const SizedBox(width: 5),
                              _resultStat('NEW AREA', '+${newPct.toStringAsFixed(1)}%', ApexColors.mintDeep),
                              const SizedBox(width: 5),
                              _resultStat('REPEAT', '${repeatPct.toStringAsFixed(1)}%', ApexColors.goldDeep),
                              const SizedBox(width: 5),
                              _resultStat('RANK', '#${_engine.getPlayerRank()}', ApexColors.navy),
                              const SizedBox(width: 5),
                              _resultStat('KO', '${_engine.runKills}', ApexColors.coralDeep),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Persistent bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              height: 15,
                              decoration: BoxDecoration(
                                color: ApexColors.creamDeep,
                                border: Border.all(color: ApexColors.navy, width: 1.8),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  if (prevPct > 0.2)
                                    Expanded(flex: prevPct.round().clamp(1, 100), child: Container(color: ApexColors.skyBlue)),
                                  if (newPct > 0.2)
                                    Expanded(flex: newPct.round().clamp(1, 100), child: Container(color: ApexColors.mint)),
                                  if ((100 - totalPct) > 0.2)
                                    Expanded(flex: (100 - totalPct).round().clamp(1, 100), child: const SizedBox.shrink()),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 5,
                            alignment: WrapAlignment.center,
                            children: [
                              _rewardPill(Icons.monetization_on_rounded, ApexColors.goldDeep, '+$coinsEarned Coins'),
                              if (repeatCoins > 0)
                                _rewardPill(Icons.repeat_rounded, ApexColors.skyBlueDeep, '$repeatCoins Repeat'),
                              if (xpEarned > 0)
                                _rewardPill(Icons.star_rounded, ApexColors.gold, '+$xpEarned XP'),
                            ],
                          ),
                          if (out != null && out.unlockedRewardLabels.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              out.unlockedRewardLabels.join(' • '),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: ApexColors.skyBlueDeep),
                            ),
                          ],
                          // Adjacent country recommendations on completion!
                          if (wonCountry && recs.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            const Text(
                              'CHOOSE NEXT ADJACENT COUNTRY:',
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: ApexColors.muted),
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: recs.map((r) {
                                return JuiceButton(
                                  height: 36,
                                  radius: 11,
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  color: ApexColors.skyBlue,
                                  shadowColor: ApexColors.skyBlueDeep,
                                  onTap: () => _engine.startMatch(countryId: r.id),
                                  child: Text(
                                    '${r.flagEmoji} ${r.name}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 195,
                    child: JuiceButton(
                      height: 48,
                      radius: 15,
                      color: ApexColors.skyBlue,
                      shadowColor: ApexColors.skyBlueDeep,
                      onTap: () {
                        _engine.returnToLobby();
                        setState(() {
                          _atlasInitialCountryId = _engine.activeCountryId;
                          _showAtlas = true;
                        });
                      },
                      child: Text(wonCountry ? 'CONTINUE EXPLORING' : 'WORLD MAP', style: const TextStyle(fontSize: 13.5)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 185,
                    child: JuiceButton(
                      height: 48,
                      radius: 15,
                      color: ApexColors.mint,
                      shadowColor: ApexColors.mintDeep,
                      onTap: () => _engine.startMatch(countryId: _engine.activeCountryId),
                      child: Text(totalPct >= 99.5 ? 'REPLAY COUNTRY' : 'CONTINUE COUNTRY', style: const TextStyle(fontSize: 13.5)),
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
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: ApexColors.ivory,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ApexColors.navy, width: 1.8),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: ApexColors.muted)),
          const SizedBox(height: 1),
          Text(val, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    ),
  );

  Widget _rewardPill(IconData icon, Color color, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF0C2),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: ApexColors.navy, width: 1.6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 15),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: ApexColors.navy)),
      ],
    ),
  );
}
