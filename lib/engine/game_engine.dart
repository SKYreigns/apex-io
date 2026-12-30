import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../data/catalog.dart';
import '../data/conquest_manager.dart';
import '../data/ownership_mask.dart';
import '../data/world_database.dart';
import '../data/world_map.dart';
import 'smooth_contour.dart';

enum MatchPhase { lobby, playing, paused, gameOver }

class PowerUpItem {
  final String kind;
  final Color color;
  final String icon;
  final Offset pos;
  final double bobPhase;
  PowerUpItem(this.kind, this.color, this.icon, this.pos, this.bobPhase);
}

class BeaconItem {
  final Offset pos;
  final double pulse;
  BeaconItem(this.pos, this.pulse);
}

class Particle {
  Offset pos;
  Offset vel;
  double radius;
  double life;
  final double maxLife;
  final Color color;
  Particle(this.pos, this.vel, this.radius, this.life, this.color) : maxLife = life;
}

class Shockwave {
  final Offset pos;
  double radius;
  final double maxRadius;
  final Color color;
  double alpha;
  Shockwave(this.pos, this.maxRadius, this.color) : radius = 12, alpha = 0.92;
}

class FloatingPopup {
  Offset pos;
  final String text;
  final Color color;
  final double scale;
  double life;
  final double maxLife;
  FloatingPopup(this.pos, this.text, this.color, {this.scale = 1.0}) : life = 1.15, maxLife = 1.15;
}

class Afterimage {
  final Offset pos;
  final double angle;
  final Color color;
  double life;
  final double maxLife;
  Afterimage(this.pos, this.angle, this.color) : life = 0.22, maxLife = 0.22;
}

class FeedEntry {
  final String text;
  final Color color;
  double life;
  FeedEntry(this.text, this.color) : life = 4.5;
}

/// Distinct, interruptible boost animation phases following anticipation ->
/// forward burst -> recovery principles.
enum BoostPhase { ready, anticipation, burst, recovery }

/// Authoritative liquid-paint capture wave animation bound strictly to the
/// actually awarded newly-captured territory geometry (`deltaPath`).
class CapturePaintAnimation {
  final int entityId;
  final Offset origin;
  final double maxRadius;
  final Path deltaPath;
  final Rect deltaBounds;
  final Color fillColor;
  final Color lightColor;
  final Color deepColor;
  final Color rimColor;
  final double duration;
  final bool isPlayer;
  double elapsed = 0.0;

  CapturePaintAnimation({
    required this.entityId,
    required this.origin,
    required this.maxRadius,
    required this.deltaPath,
    required this.deltaBounds,
    required this.fillColor,
    required this.lightColor,
    required this.deepColor,
    required this.rimColor,
    this.duration = 0.48,
    required this.isPlayer,
  });

  double get progress => (elapsed / duration).clamp(0.0, 1.0);
  bool get isDone => elapsed >= duration;
}

class EmpireEntity {
  final int id;
  final bool isPlayer;
  String name;
  int colorIdx;
  String skinId;
  String patternId;
  String trailId;

  bool alive = true;
  // Outer-boundary gliding state (never applies to captured territory borders)
  bool onBoundaryGlide = false;
  double glideBlend = 0.0; // Smooth 0..1 acceleration/deceleration ramp
  double glideDirSign = 0.0; // Hysteresis-stabilized tangent traversal (-1/+1)
  int glideCurveIndex = -1; // Sticky island curve index for archipelagos
  Offset glideNormal = Offset.zero;
  Offset glideTangent = Offset.zero;
  double currentSpeedMul = 1.0;

  // Natural locomotion & velocity-synced animation state
  Offset pos;
  double angle;
  double baseSpeed;
  double currentSpeed = 0; // Smoothed forward speed (px/s)
  double turnLean = 0; // Lateral lean during turning (-1..1)
  double runPhase = 0; // Stride phase driven strictly by velocity
  final List<Offset> trail = [];

  // Boost state machine (anticipation -> burst -> recovery)
  double energy = 100;
  BoostPhase boostPhase = BoostPhase.ready;
  double boostTimer = 0;
  double boostCooldown = 0;
  double boostScaleX = 1.0; // Stretch along heading
  double boostScaleY = 1.0; // Squash perpendicular to heading
  double boostIntensity = 0.0; // 0..1 for motion streak/speed lines
  bool dashing = false;

  bool recalling = false;
  Offset? recallTarget;
  double recallTimer = 0;

  double cdEmp = 0;
  double cdShield = 0;
  double cdRecall = 0;

  int kills = 0;
  int combo = 1;
  double comboTimer = 0;
  double turboTimer = 0;
  double shieldTimer = 0;
  double freezeTimer = 0;
  double outsideTime = 0;
  double respawnTimer = 0;
  double squash = 0;
  double blinkTimer = 2.0 + math.Random().nextDouble() * 3.0;
  bool blinking = false;

  Path smoothPath = Path();
  Rect smoothBounds = Rect.zero;
  bool pathDirty = true;

  final String personality;
  String aiState = 'roam';
  double aiTimer = 0.8;
  double aiLoopDir = 1.0;
  double aiTargetAngle = 0;
  double aiCurvePhase = 0;

  EmpireEntity({
    required this.id,
    required this.isPlayer,
    required this.name,
    required this.colorIdx,
    required this.skinId,
    required this.patternId,
    required this.trailId,
    required this.pos,
    required this.angle,
    required this.baseSpeed,
    required this.personality,
  }) : currentSpeed = baseSpeed * 0.85;

  EmpireColor get color => kEmpireColors[colorIdx % kEmpireColors.length];
  bool get isBoosting => boostPhase == BoostPhase.anticipation || boostPhase == BoostPhase.burst;
  bool get canBoost => energy >= GameEngine.boostEnergyCost && boostCooldown <= 0 && boostPhase == BoostPhase.ready;
}

class GameEngine extends ChangeNotifier {
  static const int cols = 108;
  static const int rows = 72;
  static const double cellSize = 20.0;
  static const double worldW = cols * cellSize; // 2160
  static const double worldH = rows * cellSize; // 1440
  static const Size worldSize = Size(worldW, worldH);
  static const int totalCells = cols * rows;
  static const bool phase1ClassicOnly = true;

  /// Paper.io 2-style outer-boundary glide bonus (within 1.15x - 1.20x spec).
  static const double boundaryGlideSpeedMul = 1.18;
  static const double boundaryClearance = 13.0;
  static const double boundaryGlideBand = 40.0;

  /// Independent collision vs. visual radii (visual prominence without unfair hits!)
  static const double playerRenderRadius = 25.0;
  static const double botRenderRadius = 20.5;
  static const double collisionRadius = 11.5;
  static const double trailCutRadius = 15.0;

  /// Boost tuning parameters (anticipation -> burst -> recovery)
  static const double boostEnergyCost = 34.0;
  static const double boostEnergyRegen = 15.5;
  static const double boostAnticipationDur = 0.08;
  static const double boostBurstDur = 0.50;
  static const double boostRecoveryDur = 0.18;
  static const double boostCooldownDur = 0.30;
  static const double boostBurstSpeedMul = 1.56;

  /// Bounded VFX & rebuild budgets (60 FPS mobile safety even with 40 bots)
  static const int maxParticles = 140;
  static const int maxAfterimages = 48;
  static const int maxShockwaves = 12;
  static const int maxCaptureAnims = 8;
  static const int maxDirtyPathsPerFrame = 6;

  static const _botNames = [
    'Vex', 'Nova', 'Mira', 'Atlas', 'Sora', 'Zed', 'Kairo', 'Luma',
    'Riven', 'Kira', 'Nyx', 'Orin', 'Tala', 'Milo', 'Zara', 'Jett',
    'Ares', 'Lyra', 'Kade', 'Vega', 'Dax', 'Sol', 'Ember', 'Aria',
    'Reko', 'Finn', 'Iris', 'Onyx', 'Cora', 'Bram', 'Koa', 'Suri',
    'Bex', 'Theo', 'Cleo', 'Axi', 'Toby', 'Zuri', 'Mori', 'Hana',
  ];
  static const _botSkins = [
    'wolf', 'panda', 'tiger', 'knight', 'dragon', 'raccoon',
    'rabbit', 'penguin', 'sword', 'shield', 'rocket', 'wizard',
  ];
  static const _personalities = ['expander', 'hunter', 'opportunist', 'defender'];

