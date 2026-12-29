import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../data/catalog.dart';
import '../data/world_map.dart';
import 'smooth_contour.dart';

enum MatchPhase { lobby, playing, paused, gameOver }

class PowerUpItem {
  final String kind; // turbo | shield | freeze | surge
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

  // Cached smooth contour Path (rebuilt ONLY on capture/loss -> 120fps!)
  Path smoothPath = Path();
  Rect smoothBounds = Rect.zero;
  bool pathDirty = true;

  // AI fields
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
  static const int totalBots = 6;
  static const double cdEmpMax = 12.0;
  static const double cdShieldMax = 16.0;
  static const double cdRecallMax = 18.0;

  static const _botNames = ['Vex', 'Nova', 'Mira', 'Atlas', 'Sora', 'Zed', 'Kairo', 'Luma'];
  static const _botSkins = ['wolf', 'panda', 'tiger', 'knight', 'dragon', 'raccoon'];
  static const _personalities = ['expander', 'hunter', 'opportunist', 'defender'];

  final PlayerProfile profile;
  final math.Random _rng = math.Random();

  // Preallocated zero-GC grids
  final Uint8List grid = Uint8List(totalCells);
  final Uint8List playableMask = Uint8List(totalCells);
  int playableCells = totalCells;
  final Int32List _compId = Int32List(totalCells);
  final Int32List _stack = Int32List(totalCells);
  final Int32List cellCounts = Int32List(64);

  final List<EmpireEntity> entities = [];
  final List<PowerUpItem> powerUps = [];
  final List<BeaconItem> beacons = [];
  final List<Particle> particles = [];
  final List<Shockwave> shockwaves = [];
  final List<FloatingPopup> popups = [];
  final List<Afterimage> afterimages = [];
  final List<FeedEntry> feed = [];
  final Set<String> activeMatchRegions = {};

  EmpireEntity? player;
  MatchPhase phase = MatchPhase.lobby;
  MatchResult? lastMatchResult;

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
  int runBestCombo = 1;
  double runPeakPct = 0;
  bool runWon = false;
  String runReason = '';

  double? steerAngle;
  bool dashInput = false;

  double _powerTimer = 2.0;
  double _beaconTimer = 4.5;
  double _regionCheckTimer = 1.2;
  int _nextId = 1;
  double _uiEmitTimer = 0;

  GameEngine(this.profile) {
    setupMatch(demo: true);
  }

  CountryStageDef get activeCountry => profile.displayCountry;
  ContinentDef get activeContinent => findContinent(activeCountry.continentId);

