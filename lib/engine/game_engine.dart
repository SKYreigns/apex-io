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

class EmpireEntity {
  final int id;
  final bool isPlayer;
  String name;
  int colorIdx;
  String skinId;
  String patternId;
  String trailId;

  bool alive = true;
  bool onBoundaryGlide = false;
  Offset pos;
  double angle;
  double baseSpeed;
  final List<Offset> trail = [];

  double energy = 100;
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
  });

  EmpireColor get color => kEmpireColors[colorIdx % kEmpireColors.length];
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
  static const double boundaryGlideSpeedMul = 1.16;

  static const _botNames = ['Vex', 'Nova', 'Mira', 'Atlas', 'Sora', 'Zed', 'Kairo', 'Luma'];
  static const _botSkins = ['wolf', 'panda', 'tiger', 'knight', 'dragon', 'raccoon'];
  static const _personalities = ['expander', 'hunter', 'opportunist', 'defender'];

  final PlayerProfile profile;
  final math.Random _rng = math.Random();

  // Authoritative grids
  final Uint8List grid = Uint8List(totalCells);
  final Uint8List playableMask = Uint8List(totalCells);
  final Uint8List permanentMaskGrid = Uint8List(totalCells); // Previously owned cells loaded at match start
  final Uint8List capturedThisMatchGrid = Uint8List(totalCells); // Exact cells player captured this match
  int playableCells = totalCells;
  final Int32List _compId = Int32List(totalCells);
  final Int32List _stack = Int32List(totalCells);
  final Int32List cellCounts = Int32List(64);

  // Cached smooth contour for pre-owned permanent territory overlay
  Path permanentSmoothPath = Path();

  final List<EmpireEntity> entities = [];
  final List<PowerUpItem> powerUps = [];
  final List<BeaconItem> beacons = [];
  final List<Particle> particles = [];
  final List<Shockwave> shockwaves = [];
  final List<FloatingPopup> popups = [];
  final List<Afterimage> afterimages = [];
  final List<FeedEntry> feed = [];

  EmpireEntity? player;
  MatchPhase phase = MatchPhase.lobby;
  MatchCommitOutcome? lastCommitOutcome;
  String? currentMatchTxId;
  String activeCountryId = 'usa';
  String activeCountryName = 'United States';
  String activeCountryIso2 = 'US';
  String activeContinentId = 'north_america';
  String activeContinentName = 'North America';
  int activeBotCount = 4;
  double activeBotSpeedMul = 1.0;

  Offset camPos = const Offset(worldW / 2, worldH / 2);
  double camZoom = 0.72;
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
  double _uiEmitTimer = 0;

  GameEngine(this.profile) {
    _syncActiveCountryMeta(profile.activeCountryId ?? 'usa');
    setupMatch(demo: true);
  }

  CountryRecord? get activeCountryRecord => profile.worldDb?.countryById(activeCountryId);
  int get currentRivalCount => activeBotCount;
  int get aliveRivalsCount => entities.where((e) => !e.isPlayer && e.alive).length;

  void _syncActiveCountryMeta(String countryId) {
    final rec = profile.worldDb?.countryById(countryId);
    if (rec != null) {
      activeCountryId = rec.id;
      activeCountryName = rec.name;
      activeCountryIso2 = rec.iso2;
      activeContinentId = rec.continentId;
      activeContinentName = profile.worldDb?.continentById(rec.continentId)?.name ?? rec.continentId;
      activeBotCount = rec.botCount;
      activeBotSpeedMul = rec.botSpeedMul;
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
      activeBotCount = 3;
      activeBotSpeedMul = 0.96;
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

  void startMatch({String? countryId}) {
    if (countryId != null) {
      _syncActiveCountryMeta(countryId);
      profile.save();
    } else if (profile.worldDb != null && profile.conquest != null) {
      _syncActiveCountryMeta(profile.conquest!.selectedCountryId);
    }
    lastCommitOutcome = null;
    currentMatchTxId = profile.conquest?.createMatchTxId(activeCountryId) ?? 'tx_${DateTime.now().microsecondsSinceEpoch}';
    setupMatch(demo: false);
    phase = MatchPhase.playing;
    _showBanner('$activeCountryName — CAPTURE TERRITORY!', profile.color.fill);
    _hapticMedium();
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
    _nextId = 1;

    runKills = 0;
    runCoins = 0;
    runXp = 0;
    runPeakPct = 0;
    runWon = false;
    runReason = '';
    modeTimeLeft = 180;
    dangerLevel = 0;
    shake = 0;
    steerAngle = null;
    dashInput = false;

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
    for (var i = 0; i < currentRivalCount; i++) {
      var bn = _botNames[i % _botNames.length];
      if (usedNames.contains(bn)) bn = _botNames[(i + 3) % _botNames.length];
      usedNames.add(bn);
      final sp = _findCountrySpawn(minDist: 210);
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
    camZoom = demo ? 0.54 : 0.84;
    runPeakPct = _pctOf(player!);
    _rebuildDirtyPaths();
  }

  /// Rasterizes the active country's authoritative local geometry into `playableMask`.
  void _buildCountryMask(String countryId) {
    final db = profile.worldDb;
    final localGeom = db?.getLocalGeometry(countryId);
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
    );
    entities.add(ent);
    _claimCircle(ent, pos, 3.0);
    return ent;
  }

  int _cellX(double wx) => (wx / cellSize).floor().clamp(0, cols - 1);
  int _cellY(double wy) => (wy / cellSize).floor().clamp(0, rows - 1);

  bool _isNearCoastline(Offset pos) {
    final cx = _cellX(pos.dx);
    final cy = _cellY(pos.dy);
    if (cx <= 0 || cx >= cols - 1 || cy <= 0 || cy >= rows - 1) return true;
    return playableMask[cy * cols + (cx - 1)] == 0 ||
        playableMask[cy * cols + (cx + 1)] == 0 ||
        playableMask[(cy - 1) * cols + cx] == 0 ||
        playableMask[(cy + 1) * cols + cx] == 0 ||
        playableMask[cy * cols + math.max(0, cx - 2)] == 0 ||
        playableMask[cy * cols + math.min(cols - 1, cx + 2)] == 0 ||
        playableMask[math.max(0, cy - 2) * cols + cx] == 0 ||
        playableMask[math.min(rows - 1, cy + 2) * cols + cx] == 0;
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

  void _rebuildDirtyPaths() {
    for (final e in entities) {
      if (e.alive && e.pathDirty) {
        e.pathDirty = false;
        e.smoothPath = buildSmoothTerritoryPath(
          grid: grid,
          cols: cols,
          rows: rows,
          entityId: e.id,
          cellSize: cellSize,
        );
        e.smoothBounds = e.smoothPath.getBounds();
      }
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
      ent.energy = math.min(100, ent.energy + math.min(60, gained * 0.7));
      ent.combo = (ent.comboTimer > 0 && gained >= 5) ? math.min(8, ent.combo + 1) : (gained >= 5 ? 1 : ent.combo);
      ent.comboTimer = 7.0;
      ent.squash = 1.0;

      shockwaves.add(Shockwave(capPos, math.min(160, 48 + gained * 0.8), ent.color.fill));
      _spawnBurst(capPos, ent.color.fill, math.min(20, 5 + gained ~/ 6), 190);

      if (ent == player && phase == MatchPhase.playing) {
        if (gained >= 28) shake = math.max(shake, 5.5);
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
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * math.pi * 2;
      final v = (0.35 + _rng.nextDouble() * 0.85) * speed;
      particles.add(Particle(
        pos,
        Offset(math.cos(a) * v, math.sin(a) * v),
        3.0 + _rng.nextDouble() * 4.5,
        0.35 + _rng.nextDouble() * 0.45,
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

    // Respawn bots ONLY during the live lobby demo
    var aliveBots = entities.where((e) => !e.isPlayer && e.alive).length;
    for (var i = entities.length - 1; i >= 0; i--) {
      final e = entities[i];
      if (!e.alive) {
        e.respawnTimer -= dt;
        if (e.respawnTimer <= 0) {
          entities.removeAt(i);
          if (phase == MatchPhase.lobby) {
            if (!e.isPlayer && aliveBots < currentRivalCount) {
              _spawnEntity(
                isPlayer: false,
                name: _botNames[_rng.nextInt(_botNames.length)],
                colorIdx: _pickFreeColor(),
                skinId: _botSkins[_rng.nextInt(_botSkins.length)],
                patternId: 'gloss',
                trailId: 'ribbon',
                forcedPos: _findCountrySpawn(minDist: 180),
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

    // Move entities with outer-boundary glide & moderate speed bonus!
    for (final ent in entities) {
      if (!ent.alive) continue;
      if (ent.comboTimer > 0) {
        ent.comboTimer -= dt;
        if (ent.comboTimer <= 0) ent.combo = 1;
      }
      if (ent.squash > 0) ent.squash = math.max(0, ent.squash - dt * 5.0);

      ent.blinkTimer -= dt;
      if (ent.blinkTimer <= 0) {
        ent.blinking = !ent.blinking;
        ent.blinkTimer = ent.blinking ? 0.14 : (2.4 + _rng.nextDouble() * 3.0);
      }

      double desired = ent.angle;
      if (ent.isPlayer && phase == MatchPhase.playing) {
        if (steerAngle != null) desired = steerAngle!;
      } else {
        desired = _updateAI(ent, dt);
      }

      final maxTurn = 6.6 * dt;
      final diff = _normAngle(desired - ent.angle);
      ent.angle += diff.clamp(-maxTurn, maxTurn);

      ent.onBoundaryGlide = _isNearCoastline(ent.pos);
      var spd = ent.baseSpeed * (ent.onBoundaryGlide ? boundaryGlideSpeedMul : 1.0);

      final nextX = (ent.pos.dx + math.cos(ent.angle) * spd * dt).clamp(24.0, worldW - 24.0);
      final nextY = (ent.pos.dy + math.sin(ent.angle) * spd * dt).clamp(24.0, worldH - 24.0);
      if (playableMask[_cellY(nextY) * cols + _cellX(nextX)] == 1) {
        ent.pos = Offset(nextX, nextY);
      } else {
        // Smooth tangential coastline glide along X or Y axis
        if (playableMask[_cellY(ent.pos.dy) * cols + _cellX(nextX)] == 1) {
          ent.pos = Offset(nextX, ent.pos.dy);
          ent.onBoundaryGlide = true;
        } else if (playableMask[_cellY(nextY) * cols + _cellX(ent.pos.dx)] == 1) {
          ent.pos = Offset(ent.pos.dx, nextY);
          ent.onBoundaryGlide = true;
        } else {
          ent.angle = math.atan2(worldH / 2 - ent.pos.dy, worldW / 2 - ent.pos.dx);
        }
      }

      final inOwn = grid[_cellY(ent.pos.dy) * cols + _cellX(ent.pos.dx)] == ent.id;
      if (inOwn) {
        if (ent.trail.isNotEmpty) _completeLoopCapture(ent);
        ent.outsideTime = 0;
      } else {
        ent.outsideTime += dt;
        if (ent.trail.isEmpty || (ent.pos - ent.trail.last).distance >= 12) {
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

    // Trail cuts
    for (var i = 0; i < entities.length; i++) {
      final atk = entities[i];
      if (!atk.alive) continue;
      for (var j = 0; j < entities.length; j++) {
        final vic = entities[j];
        if (!vic.alive || vic.id == atk.id) continue;
        if (vic.trail.length >= 2) {
          var cut = false;
          const r2 = 15.0 * 15.0;
          for (var k = 0; k < vic.trail.length - 1; k++) {
            if (_distSegSq(atk.pos, vic.trail[k], vic.trail[k + 1]) <= r2) {
              cut = true;
              break;
            }
          }
          if (!cut && (atk.pos - vic.pos).distance > 22 && _distSegSq(atk.pos, vic.trail.last, vic.pos) <= r2) {
            cut = true;
          }
          if (cut) {
            _eliminate(vic, atk, 'cut');
            continue;
          }
        }
      }
    }

    // Live track peak & check 95% full-country sweep victory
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

    // Decay FX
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

    final focus = (player != null && player!.alive) ? player : entities.where((e) => e.alive).firstOrNull;
    if (focus != null) {
      camPos = Offset.lerp(camPos, focus.pos, (dt * 6.5).clamp(0, 1))!;
      final pct = _pctOf(focus) / 100.0;
      final tZoom = phase == MatchPhase.lobby ? 0.54 : (0.94 - pct * 0.72).clamp(0.56, 0.96);
      camZoom += (tZoom - camZoom) * (dt * 3.0).clamp(0, 1);
    }

    _uiEmitTimer += dt;
    if (_uiEmitTimer >= 0.09) {
      _uiEmitTimer = 0;
      if (phase == MatchPhase.playing) notifyListeners();
    }
  }

  double _updateAI(EmpireEntity ent, double dt) {
    final inOwn = grid[_cellY(ent.pos.dy) * cols + _cellX(ent.pos.dx)] == ent.id;
    ent.aiTimer -= dt;
    final probeX = (ent.pos.dx + math.cos(ent.angle) * 75).clamp(0.0, worldW - 1.0);
    final probeY = (ent.pos.dy + math.sin(ent.angle) * 75).clamp(0.0, worldH - 1.0);
    final nearCoast = playableMask[_cellY(probeY) * cols + _cellX(probeX)] == 0;
    const margin = 120.0;
    if (nearCoast || ent.pos.dx < margin || ent.pos.dx > worldW - margin || ent.pos.dy < margin || ent.pos.dy > worldH - margin) {
      ent.aiTargetAngle = math.atan2(worldH / 2 - ent.pos.dy, worldW / 2 - ent.pos.dx);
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