  final PlayerProfile profile;
  final math.Random _rng = math.Random();

  // Authoritative grids
  final Uint8List grid = Uint8List(totalCells);
  final Uint8List playableMask = Uint8List(totalCells);
  final Uint8List permanentMaskGrid = Uint8List(totalCells);
  final Uint8List capturedThisMatchGrid = Uint8List(totalCells);
  final Uint8List _deltaMask = Uint8List(totalCells);
  int playableCells = totalCells;
  final Int32List _compId = Int32List(totalCells);
  final Int32List _stack = Int32List(totalCells);
  final Int32List cellCounts = Int32List(64);

  /// Cached smooth outer-boundary splines shared 1:1 with GamePainter.
  List<SmoothClosedCurve> activeArenaCurves = const [];
  Path permanentSmoothPath = Path();

  final List<EmpireEntity> entities = [];
  final List<PowerUpItem> powerUps = [];
  final List<BeaconItem> beacons = [];
  final List<Particle> particles = [];
  final List<Shockwave> shockwaves = [];
  final List<FloatingPopup> popups = [];
  final List<Afterimage> afterimages = [];
  final List<FeedEntry> feed = [];
  final List<CapturePaintAnimation> captureAnims = [];

  EmpireEntity? player;
  MatchPhase phase = MatchPhase.lobby;
  GameModeId activeMode = GameModeId.conquest;
  MatchCommitOutcome? lastCommitOutcome;
  String? currentMatchTxId;
  String activeCountryId = 'usa';
  String activeCountryName = 'United States';
  String activeCountryIso2 = 'US';
  String activeContinentId = 'north_america';
  String activeContinentName = 'North America';
  int activeBotCount = 12;
  double activeBotSpeedMul = 1.0;

  Offset camPos = const Offset(worldW / 2, worldH / 2);
  Offset _camLookAhead = Offset.zero;
  double camZoom = 0.78;
  double shake = 0;
  double time = 0;
  double modeTimeLeft = 180;
  double dangerLevel = 0;

  String? bannerText;
  Color bannerColor = const Color(0xFF2E9BFF);
  double bannerTimer = 0;

  int runKills = 0;
  int runCoins = 0;
  int runXp = 0;
  double runPeakPct = 0;
  bool runWon = false;
  String runReason = '';

  double? steerAngle;
  bool dashInput = false;

  int _nextId = 1;
  int _tickCount = 0;
  double _uiEmitTimer = 0;

  GameEngine(this.profile) {
    _syncActiveCountryMeta(profile.activeCountryId ?? 'usa');
    setupMatch(demo: true);
  }

  GameModeDef get activeModeDef =>
      kGameModes.firstWhere((m) => m.id == activeMode, orElse: () => kGameModes.first);
  CountryRecord? get activeCountryRecord => profile.worldDb?.countryById(activeCountryId);
  int get currentRivalCount => activeBotCount;
  int get aliveRivalsCount => entities.where((e) => !e.isPlayer && e.alive).length;

  void setGameMode(GameModeId mode) {
    activeMode = mode;
    notifyListeners();
  }

  void _syncActiveCountryMeta(String countryId) {
    final rec = profile.worldDb?.countryById(countryId);
    final modeBonus = activeModeDef.botSpeedBonus;
    if (rec != null) {
      activeCountryId = rec.id;
      activeCountryName = rec.name;
      activeCountryIso2 = rec.iso2;
      activeContinentId = rec.continentId;
      activeContinentName = profile.worldDb?.continentById(rec.continentId)?.name ?? rec.continentId;
      activeBotCount = rec.scaledBotCount;
      activeBotSpeedMul = rec.botSpeedMul * modeBonus;
      profile.activeCountryId = rec.id;
      profile.activeContinentId = rec.continentId;
      profile.conquest?.selectedCountryId = rec.id;
      profile.conquest?.selectedContinentId = rec.continentId;
    } else {
      activeCountryId = countryId;
      activeCountryName = countryId.toUpperCase();
      activeCountryIso2 = 'US';
      activeContinentId = 'north_america';
      activeContinentName = 'North America';
      activeBotCount = 6; // Small fallback arena (5-8 bots)
      activeBotSpeedMul = 0.96 * modeBonus;
    }
  }

  void _hapticLight() {
    if (phase == MatchPhase.playing) HapticFeedback.lightImpact();
  }

  void _hapticMedium() {
    if (phase == MatchPhase.playing) HapticFeedback.mediumImpact();
  }

  void _hapticHeavy() {
    if (phase == MatchPhase.playing) HapticFeedback.heavyImpact();
  }

  void syncPlayerCosmetics() {
    if (player != null) {
      player!.name = profile.name;
      player!.colorIdx = profile.colorIdx;
      player!.skinId = profile.skinId;
      player!.patternId = profile.patternId;
      player!.trailId = profile.trailId;
      player!.pathDirty = true;
    }
    notifyListeners();
  }

  void startMatch({String? countryId, GameModeId? mode}) {
    if (mode != null) activeMode = mode;
    if (countryId != null) {
      _syncActiveCountryMeta(countryId);
      profile.save();
    } else if (profile.worldDb != null && profile.conquest != null) {
      _syncActiveCountryMeta(profile.conquest!.selectedCountryId);
    } else {
      _syncActiveCountryMeta(activeCountryId);
    }
    lastCommitOutcome = null;
    currentMatchTxId = profile.conquest?.createMatchTxId(activeCountryId) ?? 'tx_${DateTime.now().microsecondsSinceEpoch}';
    setupMatch(demo: false);
    phase = MatchPhase.playing;
    player?.shieldTimer = 1.8;
    _showBanner('$activeCountryName — ${activeModeDef.title}!', profile.color.fill);
    _hapticMedium();
    notifyListeners();
  }

  /// Triggers a distinct anticipation -> burst -> recovery boost lunge for the player.
  void triggerBoost() {
    final p = player;
    if (p == null || !p.alive || phase != MatchPhase.playing) return;
    if (!p.canBoost) return;
    p.energy = (p.energy - boostEnergyCost).clamp(0.0, 100.0);
    p.boostPhase = BoostPhase.anticipation;
    p.boostTimer = boostAnticipationDur;
    p.boostCooldown = boostCooldownDur;
    p.dashing = true;
    _hapticLight();
    notifyListeners();
  }

  void togglePause() {
    if (phase == MatchPhase.playing) {
      phase = MatchPhase.paused;
      notifyListeners();
    } else if (phase == MatchPhase.paused) {
      phase = MatchPhase.playing;
      notifyListeners();
    }
  }

  void returnToLobby() {
    phase = MatchPhase.lobby;
    setupMatch(demo: true);
    notifyListeners();
  }

  void setupMatch({required bool demo}) {
    grid.fillRange(0, totalCells, 0);
    permanentMaskGrid.fillRange(0, totalCells, 0);
    capturedThisMatchGrid.fillRange(0, totalCells, 0);
    cellCounts.fillRange(0, 64, 0);
    entities.clear();
    powerUps.clear();
    beacons.clear();
    particles.clear();
    shockwaves.clear();
    popups.clear();
    afterimages.clear();
    feed.clear();
    captureAnims.clear();
    _nextId = 1;
    _tickCount = 0;

    runKills = 0;
    runCoins = 0;
    runXp = 0;
    runPeakPct = 0;
    runWon = false;
    runReason = '';
    modeTimeLeft = activeModeDef.timeLimitSeconds.toDouble();
    dangerLevel = 0;
    shake = 0;
    steerAngle = null;
    dashInput = false;
    _camLookAhead = Offset.zero;

    _buildCountryMask(activeCountryId);
    _loadPersistentOwnershipOverlay(activeCountryId);

    final playerSpawn = _findCountrySpawn(minDist: 0, preferCenter: true);
    player = _spawnEntity(
      isPlayer: true,
      name: demo ? 'KAI' : profile.name,
      colorIdx: profile.colorIdx,
      skinId: profile.skinId,
      patternId: profile.patternId,
      trailId: profile.trailId,
      forcedPos: playerSpawn,
    );

    final usedNames = {player!.name};
    final rivalTarget = demo ? math.min(currentRivalCount, 10) : currentRivalCount;
    for (var i = 0; i < rivalTarget; i++) {
      var bn = _botNames[i % _botNames.length];
      if (usedNames.contains(bn)) bn = '${_botNames[(i + 5) % _botNames.length]}${i + 1}';
      usedNames.add(bn);
      final minSpawnGap = rivalTarget >= 25 ? 105.0 : (rivalTarget >= 12 ? 150.0 : 195.0);
      final sp = _findCountrySpawn(minDist: minSpawnGap);
      _spawnEntity(
        isPlayer: false,
        name: bn,
        colorIdx: _pickFreeColor(),
        skinId: _botSkins[i % _botSkins.length],
        patternId: 'gloss',
        trailId: 'ribbon',
        forcedPos: sp,
      );
    }

    camPos = player!.pos;
    camZoom = demo ? 0.56 : 0.90;
    runPeakPct = _pctOf(player!);
    _rebuildDirtyPaths(forceAll: true);
  }