  int get currentRivalCount => activeCountry.rivalCount;
  int get aliveRivalsCount => entities.where((e) => !e.isPlayer && e.alive).length;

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
      final c = findCountry(countryId);
      profile.activeContinentId = c.continentId;
      profile.activeCountryId = c.id;
      profile.save();
    } else if (profile.activeContinentId == null) {
      // Ensure a valid country is active when starting directly
      final fallback = profile.displayCountry;
      profile.activeContinentId = fallback.continentId;
      profile.activeCountryId = fallback.id;
      profile.save();
    }
    lastMatchResult = null;
    setupMatch(demo: false);
    phase = MatchPhase.playing;
    _showBanner(
      '${activeCountry.name} — DEFEAT ALL RIVALS!',
      profile.color.fill,
    );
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
    cellCounts.fillRange(0, 64, 0);
    entities.clear();
    powerUps.clear();
    beacons.clear();
    particles.clear();
    shockwaves.clear();
    popups.clear();
    afterimages.clear();
    feed.clear();
    activeMatchRegions.clear();
    _nextId = 1;

    runKills = 0;
    runCoins = 0;
    runXp = 0;
    runBestCombo = 1;
    runPeakPct = 0;
    runWon = false;
    runReason = '';
    modeTimeLeft = 180;
    dangerLevel = 0;
    shake = 0;
    steerAngle = null;
    dashInput = false;

    _buildCountryMask(activeCountry.id);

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
    final botTotal = currentRivalCount;
    for (var i = 0; i < botTotal; i++) {
      var bn = _botNames[i % _botNames.length];
      if (usedNames.contains(bn)) bn = _botNames[(i + 3) % _botNames.length];
      usedNames.add(bn);
      final sp = _findCountrySpawn(minDist: 230);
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

  void _buildCountryMask(String countryId) {
    var count = 0;
    for (var y = 0; y < rows; y++) {
      final ny = (y + 0.5) / rows;
      for (var x = 0; x < cols; x++) {
        final nx = (x + 0.5) / cols;
        final inside = pointInCountry(countryId, nx, ny);
        playableMask[y * cols + x] = inside ? 1 : 0;
        if (inside) count++;
      }
    }
    playableCells = math.max(1, count);
  }

  Offset _findCountrySpawn({double minDist = 200, bool preferCenter = false}) {
    final valid = <Offset>[];
    for (var y = 2; y < rows - 2; y += 2) {
      for (var x = 2; x < cols - 2; x += 2) {
        final idx = y * cols + x;
        if (playableMask[idx] == 1 &&
            playableMask[(y - 2) * cols + x] == 1 &&
            playableMask[(y + 2) * cols + x] == 1 &&
            playableMask[y * cols + (x - 2)] == 1 &&
            playableMask[y * cols + (x + 2)] == 1) {
          valid.add(Offset((x + 0.5) * cellSize, (y + 0.5) * cellSize));
        }
      }
    }
    if (valid.isEmpty) {
      return const Offset(worldW * 0.5, worldH * 0.5);
    }
    if (preferCenter) {
      final center = const Offset(worldW * 0.5, worldH * 0.5);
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
    // Prefer Coral Red (1), Amber (2), Plum (4), Mint (3), Teal (5), Rose (6), Slate (7)
    const order = [1, 2, 4, 3, 5, 6, 7, 0];
    for (final c in order) {
      if (!used.contains(c)) return c;
    }
    return _rng.nextInt(kEmpireColors.length);
  }

  Offset _findSafeSpawn() {
    for (var tries = 0; tries < 30; tries++) {
      final x = (0.12 + _rng.nextDouble() * 0.76) * worldW;
      final y = (0.14 + _rng.nextDouble() * 0.72) * worldH;
      final candidate = Offset(x, y);
      var ok = true;
      for (final e in entities) {
        if (e.alive && (e.pos - candidate).distance < 250) {
          ok = false;
          break;
        }
      }
      if (ok) return candidate;
    }
    return Offset(worldW * 0.5, worldH * 0.5);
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
    final pos = forcedPos ?? _findSafeSpawn();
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
      baseSpeed: isPlayer ? 205 : (168 + _rng.nextDouble() * 14) * activeCountry.rivalSpeedMul,
      personality: _personalities[_rng.nextInt(_personalities.length)],
    );
    entities.add(ent);
    _claimCircle(ent, pos, 3.2);
    return ent;
  }

  int _cellX(double wx) => (wx / cellSize).floor().clamp(0, cols - 1);
  int _cellY(double wy) => (wy / cellSize).floor().clamp(0, rows - 1);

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
        final prev = grid[idx];
        if (prev == ent.id) continue;
        if (prev > 0) {
          cellCounts[prev]--;
          touched.add(prev);
        }
        grid[idx] = ent.id;
        cellCounts[ent.id]++;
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

  double _pctOf(EmpireEntity e) => (cellCounts[e.id] / totalCells) * 100.0;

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
      if (!e.alive || !e.pathDirty) continue;
      e.pathDirty = false;
      if (cellCounts[e.id] <= 0) {
        e.smoothPath = Path();
        e.smoothBounds = Rect.zero;
        continue;
      }
      e.smoothPath = buildSmoothTerritoryPath(
        grid: grid,
        cols: cols,
        rows: rows,
        cellSize: cellSize,
        entityId: e.id,
        smoothIterations: 2,
      );
      e.smoothBounds = e.smoothPath.getBounds();
    }
  }

  // ==================== WATER-TIGHT TRAIL & LOOP CAPTURE ====================
  void _stampTrailLine(EmpireEntity ent, int x0, int y0, int x1, int y1, Set<int> touched) {
    var cx = x0;
    var cy = y0;
    final dx = (x1 - x0).abs();
    final dy = (y1 - y0).abs();
    final sx = x0 < x1 ? 1 : -1;
    final sy = y0 < y1 ? 1 : -1;
    var err = dx - dy;

    void stamp(int x, int y) {
      if (x < 0 || x >= cols || y < 0 || y >= rows) return;
      final idx = y * cols + x;
      final prev = grid[idx];
      if (prev == ent.id) return;
      if (prev > 0) {
        cellCounts[prev]--;
        touched.add(prev);
      }
      grid[idx] = ent.id;
      cellCounts[ent.id]++;
    }

    stamp(cx, cy);
    while (cx != x1 || cy != y1) {
      final e2 = err * 2;
      if (e2 > -dy) {
        err -= dy;
        cx += sx;
        stamp(cx, cy);
      }
      if (e2 < dx) {
        err += dx;
        cy += sy;
        stamp(cx, cy);
      }
    }
  }

  void _completeLoopCapture(EmpireEntity ent) {
    if (ent.trail.length < 2) {
      ent.trail.clear();
      return;
    }
    final touched = <int>{};
    final eid = ent.id;
    final before = cellCounts[eid];

    var px = _cellX(ent.trail.first.dx);
    var py = _cellY(ent.trail.first.dy);
    for (var i = 1; i < ent.trail.length; i++) {
      final nx = _cellX(ent.trail[i].dx);
      final ny = _cellY(ent.trail[i].dy);
      _stampTrailLine(ent, px, py, nx, ny, touched);
      px = nx;
      py = ny;
    }
    _stampTrailLine(ent, px, py, _cellX(ent.pos.dx), _cellY(ent.pos.dy), touched);

    // Connected-component flood fill: fill every pocket except largest exterior region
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

      shockwaves.add(Shockwave(capPos, math.max(75, math.min(260, math.sqrt(gained) * cellSize * 1.15)), ent.color.light));
      _spawnBurst(capPos, ent.color.fill, math.min(24, 6 + gained ~/ 5), 200);

      if (ent == player && phase == MatchPhase.playing) {
        if (ent.combo > runBestCombo) runBestCombo = ent.combo;
        final curQ = profile.questProgress['q_combo'] ?? 0;
        if (ent.combo > curQ) profile.questProgress['q_combo'] = ent.combo;
        final coins = math.max(1, (gained / 10 * ent.combo).round());
        _addCoins(coins);
        if (gained >= 28) shake = math.max(shake, 6.5);
        _hapticLight();
        final pctStr = (gained / totalCells * 100).toStringAsFixed(1);
        popups.add(FloatingPopup(
          capPos,
          '+$pctStr%${ent.combo >= 2 ? ' ×${ent.combo}' : ''}',
          ent.color.fill,
          scale: gained >= 35 ? 1.25 : 1.0,
        ));
      }

      // Enclosed Gold Beacons
      for (var i = beacons.length - 1; i >= 0; i--) {
        final b = beacons[i];
        final bx = _cellX(b.pos.dx);
        final by = _cellY(b.pos.dy);
        if (grid[by * cols + bx] == eid) {
          _claimCircle(ent, b.pos, 3.8);
          ent.energy = 100;
          ent.turboTimer = math.max(ent.turboTimer, 3.5);
          shockwaves.add(Shockwave(b.pos, 180, const Color(0xFFFACC15)));
          _spawnBurst(b.pos, const Color(0xFFFACC15), 26, 280);
          if (ent == player && phase == MatchPhase.playing) {
            _addCoins(40);
            _showBanner('CAPITAL BEACON CAPTURED! +40 🪙', const Color(0xFFEAB308));
            _addFeed('${ent.name} captured a Gold Beacon!', const Color(0xFFEAB308));
            _hapticMedium();
          }
          beacons.removeAt(i);
        }
      }

      // Trapped enemies genuinely enclosed in captured pocket
      for (var i = entities.length - 1; i >= 0; i--) {
        final other = entities[i];
        if (!other.alive || other.id == eid) continue;
        final oc = _compId[_cellY(other.pos.dy) * cols + _cellX(other.pos.dx)];
        if (oc != 0 && oc != largestComp) {
          if (other.shieldTimer > 0) {
            other.shieldTimer = 0;
            shockwaves.add(Shockwave(other.pos, 100, const Color(0xFFF59E0B)));
            _spawnBurst(other.pos, const Color(0xFFF59E0B), 18, 220);
          } else {
            _eliminate(other, ent, 'trapped');
          }
        }
      }
    }
  }

  void _checkContinentBonuses() {
    // Stage-based World Conquest tracks completion in _finishMatch when a country falls.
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
      if (!phase1ClassicOnly) killer.turboTimer = math.max(killer.turboTimer, 2.2);
      _claimCircle(killer, vic.pos, 2.0);
      _addFeed('${killer.name} $verb ${vic.name}', killer.color.fill);
      if (killer == player && phase == MatchPhase.playing) {
        runKills++;
        profile.totalElims++;
        profile.questProgress['m_kills'] = (profile.questProgress['m_kills'] ?? 0) + 1;
        _addCoins(35);
        shake = math.max(shake, 8.0);
        _hapticHeavy();
        _showBanner('ELIMINATED ${vic.name.toUpperCase()}! +35', const Color(0xFFFF5A5F));
        popups.add(FloatingPopup(vic.pos, 'KO! +35', const Color(0xFFFFD13B), scale: 1.3));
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
        _hapticHeavy();
        _finishMatch(true, 'Defeated all rivals in ${activeCountry.name}!');
      }
    }
  }

  void _finishMatch(bool won, String reason, {bool eliminatedEarly = false}) {
    phase = MatchPhase.gameOver;
    runWon = won;
    runReason = reason;

    final country = activeCountry;
    final cont = activeContinent;
    final rank = won ? 1 : math.max(2, getPlayerRank());
    final finalPct = (player != null && !eliminatedEarly) ? _pctOf(player!) : 0.0;
    final payoutCoins = won
        ? country.rewardCoins + runKills * 20
        : (15 + runKills * 10 + (runPeakPct * 0.6).round());
    final payoutXp = won
        ? country.rewardXp + runKills * 10
        : (15 + runKills * 5);

    _addCoins(payoutCoins);
    runXp = payoutXp;
    profile.xp += payoutXp;

    if (won) profile.totalWins++;
    if (runPeakPct > profile.bestPct) profile.bestPct = runPeakPct;
    final prevAreaMission = profile.questProgress['m_area'] ?? 0;
    if (runPeakPct.floor() > prevAreaMission) {
      profile.questProgress['m_area'] = runPeakPct.floor();
    }

    bool countryNewlyConquered = false;
    bool continentJustConquered = false;
    bool worldConquered = false;
    CountryStageDef? nextCountry;
    List<String> unlocked = const [];

    if (won) {
      final res = profile.recordCountryVictory(country);
      countryNewlyConquered = res.countryNewlyConquered;
      continentJustConquered = res.continentJustConquered;
      worldConquered = res.worldConquered;
      nextCountry = res.nextCountry;
      unlocked = res.unlocked;
    } else {
      profile.syncMissionSnapshots();
    }

    lastMatchResult = MatchResult(
      continentId: cont.id,
      continentName: cont.name,
      countryId: country.id,
      countryName: country.name,
      stageNumber: country.stageIndex + 1,
      totalStages: cont.countries.length,
      won: won,
      reason: reason,
      finalPct: eliminatedEarly ? runPeakPct : finalPct,
      peakPct: runPeakPct,
      eliminations: runKills,
      totalRivals: country.rivalCount,
      rank: rank,
      coinsEarned: runCoins,
      xpEarned: runXp,
      countryNewlyConquered: countryNewlyConquered,
      continentJustConquered: continentJustConquered,
      worldConquered: worldConquered,
      nextCountryId: nextCountry?.id,
      nextCountryName: nextCountry?.name,
      unlockedRewards: unlocked,
    );

    profile.save();
    notifyListeners();
  }

  void _addCoins(int amount) {
    runCoins += amount;
    profile.coins += amount;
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

  void _spawnPowerUp() {
    if (powerUps.length >= 6) return;
    final pos = Offset((0.12 + _rng.nextDouble() * 0.76) * worldW, (0.14 + _rng.nextDouble() * 0.72) * worldH);
    const opts = [
      ('turbo', Color(0xFF06B6D4), '⚡'),
      ('shield', Color(0xFFF59E0B), '🛡'),
      ('freeze', Color(0xFF38BDF8), '❄'),
      ('surge', Color(0xFFEAB308), '★'),
    ];
    final pick = opts[_rng.nextInt(opts.length)];
    powerUps.add(PowerUpItem(pick.$1, pick.$2, pick.$3, pos, _rng.nextDouble() * math.pi * 2));
  }

  void _spawnBeacon() {
    if (beacons.length >= 3) return;
    for (var i = 0; i < 16; i++) {
      final pos = Offset((0.16 + _rng.nextDouble() * 0.68) * worldW, (0.18 + _rng.nextDouble() * 0.64) * worldH);
      if (grid[_cellY(pos.dy) * cols + _cellX(pos.dx)] == 0) {
        beacons.add(BeaconItem(pos, _rng.nextDouble() * math.pi * 2));
        return;
      }
    }
  }

  // ==================== ACTIVE ABILITIES ====================
  void triggerEmp() {
    if (phase != MatchPhase.playing || player == null || !player!.alive || player!.cdEmp > 0) return;
    final p = player!;
    p.cdEmp = cdEmpMax;
    shake = math.max(shake, 6.5);
    _hapticMedium();
    shockwaves.add(Shockwave(p.pos, 340, const Color(0xFF38BDF8)));
    _spawnBurst(p.pos, const Color(0xFF7DD3FC), 26, 280);
    var hits = 0;
    for (final o in entities) {
      if (!o.alive || o.id == p.id) continue;
      final d = (o.pos - p.pos).distance;
      if (d < 340) {
        o.freezeTimer = 4.6;
        hits++;
        if (d < 175) {
          final a = math.atan2(o.pos.dy - p.pos.dy, o.pos.dx - p.pos.dx);
          o.angle = a;
          o.pos += Offset(math.cos(a) * 32, math.sin(a) * 32);
        }
      }
    }
    popups.add(FloatingPopup(p.pos + const Offset(0, -24), hits > 0 ? 'FROZE $hits!' : 'EMP PULSE!', const Color(0xFF0284C7), scale: 1.2));
  }

  void triggerShield() {
    if (phase != MatchPhase.playing || player == null || !player!.alive || player!.cdShield > 0) return;
    final p = player!;
    p.cdShield = cdShieldMax;
    p.shieldTimer = 6.0;
    _hapticMedium();
    shockwaves.add(Shockwave(p.pos, 95, const Color(0xFFF59E0B)));
    popups.add(FloatingPopup(p.pos + const Offset(0, -24), 'AEGIS SHIELD!', const Color(0xFFD97706), scale: 1.15));
  }

  void triggerRecall() {
    if (phase != MatchPhase.playing || player == null || !player!.alive || player!.cdRecall > 0) return;
    final p = player!;
    if (grid[_cellY(p.pos.dy) * cols + _cellX(p.pos.dx)] == p.id) {
      popups.add(FloatingPopup(p.pos + const Offset(0, -22), 'AT HOME', const Color(0xFF64748B)));
      return;
    }
    final home = _nearestOwnCell(p);
    if (home == null) return;
    p.cdRecall = cdRecallMax;
    p.recalling = true;
    p.recallTarget = home;
    p.recallTimer = 0.65;
    _hapticMedium();
    shockwaves.add(Shockwave(p.pos, 110, const Color(0xFFA855F7)));
    popups.add(FloatingPopup(p.pos + const Offset(0, -24), 'WARP!', const Color(0xFF7C3AED), scale: 1.2));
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

  // ==================== TICK ====================
  void tick(double rawDt) {
    if (phase == MatchPhase.paused || phase == MatchPhase.gameOver) return;
    final dt = rawDt.clamp(0.001, 0.045);
    time += dt;

    _powerTimer -= dt;
    if (_powerTimer <= 0) {
      _spawnPowerUp();
      _powerTimer = 5.5 + _rng.nextDouble() * 3.5;
    }
    _beaconTimer -= dt;
    if (_beaconTimer <= 0) {
      _spawnBeacon();
      _beaconTimer = 9.0 + _rng.nextDouble() * 4.5;
    }

    _regionCheckTimer -= dt;
    if (_regionCheckTimer <= 0) {
      _regionCheckTimer = 1.2;
      _checkContinentBonuses();
    }

    if (phase == MatchPhase.playing) {
      modeTimeLeft -= dt;
      if (modeTimeLeft <= 0) {
        modeTimeLeft = 0;
        final lb = getLeaderboard();
        final won = lb.isNotEmpty && lb.first == player;
        _finishMatch(won, won ? 'Time up — you held the most of ${activeCountry.name}!' : 'Time up — try again to conquer ${activeCountry.name}!');
        return;
      }
    }

    // Respawn bots ONLY during the live lobby demo (NEVER in Country Stage play!)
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
                forcedPos: _findCountrySpawn(minDist: 200),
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

    // Move entities
    for (final ent in entities) {
      if (!ent.alive) continue;
      if (ent.comboTimer > 0) {
        ent.comboTimer -= dt;
        if (ent.comboTimer <= 0) ent.combo = 1;
      }
      if (ent.turboTimer > 0) ent.turboTimer = math.max(0, ent.turboTimer - dt);
      if (ent.shieldTimer > 0) ent.shieldTimer = math.max(0, ent.shieldTimer - dt);
      if (ent.freezeTimer > 0) ent.freezeTimer = math.max(0, ent.freezeTimer - dt);
      if (ent.cdEmp > 0) ent.cdEmp = math.max(0, ent.cdEmp - dt);
      if (ent.cdShield > 0) ent.cdShield = math.max(0, ent.cdShield - dt);
      if (ent.cdRecall > 0) ent.cdRecall = math.max(0, ent.cdRecall - dt);
      if (ent.squash > 0) ent.squash = math.max(0, ent.squash - dt * 5.0);

      ent.blinkTimer -= dt;
      if (ent.blinkTimer <= 0) {
        ent.blinking = !ent.blinking;
        ent.blinkTimer = ent.blinking ? 0.14 : (2.4 + _rng.nextDouble() * 3.0);
      }

      if (ent.recalling && ent.recallTarget != null) {
        ent.recallTimer -= dt;
        final dVec = ent.recallTarget! - ent.pos;
        final dist = dVec.distance;
        ent.angle = math.atan2(dVec.dy, dVec.dx);
        final step = math.min(dist, 680 * dt);
        ent.pos += Offset(math.cos(ent.angle) * step, math.sin(ent.angle) * step);
        afterimages.add(Afterimage(ent.pos, ent.angle, const Color(0xFFC084FC)));
        if (dist < 16 || ent.recallTimer <= 0) ent.recalling = false;
      } else {
        double desired = ent.angle;
        if (ent.isPlayer && phase == MatchPhase.playing) {
          if (steerAngle != null) desired = steerAngle!;
          if (dashInput && ent.energy > (ent.dashing ? 2 : 14)) {
            ent.dashing = true;
          } else {
            ent.dashing = false;
          }
        } else {
          desired = _updateAI(ent, dt);
        }

        final maxTurn = (ent.dashing ? 8.2 : 6.4) * dt;
        final diff = _normAngle(desired - ent.angle);
        ent.angle += diff.clamp(-maxTurn, maxTurn);

        if (ent.dashing) {
          ent.energy = math.max(0, ent.energy - 38 * dt);
          if (ent.energy <= 0) ent.dashing = false;
        } else {
          ent.energy = math.min(100, ent.energy + 14 * dt);
        }

        var spd = ent.baseSpeed;
        if (ent.dashing) spd *= 1.58;
        if (ent.turboTimer > 0) spd *= 1.32;
        if (ent.freezeTimer > 0) spd *= 0.52;

        final nextX = (ent.pos.dx + math.cos(ent.angle) * spd * dt).clamp(24.0, worldW - 24.0);
        final nextY = (ent.pos.dy + math.sin(ent.angle) * spd * dt).clamp(24.0, worldH - 24.0);
        if (playableMask[_cellY(nextY) * cols + _cellX(nextX)] == 1) {
          ent.pos = Offset(nextX, nextY);
        } else {
          // Slide cleanly along country coastline along X or Y axis
          if (playableMask[_cellY(ent.pos.dy) * cols + _cellX(nextX)] == 1) {
            ent.pos = Offset(nextX, ent.pos.dy);
          } else if (playableMask[_cellY(nextY) * cols + _cellX(ent.pos.dx)] == 1) {
            ent.pos = Offset(ent.pos.dx, nextY);
          } else {
            // Gently nudge inward if pushed right up to shoreline
            ent.angle = math.atan2(worldH / 2 - ent.pos.dy, worldW / 2 - ent.pos.dx);
          }
        }
      }

      if ((ent.dashing || ent.turboTimer > 0) && _rng.nextDouble() < 0.4) {
        afterimages.add(Afterimage(ent.pos, ent.angle, ent.color.light));
      }

      // Power-ups
      for (var i = powerUps.length - 1; i >= 0; i--) {
        final pu = powerUps[i];
        if ((pu.pos - ent.pos).distance < 34) {
          _applyPowerUp(ent, pu);
          powerUps.removeAt(i);
        }
      }

      // Trail logic
      final inOwn = grid[_cellY(ent.pos.dy) * cols + _cellX(ent.pos.dx)] == ent.id;
      if (inOwn) {
        if (ent.trail.isNotEmpty) _completeLoopCapture(ent);
        ent.outsideTime = 0;
      } else {
        ent.outsideTime += dt;
        if (ent.trail.isEmpty) {
          ent.trail.add(ent.pos - Offset(math.cos(ent.angle) * 10, math.sin(ent.angle) * 10));
          ent.trail.add(ent.pos);
        } else if ((ent.pos - ent.trail.last).distance >= 11) {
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

    // Trail cuts & head-on clashes
    for (var i = 0; i < entities.length; i++) {
      final atk = entities[i];
      if (!atk.alive) continue;
      for (var j = 0; j < entities.length; j++) {
        final vic = entities[j];
        if (!vic.alive || vic.id == atk.id || vic.recalling) continue;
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
            if (vic.shieldTimer > 0) {
              vic.shieldTimer = 0;
              final push = math.atan2(atk.pos.dy - vic.pos.dy, atk.pos.dx - vic.pos.dx);
              atk.angle = push;
              atk.pos += Offset(math.cos(push) * 32, math.sin(push) * 32);
              shockwaves.add(Shockwave(vic.pos, 105, const Color(0xFFF59E0B)));
              _spawnBurst(vic.pos, const Color(0xFFF59E0B), 18, 220);
              if (vic == player || atk == player) {
                _hapticMedium();
                _showBanner("${vic.name.toUpperCase()}'S SHIELD BROKE!", const Color(0xFFF59E0B));
              }
            } else {
              _eliminate(vic, atk, 'cut');
            }
            continue;
          }
        }
        if (i < j && (atk.pos - vic.pos).distance < 25) {
          final atkHome = grid[_cellY(atk.pos.dy) * cols + _cellX(atk.pos.dx)] == atk.id;
          final vicHome = grid[_cellY(vic.pos.dy) * cols + _cellX(vic.pos.dx)] == vic.id;
          if (atkHome && !vicHome) {
            _eliminate(vic, atk, 'rammed');
          } else if (vicHome && !atkHome) {
            _eliminate(atk, vic, 'rammed');
          } else if (atk.dashing && !vic.dashing) {
            _eliminate(vic, atk, 'rammed');
          } else if (vic.dashing && !atk.dashing) {
            _eliminate(atk, vic, 'rammed');
          }
        }
      }
    }

    // Country Stage victory: cover >=75% of the country landmass (or defeat all rivals above!)
    if (phase == MatchPhase.playing && player != null && player!.alive) {
      if (_pctOf(player!) >= 75.0) {
        _finishMatch(true, 'Conquered ${activeCountry.name}!');
        return;
      }
    }

    if (phase == MatchPhase.playing && player != null && player!.alive) {
      final p = _pctOf(player!);
      if (p > runPeakPct) runPeakPct = p;
      final qArea = profile.questProgress['m_area'] ?? 0;
      if (p.floor() > qArea) profile.questProgress['m_area'] = p.floor();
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
    for (var i = afterimages.length - 1; i >= 0; i--) {
      afterimages[i].life -= dt;
      if (afterimages[i].life <= 0) afterimages.removeAt(i);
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

    // Camera follow + gentle empire zoom-out
    final focus = (player != null && player!.alive) ? player : entities.where((e) => e.alive).firstOrNull;
    if (focus != null) {
      camPos = Offset.lerp(camPos, focus.pos, (dt * 6.5).clamp(0, 1))!;
      final pct = _pctOf(focus) / 100.0;
      final tZoom = phase == MatchPhase.lobby
          ? 0.54
          : (0.94 - pct * 0.72 - (focus.dashing ? 0.05 : 0)).clamp(0.56, 0.96);
      camZoom += (tZoom - camZoom) * (dt * 3.0).clamp(0, 1);
    }

    _uiEmitTimer += dt;
    if (_uiEmitTimer >= 0.09) {
      _uiEmitTimer = 0;
      if (phase == MatchPhase.playing) notifyListeners();
    }
  }

  void _applyPowerUp(EmpireEntity ent, PowerUpItem pu) {
    shockwaves.add(Shockwave(pu.pos, pu.kind == 'freeze' ? 300 : 105, pu.color));
    _spawnBurst(pu.pos, pu.color, 18, 220);
    if (pu.kind == 'turbo') {
      ent.turboTimer = 5.5;
      ent.energy = 100;
      if (ent == player) popups.add(FloatingPopup(pu.pos, 'TURBO!', pu.color, scale: 1.2));
    } else if (pu.kind == 'shield') {
      ent.shieldTimer = 12.0;
      if (ent == player) popups.add(FloatingPopup(pu.pos, 'SHIELD!', pu.color, scale: 1.2));
    } else if (pu.kind == 'freeze') {
      for (final o in entities) {
        if (o.alive && o.id != ent.id && (o.pos - ent.pos).distance < 360) o.freezeTimer = 4.5;
      }
      if (ent == player) popups.add(FloatingPopup(pu.pos, 'FREEZE!', pu.color, scale: 1.25));
    } else {
      _claimCircle(ent, pu.pos, 3.6);
      ent.energy = 100;
      if (ent == player && phase == MatchPhase.playing) {
        _addCoins(25);
        popups.add(FloatingPopup(pu.pos, 'SURGE +25🪙', pu.color, scale: 1.25));
      }
    }
    _hapticLight();
  }

  double _updateAI(EmpireEntity ent, double dt) {
    final inOwn = grid[_cellY(ent.pos.dy) * cols + _cellX(ent.pos.dx)] == ent.id;
    ent.aiTimer -= dt;
    ent.dashing = false;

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
      final maxOut = ent.personality == 'expander' ? 4.1 : ent.personality == 'defender' ? 2.3 : 3.0;
      if (threat < 195 || ent.outsideTime > maxOut) {
        ent.aiState = 'return';
        if (threat < 165 && ent.energy > 32) ent.dashing = true;
      }
    }

    if (ent.personality == 'hunter' || ent.personality == 'opportunist') {
      Offset? target;
      var best = ent.personality == 'hunter' ? 290.0 : 190.0;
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
      if (target != null && ent.trail.length < 16) {
        ent.aiState = 'hunt';
        ent.aiTargetAngle = math.atan2(target.dy - ent.pos.dy, target.dx - ent.pos.dx);
        if (best < 150 && ent.energy > 40) ent.dashing = true;
        return ent.aiTargetAngle;
      }
    }

    if (inOwn) {
      if (ent.aiState == 'return' || ent.aiState == 'hunt') {
        ent.aiState = 'roam';
        ent.aiTimer = 0.6 + _rng.nextDouble() * 0.9;
      }
      if (ent.aiTimer <= 0) {
        ent.aiTargetAngle = math.atan2(worldH / 2 - ent.pos.dy, worldW / 2 - ent.pos.dx) + (_rng.nextDouble() - 0.5) * 2.5;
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
    if (ent.aiCurvePhase > 2.2) ent.aiState = 'return';
    return ent.aiTargetAngle;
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
