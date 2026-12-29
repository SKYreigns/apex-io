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
      title: 'APEX.IO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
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

  // Virtual thumb joystick state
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

    // Keyboard steering fallback for desktop/web testing
    if (_engine.phase == MatchPhase.playing && _joyOrigin == null) {
      double kx = 0, ky = 0;
      if (_pressed.contains(LogicalKeyboardKey.arrowUp) || _pressed.contains(LogicalKeyboardKey.keyW)) ky -= 1;
      if (_pressed.contains(LogicalKeyboardKey.arrowDown) || _pressed.contains(LogicalKeyboardKey.keyS)) ky += 1;
      if (_pressed.contains(LogicalKeyboardKey.arrowLeft) || _pressed.contains(LogicalKeyboardKey.keyA)) kx -= 1;
      if (_pressed.contains(LogicalKeyboardKey.arrowRight) || _pressed.contains(LogicalKeyboardKey.keyD)) kx += 1;
      if (kx != 0 || ky != 0) _engine.steerAngle = math.atan2(ky, kx);
      _engine.dashInput = _pressed.contains(LogicalKeyboardKey.space) || _pressed.contains(LogicalKeyboardKey.shiftLeft);
    }

    _engine.tick(dt);
    // Redraw canvas every frame smoothly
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

  void _handleKey(KeyEvent e) {
    if (e is KeyDownEvent) {
      _pressed.add(e.logicalKey);
      if (e.logicalKey == LogicalKeyboardKey.keyQ || e.logicalKey == LogicalKeyboardKey.digit1) _engine.triggerEmp();
      if (e.logicalKey == LogicalKeyboardKey.keyE || e.logicalKey == LogicalKeyboardKey.digit2) _engine.triggerShield();
      if (e.logicalKey == LogicalKeyboardKey.keyR || e.logicalKey == LogicalKeyboardKey.digit3) _engine.triggerRecall();
      if (e.logicalKey == LogicalKeyboardKey.keyP || e.logicalKey == LogicalKeyboardKey.escape) {
        if (_showArmory || _showAtlas) {
          setState(() {
            _showArmory = false;
            _showAtlas = false;
          });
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
            // Fullscreen Live Illustrated World Atlas Game Canvas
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

            // Lobby Screen
            if (_engine.phase == MatchPhase.lobby && !_showArmory && !_showAtlas)
              LobbyOverlay(
                profile: widget.profile,
                engine: _engine,
                onPlay: _engine.startMatch,
                onOpenArmory: () => setState(() => _showArmory = true),
                onOpenAtlas: () => setState(() => _showAtlas = true),
              ),

            // Active Gameplay HUD
            if (_engine.phase == MatchPhase.playing)
              HudOverlay(engine: _engine, joyOrigin: _joyOrigin, joyKnob: _joyKnob),

            // Pause Modal
            if (_engine.phase == MatchPhase.paused) _buildPauseModal(),

            // Game Over / Victory Modal
            if (_engine.phase == MatchPhase.gameOver && !_showArmory) _buildGameOverModal(),

            // Armory & Skins Modal
            if (_showArmory)
              ArmorySheet(
                profile: widget.profile,
                engine: _engine,
                onClose: () => setState(() => _showArmory = false),
              ),

            // World Conquest Atlas & Quests Modal
            if (_showAtlas)
              WorldAtlasSheet(
                profile: widget.profile,
                engine: _engine,
                onClose: () => setState(() => _showAtlas = false),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPauseModal() {
    return Material(
      color: const Color(0x880B1A30),
      child: Center(
        child: Container(
          width: 300,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white, width: 3.5),
            boxShadow: const [BoxShadow(color: Color(0x450F172A), blurRadius: 28, offset: Offset(0, 12))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('PAUSED', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: JuiceButton(
                  color: const Color(0xFF10B981),
                  shadowColor: const Color(0xFF047857),
                  onTap: _engine.togglePause,
                  child: const Text('RESUME ▶'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: JuiceButton(
                  color: const Color(0xFF2563EB),
                  shadowColor: const Color(0xFF1D4ED8),
                  onTap: _engine.startMatch,
                  child: const Text('RESTART'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: JuiceButton(
                  color: const Color(0xFF64748B),
                  shadowColor: const Color(0xFF334155),
                  onTap: _engine.returnToLobby,
                  child: const Text('LOBBY'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGameOverModal() {
    final won = _engine.runWon;
    return Material(
      color: const Color(0x880B1A30),
      child: Center(
        child: Container(
          width: 390,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white, width: 3.5),
            boxShadow: const [BoxShadow(color: Color(0x450F172A), blurRadius: 28, offset: Offset(0, 12))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: won ? const Color(0xFFFACC15) : widget.profile.color.fill,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(
                  won ? '🏆 VICTORY!' : 'RANK #${_engine.getPlayerRank()}',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: won ? const Color(0xFF451A03) : Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                won ? 'World Conquered!' : 'Eliminated!',
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
              ),
              Text(_engine.runReason, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B), fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              Row(
                children: [
                  _resultStat('PEAK AREA', '${_engine.runPeakPct.toStringAsFixed(1)}%', const Color(0xFF2563EB)),
                  const SizedBox(width: 8),
                  _resultStat('KILLS', '${_engine.runKills}', const Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  _resultStat('COINS', '+${_engine.runCoins}', const Color(0xFFD97706)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: JuiceButton(
                      color: const Color(0xFF10B981),
                      shadowColor: const Color(0xFF047857),
                      onTap: _engine.startMatch,
                      child: const Text('PLAY AGAIN ▶', style: TextStyle(fontSize: 15)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  JuiceButton(
                    color: const Color(0xFF8B5CF6),
                    shadowColor: const Color(0xFF6D28D9),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    onTap: () => setState(() => _showArmory = true),
                    child: const Text('🎨', style: TextStyle(fontSize: 18)),
                  ),
                  const SizedBox(width: 8),
                  JuiceButton(
                    color: const Color(0xFF64748B),
                    shadowColor: const Color(0xFF334155),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    onTap: _engine.returnToLobby,
                    child: const Text('🏠', style: TextStyle(fontSize: 18)),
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
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Color(0xFF64748B))),
          const SizedBox(height: 2),
          Text(val, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    ),
  );
}