  /// Rasterizes the active country's unified smooth spline geometry into
  /// `playableMask` AND caches `activeArenaCurves` so rendering & collision align 1:1.
  void _buildCountryMask(String countryId) {
    final db = profile.worldDb;
    final localGeom = db?.getLocalGeometry(countryId);
    if (localGeom != null) {
      activeArenaCurves = localGeom.arenaCurves(worldSize);
    } else {
      final fallback = [
        const Offset(worldW * 0.14, worldH * 0.14),
        const Offset(worldW * 0.86, worldH * 0.14),
        const Offset(worldW * 0.86, worldH * 0.86),
        const Offset(worldW * 0.14, worldH * 0.86),
      ];
      activeArenaCurves = [
        SmoothClosedCurve.fromPolygon(
          fallback,
          taubinIterations: 2,
          targetKnots: 48,
          bezierSubdivisions: 4,
        ),
      ];
    }
    var count = 0;
    for (var y = 0; y < rows; y++) {
      final ny = (y + 0.5) / rows;
      for (var x = 0; x < cols; x++) {
        final nx = (x + 0.5) / cols;
        final inside = localGeom != null
            ? localGeom.containsNormalized(nx, ny)
            : pointInCountry(countryId, nx, ny);
        playableMask[y * cols + x] = inside ? 1 : 0;
        if (inside) count++;
      }
    }
    playableCells = math.max(1, count);
  }

  /// Loads previously permanently conquered cells from the saved bitset so
  /// the player immediately sees their exact prior territory in the arena!
  void _loadPersistentOwnershipOverlay(String countryId) {
    final cm = profile.conquest;
    if (cm == null) {
      permanentSmoothPath = Path();
      return;
    }
    final mask = cm.getOrCreateMask(countryId);
    if (mask.ownedCount == 0 && !cm.conqueredCountries.contains(countryId)) {
      permanentSmoothPath = Path();
      return;
    }
    final tempGrid = Uint8List(totalCells);
    for (var y = 0; y < rows; y++) {
      final my = ((y + 0.5) / rows * CountryOwnershipMask.maskH).floor().clamp(0, CountryOwnershipMask.maskH - 1);
      for (var x = 0; x < cols; x++) {
        final idx = y * cols + x;
        if (playableMask[idx] == 0) continue;
        final mx = ((x + 0.5) / cols * CountryOwnershipMask.maskW).floor().clamp(0, CountryOwnershipMask.maskW - 1);
        final owned = cm.conqueredCountries.contains(countryId) || mask.getBit(mx, my);
        if (owned) {
          permanentMaskGrid[idx] = 1;
          tempGrid[idx] = 1;
        }
      }
    }
    permanentSmoothPath = buildSmoothTerritoryPath(
      grid: tempGrid,
      cols: cols,
      rows: rows,
      entityId: 1,
      cellSize: cellSize,
    );
  }

  Offset _findCountrySpawn({double minDist = 200, bool preferCenter = false}) {
    final valid = <Offset>[];
    for (var y = 1; y < rows - 1; y++) {
      for (var x = 1; x < cols - 1; x++) {
        final idx = y * cols + x;
        if (playableMask[idx] == 1 &&
            playableMask[(y - 1) * cols + x] == 1 &&
            playableMask[(y + 1) * cols + x] == 1 &&
            playableMask[y * cols + (x - 1)] == 1 &&
            playableMask[y * cols + (x + 1)] == 1) {
          valid.add(Offset((x + 0.5) * cellSize, (y + 0.5) * cellSize));
        }
      }
    }
    if (valid.isEmpty) {
      // Fallback: pick any single playable cell (supports ultra-narrow island shapes)
      for (var y = 0; y < rows; y++) {
        for (var x = 0; x < cols; x++) {
          if (playableMask[y * cols + x] == 1) {
            valid.add(Offset((x + 0.5) * cellSize, (y + 0.5) * cellSize));
          }
        }
      }
    }
    if (valid.isEmpty) return const Offset(worldW * 0.5, worldH * 0.5);
    if (preferCenter) {
      const center = Offset(worldW * 0.5, worldH * 0.5);
      valid.sort((a, b) => (a - center).distanceSquared.compareTo((b - center).distanceSquared));
      return valid.first;
    }
    for (var tries = 0; tries < 40; tries++) {
      final cand = valid[_rng.nextInt(valid.length)];
      var ok = true;
      for (final e in entities) {
        if (e.alive && (e.pos - cand).distance < minDist) {
          ok = false;
          break;
        }
      }
      if (ok) return cand;
    }
    return valid[_rng.nextInt(valid.length)];
  }

  int _pickFreeColor() {
    final used = entities.where((e) => e.alive).map((e) => e.colorIdx).toSet();
    const order = [1, 2, 4, 3, 5, 6, 7, 0];
    for (final c in order) {
      if (!used.contains(c)) return c;
    }
    return _rng.nextInt(kEmpireColors.length);
  }

  EmpireEntity _spawnEntity({
    required bool isPlayer,
    required String name,
    required int colorIdx,
    String? skinId,
    String? patternId,
    String? trailId,
    Offset? forcedPos,
  }) {
    var id = _nextId;
    var guard = 0;
    while (entities.any((e) => e.alive && e.id == id) && guard < 60) {
      id = id >= 55 ? 1 : id + 1;
      guard++;
    }
    _nextId = id >= 55 ? 1 : id + 1;
    final pos = forcedPos ?? _findCountrySpawn();
    final ent = EmpireEntity(
      id: id,
      isPlayer: isPlayer,
      name: name,
      colorIdx: colorIdx,
      skinId: skinId ?? kSkins[_rng.nextInt(kSkins.length)].id,
      patternId: patternId ?? kPatterns[_rng.nextInt(kPatterns.length)].id,
      trailId: trailId ?? kTrails[_rng.nextInt(kTrails.length)].id,
      pos: pos,
      angle: _rng.nextDouble() * math.pi * 2,
      baseSpeed: isPlayer ? 208 : (168 + _rng.nextDouble() * 14) * activeBotSpeedMul,
      personality: _personalities[_rng.nextInt(_personalities.length)],
    )..shieldTimer = (isPlayer && !phase.name.contains('lobby')) ? 1.8 : 0.0;
    entities.add(ent);
    _claimCircle(ent, pos, 3.0);
    return ent;
  }

  int _cellX(double wx) => (wx / cellSize).floor().clamp(0, cols - 1);
  int _cellY(double wy) => (wy / cellSize).floor().clamp(0, rows - 1);

  ({CurveQuery query, int curveIndex})? _queryNearestArenaCurve(
    Offset pos, {
    int preferIndex = -1,
  }) {
    if (activeArenaCurves.isEmpty) return null;

    if (preferIndex >= 0 && preferIndex < activeArenaCurves.length) {
      final c = activeArenaCurves[preferIndex];
      if (c.contains(pos)) {
        return (query: c.query(pos, knownInside: true), curveIndex: preferIndex);
      }
      final q = c.query(pos, knownInside: false);
      if (q.distance <= boundaryGlideBand * 1.4) {
        return (query: q, curveIndex: preferIndex);
      }
    }

    for (var i = 0; i < activeArenaCurves.length; i++) {
      final c = activeArenaCurves[i];
      if (c.contains(pos)) {
        return (query: c.query(pos, knownInside: true), curveIndex: i);
      }
    }

    CurveQuery? bestQ;
    var bestIdx = 0;
    for (var i = 0; i < activeArenaCurves.length; i++) {
      final q = activeArenaCurves[i].query(pos, knownInside: false);
      if (bestQ == null || q.distance < bestQ.distance) {
        bestQ = q;
        bestIdx = i;
      }
    }
    return bestQ == null ? null : (query: bestQ, curveIndex: bestIdx);
  }

  /// Checks whether [pos] lies inside the authoritative smooth outer boundary.
  bool isInsideOuterBoundary(Offset pos) {
    for (final c in activeArenaCurves) {
      if (c.contains(pos)) return true;
    }
    return false;
  }

  void _claimCircle(EmpireEntity ent, Offset center, double rCells) {
    final cx = _cellX(center.dx);
    final cy = _cellY(center.dy);
    final r = rCells.ceil();
    final r2 = rCells * rCells;
    final touched = <int>{};
    for (var dy = -r; dy <= r; dy++) {
      final ny = cy + dy;
      if (ny < 0 || ny >= rows) continue;
      for (var dx = -r; dx <= r; dx++) {
        final nx = cx + dx;
        if (nx < 0 || nx >= cols || dx * dx + dy * dy > r2) continue;
        final idx = ny * cols + nx;
        if (playableMask[idx] == 0) continue;
        final prev = grid[idx];
        if (prev == ent.id) continue;
        if (prev > 0) {
          cellCounts[prev]--;
          touched.add(prev);
        }
        grid[idx] = ent.id;
        cellCounts[ent.id]++;
        if (ent.isPlayer && phase == MatchPhase.playing) {
          capturedThisMatchGrid[idx] = 1;
        }
      }
    }
    ent.pathDirty = true;
    for (final oid in touched) {
      final o = _byId(oid);
      if (o != null) o.pathDirty = true;
    }
  }

  EmpireEntity? _byId(int id) {
    for (final e in entities) {
      if (e.id == id) return e;
    }
    return null;
  }

  double _pctOf(EmpireEntity e) => (cellCounts[e.id] / math.max(1, playableCells)) * 100.0;

  int getPlayerRank() {
    if (player == null) return entities.length;
    final sorted = entities.where((e) => e.alive).toList()
      ..sort((a, b) => cellCounts[b.id].compareTo(cellCounts[a.id]));
    final idx = sorted.indexOf(player!);
    return idx >= 0 ? idx + 1 : sorted.length + 1;
  }

  List<EmpireEntity> getLeaderboard() {
    final list = entities.where((e) => e.alive).toList()
      ..sort((a, b) => cellCounts[b.id].compareTo(cellCounts[a.id]));
    return list;
  }

  void _rebuildDirtyPaths({bool forceAll = false}) {
    var rebuilt = 0;
    // Always rebuild the player's own contour first so feedback is zero-latency
    if (player != null && player!.alive && player!.pathDirty) {
      player!.pathDirty = false;
      player!.smoothPath = buildSmoothTerritoryPath(
        grid: grid,
        cols: cols,
        rows: rows,
        entityId: player!.id,
        cellSize: cellSize,
      );
      player!.smoothBounds = player!.smoothPath.getBounds();
      rebuilt++;
    }
    for (final e in entities) {
      if (!e.alive || !e.pathDirty) continue;
      if (!forceAll && rebuilt >= maxDirtyPathsPerFrame) break;
      e.pathDirty = false;
      e.smoothPath = buildSmoothTerritoryPath(
        grid: grid,
        cols: cols,
        rows: rows,
        entityId: e.id,
        cellSize: cellSize,
      );
      e.smoothBounds = e.smoothPath.getBounds();
      rebuilt++;
    }
  }

  void _stampTrailLine(EmpireEntity ent, Offset a, Offset b, Set<int> touched) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final steps = math.max(1, (math.max(dx.abs(), dy.abs()) / (cellSize * 0.45)).ceil());
    for (var s = 0; s <= steps; s++) {
      final t = s / steps;
      final cx = _cellX(a.dx + dx * t);
      final cy = _cellY(a.dy + dy * t);
      final idx = cy * cols + cx;
      if (playableMask[idx] == 0) continue;
      final prev = grid[idx];
      if (prev != ent.id) {
        if (prev > 0) {
          cellCounts[prev]--;
          touched.add(prev);
        }
        grid[idx] = ent.id;
        cellCounts[ent.id]++;
        _deltaMask[idx] = 1;
        if (ent.isPlayer && phase == MatchPhase.playing) {
          capturedThisMatchGrid[idx] = 1;
        }
      }
    }
  }

  void _completeLoopCapture(EmpireEntity ent) {
    if (ent.trail.length < 2) {
      ent.trail.clear();
      return;
    }
    final eid = ent.id;
    final before = cellCounts[eid];
    final touched = <int>{};
    final closureOrigin = ent.pos;
    _deltaMask.fillRange(0, totalCells, 0);

    for (var i = 0; i < ent.trail.length - 1; i++) {
      _stampTrailLine(ent, ent.trail[i], ent.trail[i + 1], touched);
    }
    _stampTrailLine(ent, ent.trail.last, ent.pos, touched);

    _compId.fillRange(0, totalCells, 0);
    var nextComp = 1;
    var largestComp = 0;
    var largestSize = 0;

    for (var i = 0; i < totalCells; i++) {
      if (_compId[i] != 0 || grid[i] == eid) continue;
      var sp = 0;
      var size = 0;
      _stack[sp++] = i;
      _compId[i] = nextComp;
      while (sp > 0) {
        final cur = _stack[--sp];
        size++;
        final cy = cur ~/ cols;
        final cx = cur - cy * cols;
        if (cx > 0 && _compId[cur - 1] == 0 && grid[cur - 1] != eid) {
          _compId[cur - 1] = nextComp;
          _stack[sp++] = cur - 1;
        }
        if (cx + 1 < cols && _compId[cur + 1] == 0 && grid[cur + 1] != eid) {
          _compId[cur + 1] = nextComp;
          _stack[sp++] = cur + 1;
        }
        if (cy > 0 && _compId[cur - cols] == 0 && grid[cur - cols] != eid) {
          _compId[cur - cols] = nextComp;
          _stack[sp++] = cur - cols;
        }
        if (cy + 1 < rows && _compId[cur + cols] == 0 && grid[cur + cols] != eid) {
          _compId[cur + cols] = nextComp;
          _stack[sp++] = cur + cols;
        }
      }
      if (size > largestSize) {
        largestSize = size;
        largestComp = nextComp;
      }
      nextComp++;
    }

    double sumX = 0;
    double sumY = 0;
    int fillCount = 0;
    if (nextComp > 2) {
      for (var i = 0; i < totalCells; i++) {
        final c = _compId[i];
        if (c != 0 && c != largestComp && playableMask[i] == 1) {
          final prev = grid[i];
          if (prev > 0 && prev != eid) {
            cellCounts[prev]--;
            touched.add(prev);
          }
          grid[i] = eid;
          cellCounts[eid]++;
          _deltaMask[i] = 1;
          if (ent.isPlayer && phase == MatchPhase.playing) {
            capturedThisMatchGrid[i] = 1;
          }
          sumX += (i % cols) + 0.5;
          sumY += (i ~/ cols) + 0.5;
          fillCount++;
        }
      }
    }

    ent.trail.clear();
    ent.recalling = false;
    ent.pathDirty = true;
    for (final oid in touched) {
      final o = _byId(oid);
      if (o != null) o.pathDirty = true;
    }

    final gained = cellCounts[eid] - before;
    if (gained > 2) {
      final capPos = fillCount > 0
          ? Offset(sumX / fillCount * cellSize, sumY / fillCount * cellSize)
          : ent.pos;
      ent.energy = math.min(100, ent.energy + math.min(58, gained * 0.85));
      ent.combo = (ent.comboTimer > 0 && gained >= 5) ? math.min(8, ent.combo + 1) : (gained >= 5 ? 1 : ent.combo);
      ent.comboTimer = 7.0;
      ent.squash = 1.0;

      // Authoritative liquid-paint spread bound strictly to the newly awarded delta cells!
      final shouldAnimate = ent.isPlayer || gained >= 10;
      if (shouldAnimate) {
        final deltaPath = buildSmoothMaskPath(
          mask: _deltaMask,
          cols: cols,
          rows: rows,
          cellSize: cellSize,
          smoothIterations: 4,
        );
        final deltaBounds = deltaPath.getBounds();
        if (!deltaBounds.isEmpty) {
          var maxR = 48.0;
          for (final pt in [deltaBounds.topLeft, deltaBounds.topRight, deltaBounds.bottomLeft, deltaBounds.bottomRight]) {
            maxR = math.max(maxR, (pt - closureOrigin).distance + 26.0);
          }
          final col = ent.color;
          captureAnims.add(CapturePaintAnimation(
            entityId: eid,
            origin: closureOrigin,
            maxRadius: maxR,
            deltaPath: deltaPath,
            deltaBounds: deltaBounds,
            fillColor: col.fill,
            lightColor: col.light,
            deepColor: col.deep,
            rimColor: col.rim,
            duration: (0.36 + (gained / 150.0) * 0.24).clamp(0.36, 0.60),
            isPlayer: ent.isPlayer,
          ));
          if (captureAnims.length > maxCaptureAnims) captureAnims.removeAt(0);
        }
      }

      if (shockwaves.length < maxShockwaves) {
        shockwaves.add(Shockwave(capPos, math.min(155, 50 + gained * 0.8), ent.color.fill));
      }
      _spawnBurst(capPos, ent.color.fill, ent.isPlayer ? math.min(14, 4 + gained ~/ 9) : 4, 165);

      if (ent == player && phase == MatchPhase.playing) {
        if (gained >= 28) shake = math.max(shake, 4.2);
        _hapticLight();
        final pctStr = (gained / math.max(1, playableCells) * 100).toStringAsFixed(1);
        popups.add(FloatingPopup(capPos, '+$pctStr%', ent.color.fill, scale: gained >= 35 ? 1.25 : 1.0));
      }

      // Enclosed rivals eliminated
      for (var i = entities.length - 1; i >= 0; i--) {
        final other = entities[i];
        if (!other.alive || other.id == eid) continue;
        final oc = _compId[_cellY(other.pos.dy) * cols + _cellX(other.pos.dx)];
        if (oc != 0 && oc != largestComp) {
          _eliminate(other, ent, 'trapped');
        }
      }
    }
  }

  void _clearEntityTerritory(int entityId) {
    for (var i = 0; i < totalCells; i++) {
      if (grid[i] == entityId) grid[i] = 0;
    }
    cellCounts[entityId] = 0;
  }

  void _eliminate(EmpireEntity vic, EmpireEntity? killer, String verb) {
    if (!vic.alive) return;
    vic.alive = false;
    vic.respawnTimer = 2.6;
    vic.trail.clear();
    vic.smoothPath = Path();

    shockwaves.add(Shockwave(vic.pos, 145, vic.color.fill));
    _spawnBurst(vic.pos, vic.color.fill, 30, 260);
    _clearEntityTerritory(vic.id);

    if (killer != null && killer.alive && killer.id != vic.id) {
      killer.kills++;
      killer.energy = 100;
      _claimCircle(killer, vic.pos, 2.0);
      _addFeed('${killer.name} $verb ${vic.name}', killer.color.fill);
      if (killer == player && phase == MatchPhase.playing) {
        runKills++;
        profile.totalElims++;
        profile.questProgress['m_kills'] = (profile.questProgress['m_kills'] ?? 0) + 1;
        shake = math.max(shake, 8.0);
        _hapticHeavy();
        _showBanner('ELIMINATED ${vic.name.toUpperCase()}!', const Color(0xFFFF5A5F));
        popups.add(FloatingPopup(vic.pos, 'KO!', const Color(0xFFFFD13B), scale: 1.3));
      }
    }

    if (phase == MatchPhase.playing) {
      if (vic == player) {
        _hapticHeavy();
        _finishMatch(
          false,
          killer != null ? '${killer.name} cut your trail!' : 'Eliminated!',
          eliminatedEarly: true,
        );
      } else if (aliveRivalsCount == 0 && player != null && player!.alive) {
        // Fill remaining country bonus visually if all rivals defeated?
        // Actually commit whatever player truly captured (player can return or win!)
        _hapticHeavy();
        _finishMatch(true, 'Defeated all rivals in $activeCountryName!');
      }
    }
  }

  /// Downsamples `playableMask` and `capturedThisMatchGrid` to the persistent
  /// 64×48 bitset resolution so ownership survives across matches & app restarts.
  ({Uint8List playableBits, Uint8List capturedBits}) exportMatchCaptureBits() {
    final pBits = Uint8List(CountryOwnershipMask.totalBits);
    final cBits = Uint8List(CountryOwnershipMask.totalBits);
    for (var my = 0; my < CountryOwnershipMask.maskH; my++) {
      final y0 = (my * rows / CountryOwnershipMask.maskH).floor();
      final y1 = math.max(y0 + 1, ((my + 1) * rows / CountryOwnershipMask.maskH).ceil());
      for (var mx = 0; mx < CountryOwnershipMask.maskW; mx++) {
        final x0 = (mx * cols / CountryOwnershipMask.maskW).floor();
        final x1 = math.max(x0 + 1, ((mx + 1) * cols / CountryOwnershipMask.maskW).ceil());
        var hasPlayable = false;
        var hasCaptured = false;
        for (var y = y0; y < y1 && y < rows; y++) {
          for (var x = x0; x < x1 && x < cols; x++) {
            final idx = y * cols + x;
            if (playableMask[idx] == 1) {
              hasPlayable = true;
              if (capturedThisMatchGrid[idx] == 1) hasCaptured = true;
            }
          }
        }
        final bi = my * CountryOwnershipMask.maskW + mx;
        if (hasPlayable) pBits[bi] = 1;
        if (hasCaptured) cBits[bi] = 1;
      }
    }
    return (playableBits: pBits, capturedBits: cBits);
  }

  void _finishMatch(bool won, String reason, {bool eliminatedEarly = false}) {
    phase = MatchPhase.gameOver;
    runWon = won;
    runReason = reason;

    // Make sure current live player territory is recorded in capturedThisMatchGrid
    if (player != null) {
      final pid = player!.id;
      for (var i = 0; i < totalCells; i++) {
        if (grid[i] == pid && playableMask[i] == 1) capturedThisMatchGrid[i] = 1;
      }
    }

    if (runPeakPct > profile.bestPct) profile.bestPct = runPeakPct;
    final prevAreaMission = profile.questProgress['m_area'] ?? 0;
    if (runPeakPct.floor() > prevAreaMission) {
      profile.questProgress['m_area'] = runPeakPct.floor();
    }

    // Commit persistent country ownership using idempotent txId!
    final cm = profile.conquest;
    if (cm != null) {
      final bits = exportMatchCaptureBits();
      final outcome = cm.commitMatchResult(
        txId: currentMatchTxId ?? cm.createMatchTxId(activeCountryId),
        countryId: activeCountryId,
        playableBits: bits.playableBits,
        capturedBits: bits.capturedBits,
      );
      lastCommitOutcome = outcome;
      if (!outcome.alreadyApplied) {
        runCoins = outcome.totalCoinsAwarded;
        runXp = outcome.totalXpAwarded;
        profile.coins += outcome.totalCoinsAwarded;
        profile.xp += outcome.totalXpAwarded;
        if (outcome.countryNewlyConquered) profile.totalWins++;
        for (final cid in outcome.newlyUnlockedContinents) {
          final contRec = profile.worldDb?.continentById(cid);
          if (contRec != null) profile.grantContinentCosmetic(contRec);
        }
      }
    }

    profile.syncMissionSnapshots();
    profile.save();
    notifyListeners();
  }

  void _showBanner(String text, Color color) {
    bannerText = text;
    bannerColor = color;
    bannerTimer = 2.4;
  }

  void _addFeed(String text, Color color) {
    feed.insert(0, FeedEntry(text, color));
    if (feed.length > 4) feed.removeLast();
  }

  void _spawnBurst(Offset pos, Color color, int count, double speed) {
    final allowed = math.min(count, maxParticles - particles.length);
    for (var i = 0; i < allowed; i++) {
      final a = _rng.nextDouble() * math.pi * 2;
      final v = (0.35 + _rng.nextDouble() * 0.85) * speed;
      particles.add(Particle(
        pos,
        Offset(math.cos(a) * v, math.sin(a) * v),
        3.0 + _rng.nextDouble() * 4.2,
        0.34 + _rng.nextDouble() * 0.42,
        color,
      ));
    }
  }

  // Optional future active ability stubs preserved for backward compatibility
  void triggerEmp() {}
  void triggerShield() {}
  void triggerRecall() {}

  void tick(double rawDt) {
    if (phase == MatchPhase.paused || phase == MatchPhase.gameOver) return;
    final dt = rawDt.clamp(0.001, 0.045);
    time += dt;

    if (phase == MatchPhase.playing) {
      modeTimeLeft -= dt;
      if (modeTimeLeft <= 0) {
        modeTimeLeft = 0;
        _finishMatch(false, 'Time up — your captured territory was saved!');
        return;
      }
    }

    _tickCount++;

    // Respawn bots ONLY during the live lobby demo
    var aliveBots = entities.where((e) => !e.isPlayer && e.alive).length;
    final demoTargetBots = math.min(currentRivalCount, 10);
    for (var i = entities.length - 1; i >= 0; i--) {
      final e = entities[i];
      if (!e.alive) {
        e.respawnTimer -= dt;
        if (e.respawnTimer <= 0) {
          entities.removeAt(i);
          if (phase == MatchPhase.lobby) {
            if (!e.isPlayer && aliveBots < demoTargetBots) {
              _spawnEntity(
                isPlayer: false,
                name: _botNames[_rng.nextInt(_botNames.length)],
                colorIdx: _pickFreeColor(),
                skinId: _botSkins[_rng.nextInt(_botSkins.length)],
                patternId: 'gloss',
                trailId: 'ribbon',
                forcedPos: _findCountrySpawn(minDist: 160),
              );
              aliveBots++;
            } else if (e.isPlayer) {
              player = _spawnEntity(
                isPlayer: true,
                name: 'KAI',
                colorIdx: profile.colorIdx,
                skinId: profile.skinId,
                patternId: profile.patternId,
                trailId: profile.trailId,
                forcedPos: _findCountrySpawn(minDist: 0, preferCenter: true),
              );
            }
          }
        }
      }
    }

    // Move entities with natural accel/decel, boost anticipation->burst->recovery,
    // and continuous Paper.io 2-style outer-boundary gliding rail!
    for (var ei = 0; ei < entities.length; ei++) {
      final ent = entities[ei];
      if (!ent.alive) continue;
      if (ent.comboTimer > 0) {
        ent.comboTimer -= dt;
        if (ent.comboTimer <= 0) ent.combo = 1;
      }
      if (ent.squash > 0) ent.squash = math.max(0, ent.squash - dt * 5.0);
      if (ent.shieldTimer > 0) ent.shieldTimer = math.max(0, ent.shieldTimer - dt);

      // Energy regen + boost cooldown
      if (ent.boostCooldown > 0) ent.boostCooldown = math.max(0, ent.boostCooldown - dt);
      if (ent.boostPhase == BoostPhase.ready) {
        ent.energy = math.min(100.0, ent.energy + boostEnergyRegen * dt);
      }

      // Advance boost state machine (anticipation -> burst -> recovery -> ready)
      var boostSpeedMul = 1.0;
      var targetScaleX = 1.0;
      var targetScaleY = 1.0;
      var targetIntensity = 0.0;
      switch (ent.boostPhase) {
        case BoostPhase.ready:
          ent.dashing = false;
          break;
        case BoostPhase.anticipation:
          ent.boostTimer -= dt;
          boostSpeedMul = 0.86; // Brief coil before surge!
          targetScaleX = 0.84;
          targetScaleY = 1.18;
          targetIntensity = 0.25;
          if (ent.boostTimer <= 0) {
            ent.boostPhase = BoostPhase.burst;
            ent.boostTimer = boostBurstDur;
            if (ent.isPlayer && afterimages.length < maxAfterimages) {
              _spawnBurst(ent.pos - Offset(math.cos(ent.angle) * 14, math.sin(ent.angle) * 14), ent.color.light, 5, 110);
            }
          }
          break;
        case BoostPhase.burst:
          ent.boostTimer -= dt;
          final burstFrac = (ent.boostTimer / boostBurstDur).clamp(0.0, 1.0);
          boostSpeedMul = 1.0 + (boostBurstSpeedMul - 1.0) * (0.4 + 0.6 * math.sin(burstFrac * math.pi * 0.5));
          targetScaleX = 1.24; // Stretched forward running lunge!
          targetScaleY = 0.85;
          targetIntensity = 0.55 + 0.45 * burstFrac;
          if (afterimages.length < maxAfterimages && (_tickCount % 2 == 0 || ent.isPlayer)) {
            afterimages.add(Afterimage(ent.pos, ent.angle, ent.color.light));
          }
          if (ent.boostTimer <= 0) {
            ent.boostPhase = BoostPhase.recovery;
            ent.boostTimer = boostRecoveryDur;
          }
          break;
        case BoostPhase.recovery:
          ent.boostTimer -= dt;
          final recFrac = (ent.boostTimer / boostRecoveryDur).clamp(0.0, 1.0);
          boostSpeedMul = 1.0 + 0.14 * recFrac;
          targetScaleX = 1.0 + 0.08 * recFrac;
          targetScaleY = 1.0 - 0.05 * recFrac;
          targetIntensity = 0.25 * recFrac;
          if (ent.boostTimer <= 0) {
            ent.boostPhase = BoostPhase.ready;
            ent.dashing = false;
          }
          break;
      }
      final springRate = (dt * 16.0).clamp(0.0, 1.0);
      ent.boostScaleX += (targetScaleX - ent.boostScaleX) * springRate;
      ent.boostScaleY += (targetScaleY - ent.boostScaleY) * springRate;
      ent.boostIntensity += (targetIntensity - ent.boostIntensity) * (dt * 12.0).clamp(0.0, 1.0);

      ent.blinkTimer -= dt;
      if (ent.blinkTimer <= 0) {
        ent.blinking = !ent.blinking;
        ent.blinkTimer = ent.blinking ? 0.14 : (2.4 + _rng.nextDouble() * 3.0);
      }

      double desired = ent.angle;
      if (ent.isPlayer && phase == MatchPhase.playing) {
        if (steerAngle != null) desired = steerAngle!;
      } else {
        // Stagger AI steering updates in high-bot-count arenas (30-40 bots) for 60 FPS!
        if (entities.length <= 20 || ((_tickCount + ei) % 2 == 0)) {
          desired = _updateAI(ent, dt);
        } else {
          desired = ent.aiTargetAngle;
        }
      }

      // Continuous Paper.io 2-style outer-boundary gliding rail (ONLY on activeArenaCurves!)
      final desiredVec = Offset(math.cos(desired), math.sin(desired));
      final qHit = _queryNearestArenaCurve(ent.pos, preferIndex: ent.glideCurveIndex);
      var targetGlide = false;
      var moveAngle = ent.angle;
      var turnDelta = 0.0;

      if (qHit != null) {
        final q = qHit.query;
        ent.glideCurveIndex = qHit.curveIndex;
        final effDist = q.signedDistance - boundaryClearance;
        final inwardDot = desiredVec.dx * q.inwardNormal.dx + desiredVec.dy * q.inwardNormal.dy;

        final nearCoast = effDist <= boundaryGlideBand;
        final steeringDecisivelyIn = inwardDot > 0.35;
        final pushingOrSkimming = inwardDot < 0.22 || (effDist <= 4.0 && !steeringDecisivelyIn);

        if (nearCoast && !steeringDecisivelyIn && pushingOrSkimming) {
          targetGlide = true;
          final rawTanDot = desiredVec.dx * q.tangent.dx + desiredVec.dy * q.tangent.dy;

          if (ent.glideDirSign == 0.0) {
            final curTanDot = math.cos(ent.angle) * q.tangent.dx + math.sin(ent.angle) * q.tangent.dy;
            if (rawTanDot.abs() > 0.14) {
              ent.glideDirSign = rawTanDot >= 0 ? 1.0 : -1.0;
            } else {
              ent.glideDirSign = curTanDot >= 0 ? 1.0 : -1.0;
            }
          } else if (rawTanDot.abs() > 0.56 && (rawTanDot * ent.glideDirSign) < 0) {
            ent.glideDirSign = rawTanDot >= 0 ? 1.0 : -1.0;
          }

          final tanVec = q.tangent * ent.glideDirSign;
          final tanAngle = math.atan2(tanVec.dy, tanVec.dx);
          ent.glideTangent = tanVec;
          ent.glideNormal = q.inwardNormal;

          final prox = 1.0 - (effDist.clamp(0.0, boundaryGlideBand) / boundaryGlideBand);
          final glideInfluence = (prox * prox * (3.0 - 2.0 * prox)).clamp(0.28, 1.0);
          final blendTargetAngle = _normAngle(desired + _normAngle(tanAngle - desired) * glideInfluence);

          final maxTurn = (7.2 + 4.4 * prox) * dt;
          final diff = _normAngle(blendTargetAngle - ent.angle);
          turnDelta = diff.clamp(-maxTurn, maxTurn);
          moveAngle = ent.angle + turnDelta;
        } else {
          ent.glideDirSign = 0.0;
          final maxTurn = (steeringDecisivelyIn && nearCoast ? 8.8 : 7.0) * dt;
          final diff = _normAngle(desired - ent.angle);
          turnDelta = diff.clamp(-maxTurn, maxTurn);
          moveAngle = ent.angle + turnDelta;
        }
      } else {
        ent.glideDirSign = 0.0;
        final maxTurn = 7.0 * dt;
        final diff = _normAngle(desired - ent.angle);
        turnDelta = diff.clamp(-maxTurn, maxTurn);
        moveAngle = ent.angle + turnDelta;
      }

      ent.angle = moveAngle;
      // Smooth turning lean + velocity-synced running bob phase
      final targetLean = (turnDelta / (dt * 7.0)).clamp(-1.0, 1.0);
      ent.turnLean += (targetLean - ent.turnLean) * (dt * 10.0).clamp(0.0, 1.0);

      // Smooth outer-boundary glide bonus ramp (1.0 -> 1.18x)
      final targetBlend = targetGlide ? 1.0 : 0.0;
      ent.glideBlend += (targetBlend - ent.glideBlend) * (dt * (targetGlide ? 5.2 : 3.8)).clamp(0.0, 1.0);
      if (ent.glideBlend < 0.01 && !targetGlide) ent.glideBlend = 0.0;
      ent.onBoundaryGlide = ent.glideBlend > 0.22;

      final glideMul = 1.0 + (boundaryGlideSpeedMul - 1.0) * ent.glideBlend;
      final targetSpeed = ent.baseSpeed * glideMul * boostSpeedMul;
      // Natural acceleration / deceleration smoothing
      final accelRate = targetSpeed > ent.currentSpeed ? 9.5 : 6.8;
      ent.currentSpeed += (targetSpeed - ent.currentSpeed) * (dt * accelRate).clamp(0.0, 1.0);
      ent.currentSpeedMul = ent.currentSpeed / math.max(1.0, ent.baseSpeed);
      ent.runPhase += (ent.currentSpeed / 30.0) * dt;

      var nextPos = Offset(
        (ent.pos.dx + math.cos(ent.angle) * ent.currentSpeed * dt).clamp(16.0, worldW - 16.0),
        (ent.pos.dy + math.sin(ent.angle) * ent.currentSpeed * dt).clamp(16.0, worldH - 16.0),
      );

      // Unified spline containment clamp (zero bouncing/snapping!)
      if (activeArenaCurves.isNotEmpty) {
        final idx = (ent.glideCurveIndex >= 0 && ent.glideCurveIndex < activeArenaCurves.length)
            ? ent.glideCurveIndex
            : 0;
        final qAfter = activeArenaCurves[idx].query(nextPos);
        if (qAfter.signedDistance < boundaryClearance) {
          nextPos = qAfter.closestPoint + qAfter.inwardNormal * boundaryClearance;
          if (targetGlide) {
            if (ent.glideDirSign == 0.0) {
              final curDot = math.cos(ent.angle) * qAfter.tangent.dx + math.sin(ent.angle) * qAfter.tangent.dy;
              ent.glideDirSign = curDot >= 0 ? 1.0 : -1.0;
            }
            final tVec = qAfter.tangent * ent.glideDirSign;
            final tAng = math.atan2(tVec.dy, tVec.dx);
            ent.angle += _normAngle(tAng - ent.angle) * (dt * 12.0).clamp(0.0, 1.0);
            ent.glideTangent = tVec;
            ent.glideNormal = qAfter.inwardNormal;
            if (ent.glideBlend > 0.45 && afterimages.length < maxAfterimages && _rng.nextDouble() < 0.30) {
              afterimages.add(Afterimage(ent.pos, ent.angle, ent.color.light));
            }
          }
        }
      }
      ent.pos = nextPos;

      final inOwn = grid[_cellY(ent.pos.dy) * cols + _cellX(ent.pos.dx)] == ent.id;
      if (inOwn) {
        if (ent.trail.isNotEmpty) _completeLoopCapture(ent);
        ent.outsideTime = 0;
      } else {
        ent.outsideTime += dt;
        if (ent.trail.isEmpty || (ent.pos - ent.trail.last).distance >= 11) {
          ent.trail.add(ent.pos);
        }
      }
    }

    // Danger proximity
    var targetDanger = 0.0;
    if (phase == MatchPhase.playing && player != null && player!.alive && player!.trail.length > 1) {
      for (final o in entities) {
        if (!o.alive || o.id == player!.id) continue;
        final d = (o.pos - player!.pos).distance;
        if (d < 240) targetDanger = math.max(targetDanger, 1 - d / 240);
      }
    }
    dangerLevel += (targetDanger - dangerLevel) * (dt * 7).clamp(0, 1);

    // Trail cuts (independent calibrated collision radius, unaffected by larger visual scale!)
    final r2 = trailCutRadius * trailCutRadius;
    for (var i = 0; i < entities.length; i++) {
      final atk = entities[i];
      if (!atk.alive) continue;
      for (var j = 0; j < entities.length; j++) {
        final vic = entities[j];
        if (!vic.alive || vic.id == atk.id || vic.trail.length < 2 || vic.shieldTimer > 0) continue;
        var cut = false;
        for (var k = 0; k < vic.trail.length - 1; k++) {
          if (_distSegSq(atk.pos, vic.trail[k], vic.trail[k + 1]) <= r2) {
            cut = true;
            break;
          }
        }
        if (!cut && (atk.pos - vic.pos).distance > (collisionRadius + 10) && _distSegSq(atk.pos, vic.trail.last, vic.pos) <= r2) {
          cut = true;
        }
        if (cut) {
          _eliminate(vic, atk, 'cut');
          continue;
        }
      }
    }

    // Live track peak & check 98% full-country sweep victory
    if (phase == MatchPhase.playing && player != null && player!.alive) {
      final p = _pctOf(player!);
      if (p > runPeakPct) runPeakPct = p;
      final prevArea = profile.questProgress['m_area'] ?? 0;
      if (p.floor() > prevArea) profile.questProgress['m_area'] = p.floor();
      if (p >= 98.0) {
        _finishMatch(true, 'Conquered 100% of $activeCountryName!');
        return;
      }
    }

    // Decay bounded FX pools
    for (var i = captureAnims.length - 1; i >= 0; i--) {
      captureAnims[i].elapsed += dt;
      if (captureAnims[i].isDone) captureAnims.removeAt(i);
    }
    for (var i = afterimages.length - 1; i >= 0; i--) {
      afterimages[i].life -= dt;
      if (afterimages[i].life <= 0) afterimages.removeAt(i);
    }
    for (var i = particles.length - 1; i >= 0; i--) {
      final p = particles[i];
      p.pos += p.vel * dt;
      p.vel *= 0.93;
      p.life -= dt;
      if (p.life <= 0) particles.removeAt(i);
    }
    for (var i = shockwaves.length - 1; i >= 0; i--) {
      final s = shockwaves[i];
      s.radius += (s.maxRadius - s.radius) * (dt * 8).clamp(0, 1);
      s.alpha -= dt * 1.65;
      if (s.alpha <= 0) shockwaves.removeAt(i);
    }
    for (var i = popups.length - 1; i >= 0; i--) {
      popups[i].pos += Offset(0, -38 * dt);
      popups[i].life -= dt;
      if (popups[i].life <= 0) popups.removeAt(i);
    }
    for (var i = feed.length - 1; i >= 0; i--) {
      feed[i].life -= dt;
      if (feed[i].life <= 0) feed.removeAt(i);
    }
    if (bannerTimer > 0) {
      bannerTimer -= dt;
      if (bannerTimer <= 0) bannerText = null;
    }
    if (shake > 0) shake = math.max(0, shake - dt * 28);

    _rebuildDirtyPaths();

    // Camera framing with smooth velocity look-ahead & crisp character prominence
    final focus = (player != null && player!.alive) ? player : entities.where((e) => e.alive).firstOrNull;
    if (focus != null) {
      final targetLookAhead = phase == MatchPhase.playing
          ? Offset(math.cos(focus.angle), math.sin(focus.angle)) * (focus.currentSpeed * 0.22).clamp(0.0, 62.0)
          : Offset.zero;
      _camLookAhead = Offset.lerp(_camLookAhead, targetLookAhead, (dt * 4.5).clamp(0, 1))!;
      final targetCam = Offset(
        (focus.pos.dx + _camLookAhead.dx).clamp(180.0, worldW - 180.0),
        (focus.pos.dy + _camLookAhead.dy).clamp(140.0, worldH - 140.0),
      );
      camPos = Offset.lerp(camPos, targetCam, (dt * 7.2).clamp(0, 1))!;
      final pct = _pctOf(focus) / 100.0;
      final boostZoomPull = focus.boostIntensity * 0.04;
      final tZoom = phase == MatchPhase.lobby
          ? 0.56
          : ((0.98 - pct * 0.56 - boostZoomPull).clamp(0.62, 1.00));
      camZoom += (tZoom - camZoom) * (dt * 3.2).clamp(0, 1);
    }

    _uiEmitTimer += dt;
    if (_uiEmitTimer >= 0.08) {
      _uiEmitTimer = 0;
      if (phase == MatchPhase.playing) notifyListeners();
    }
  }

  double _updateAI(EmpireEntity ent, double dt) {
    final inOwn = grid[_cellY(ent.pos.dy) * cols + _cellX(ent.pos.dx)] == ent.id;
    ent.aiTimer -= dt;
    final probePos = Offset(
      (ent.pos.dx + math.cos(ent.angle) * 78).clamp(0.0, worldW - 1.0),
      (ent.pos.dy + math.sin(ent.angle) * 78).clamp(0.0, worldH - 1.0),
    );
    final nearCoast = activeArenaCurves.isNotEmpty
        ? !isInsideOuterBoundary(probePos)
        : playableMask[_cellY(probePos.dy) * cols + _cellX(probePos.dx)] == 0;
    const margin = 100.0;
    if (nearCoast || ent.pos.dx < margin || ent.pos.dx > worldW - margin || ent.pos.dy < margin || ent.pos.dy > worldH - margin) {
      final hit = _queryNearestArenaCurve(ent.pos, preferIndex: ent.glideCurveIndex);
      if (hit != null) {
        final steer = hit.query.inwardNormal * 0.85 + hit.query.tangent * (ent.aiLoopDir * 0.45);
        ent.aiTargetAngle = math.atan2(steer.dy, steer.dx);
      } else {
        ent.aiTargetAngle = math.atan2(worldH / 2 - ent.pos.dy, worldW / 2 - ent.pos.dx);
      }
      return ent.aiTargetAngle;
    }

    if (!inOwn) {
      var threat = double.infinity;
      for (final o in entities) {
        if (o.alive && o.id != ent.id) threat = math.min(threat, (o.pos - ent.pos).distance);
      }
      final maxOut = ent.personality == 'expander' ? 3.8 : 2.7;
      if (threat < 185 || ent.outsideTime > maxOut) {
        ent.aiState = 'return';
      }
    }

    if (ent.personality == 'hunter' || ent.personality == 'opportunist') {
      Offset? target;
      var best = ent.personality == 'hunter' ? 280.0 : 185.0;
      for (final o in entities) {
        if (!o.alive || o.id == ent.id || o.trail.length < 3) continue;
        for (var i = 0; i < o.trail.length; i += 2) {
          final d = (o.trail[i] - ent.pos).distance;
          if (d < best) {
            best = d;
            target = o.trail[i];
          }
        }
      }
      if (target != null && ent.trail.length < 15) {
        ent.aiState = 'hunt';
        ent.aiTargetAngle = math.atan2(target.dy - ent.pos.dy, target.dx - ent.pos.dx);
        return ent.aiTargetAngle;
      }
    }

    if (inOwn) {
      if (ent.aiState == 'return' || ent.aiState == 'hunt') {
        ent.aiState = 'roam';
        ent.aiTimer = 0.6 + _rng.nextDouble() * 0.9;
      }
      if (ent.aiTimer <= 0) {
        ent.aiTargetAngle = math.atan2(worldH / 2 - ent.pos.dy, worldW / 2 - ent.pos.dx) + (_rng.nextDouble() - 0.5) * 2.4;
        ent.aiLoopDir = _rng.nextBool() ? 1.0 : -1.0;
        ent.aiCurvePhase = 0;
        ent.aiTimer = 0.9 + _rng.nextDouble() * 1.1;
      }
      return ent.aiTargetAngle;
    }

    if (ent.aiState == 'return') {
      final home = _nearestOwnCell(ent);
      ent.aiTargetAngle = home != null
          ? math.atan2(home.dy - ent.pos.dy, home.dx - ent.pos.dx)
          : math.atan2(worldH / 2 - ent.pos.dy, worldW / 2 - ent.pos.dx);
      return ent.aiTargetAngle;
    }

    ent.aiCurvePhase += dt;
    ent.aiTargetAngle += ent.aiLoopDir * (ent.personality == 'expander' ? 0.55 : 0.95) * dt;
    if (ent.aiCurvePhase > 2.1) ent.aiState = 'return';
    return ent.aiTargetAngle;
  }

  Offset? _nearestOwnCell(EmpireEntity ent) {
    final sx = _cellX(ent.pos.dx);
    final sy = _cellY(ent.pos.dy);
    double best2 = double.infinity;
    Offset? best;
    for (var r = 1; r <= 34; r += (r > 12 ? 2 : 1)) {
      for (var d = -r; d <= r; d += (r > 10 ? 2 : 1)) {
        final pts = [(sx + d, sy - r), (sx + d, sy + r), (sx - r, sy + d), (sx + r, sy + d)];
        for (final (cx, cy) in pts) {
          if (cx < 0 || cx >= cols || cy < 0 || cy >= rows) continue;
          if (grid[cy * cols + cx] == ent.id) {
            final d2 = ((cx - sx) * (cx - sx) + (cy - sy) * (cy - sy)).toDouble();
            if (d2 < best2) {
              best2 = d2;
              best = Offset((cx + 0.5) * cellSize, (cy + 0.5) * cellSize);
            }
          }
        }
      }
      if (best != null && r > 3) break;
    }
    return best;
  }

  double _normAngle(double a) {
    while (a > math.pi) {
      a -= math.pi * 2;
    }
    while (a < -math.pi) {
      a += math.pi * 2;
    }
    return a;
  }

  double _distSegSq(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final l2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (l2 < 0.001) return (p - a).distanceSquared;
    final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / l2).clamp(0.0, 1.0);
    final c = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
    return (p - c).distanceSquared;
  }
}
