import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/services.dart' show rootBundle;

/// Authoritative record for one of the 7 real-world continents.
/// Antarctica has `isConquestContinent == false` (no sovereign countries).
class ContinentRecord {
  final String id;
  final String name;
  final int order;
  final double unlockThresholdPct;
  final bool isConquestContinent;
  final int countryCount;
  final double totalAreaKm2;
  final int bonusCoins;
  final int bonusXp;
  final String rewardLabel;
  final String rewardType; // skin | trail | none
  final String? rewardId;

  const ContinentRecord({
    required this.id,
    required this.name,
    required this.order,
    required this.unlockThresholdPct,
    required this.isConquestContinent,
    required this.countryCount,
    required this.totalAreaKm2,
    required this.bonusCoins,
    required this.bonusXp,
    required this.rewardLabel,
    required this.rewardType,
    this.rewardId,
  });

  factory ContinentRecord.fromJson(Map<String, dynamic> j) => ContinentRecord(
    id: j['id'] as String,
    name: j['name'] as String,
    order: (j['order'] as num).toInt(),
    unlockThresholdPct: (j['unlockThresholdPct'] as num).toDouble(),
    isConquestContinent: j['isConquestContinent'] as bool? ?? true,
    countryCount: (j['countryCount'] as num).toInt(),
    totalAreaKm2: (j['totalAreaKm2'] as num).toDouble(),
    bonusCoins: (j['bonusCoins'] as num).toInt(),
    bonusXp: (j['bonusXp'] as num).toInt(),
    rewardLabel: (j['rewardLabel'] as String?) ?? '',
    rewardType: (j['rewardType'] as String?) ?? 'none',
    rewardId: j['rewardId'] as String?,
  );
}

/// Authoritative record for a real sovereign country derived from Natural Earth 50m.
class CountryRecord {
  final String id; // Stable key (lowercased ADM0_A3, e.g. 'usa', 'ind', 'sgp')
  final String code; // ADM0_A3
  final String iso2; // ISO 3166-1 alpha-2
  final String name;
  final String continentId;
  final double areaKm2;
  final String sizeClass; // small | medium | large | very_large | massive
  final bool isSmall;
  final bool isIsland;
  final int botCount;
  final double botSpeedMul;
  final int rewardCoins;
  final int rewardXp;
  final double cx; // Normalized 0..1 Robinson world coordinate
  final double cy;
  final List<List<int>> rings; // Shared arc indices (~idx means reversed)
  final List<String> neighbors; // Actual land + documented maritime neighbors

  const CountryRecord({
    required this.id,
    required this.code,
    required this.iso2,
    required this.name,
    required this.continentId,
    required this.areaKm2,
    required this.sizeClass,
    required this.isSmall,
    required this.isIsland,
    required this.botCount,
    required this.botSpeedMul,
    required this.rewardCoins,
    required this.rewardXp,
    required this.cx,
    required this.cy,
    required this.rings,
    required this.neighbors,
  });

  factory CountryRecord.fromJson(Map<String, dynamic> j) => CountryRecord(
    id: j['id'] as String,
    code: j['code'] as String,
    iso2: (j['iso2'] as String?) ?? '',
    name: j['name'] as String,
    continentId: j['continentId'] as String,
    areaKm2: (j['areaKm2'] as num).toDouble(),
    sizeClass: (j['sizeClass'] as String?) ?? 'medium',
    isSmall: j['isSmall'] as bool? ?? false,
    isIsland: j['isIsland'] as bool? ?? false,
    botCount: (j['botCount'] as num).toInt(),
    botSpeedMul: (j['botSpeedMul'] as num).toDouble(),
    rewardCoins: (j['rewardCoins'] as num).toInt(),
    rewardXp: (j['rewardXp'] as num).toInt(),
    cx: (j['cx'] as num).toDouble() / 10000.0,
    cy: (j['cy'] as num).toDouble() / 10000.0,
    rings: (j['rings'] as List)
        .map((r) => (r as List).map((a) => (a as num).toInt()).toList())
        .toList(),
    neighbors: (j['neighbors'] as List).map((n) => n as String).toList(),
  );

  /// Generates Unicode regional-indicator flag emoji directly from ISO-A2 code.
  String get flagEmoji {
    if (iso2.length != 2) return '🏳️';
    final upper = iso2.toUpperCase();
    final a = upper.codeUnitAt(0);
    final b = upper.codeUnitAt(1);
    if (a < 65 || a > 90 || b < 65 || b > 90) return '🏳️';
    return String.fromCharCode(0x1F1E6 + (a - 65)) +
        String.fromCharCode(0x1F1E6 + (b - 65));
  }

  String get difficultyLabel => switch (sizeClass) {
    'small' => 'Easy',
    'medium' => 'Easy–Med',
    'large' => 'Medium',
    'very_large' => 'Hard',
    _ => 'Master',
  };

  String get biomeId => switch (continentId) {
    'africa' => (areaKm2 > 600000) ? 'desert' : 'meadow',
    'europe' => (cy < 0.25) ? 'snow' : 'forest',
    'north_america' => (cy < 0.26) ? 'snow' : (isIsland ? 'coast' : 'forest'),
    'south_america' => (cy > 0.68) ? 'snow' : 'forest',
    'oceania' => (id == 'aus') ? 'desert' : 'coast',
    _ => (cy < 0.28) ? 'snow' : (isIsland ? 'coast' : 'meadow'),
  };
}

/// Normalized local-projection gameplay geometry for one country.
/// Derived directly from the SAME authoritative shared-arc dataset as the world map!
class CountryLocalGeometry {
  final String countryId;
  final List<List<Offset>> rings; // Normalized inside [0.10..0.90] preserving aspect ratio
  final Path path;
  final Rect bounds;

  CountryLocalGeometry({
    required this.countryId,
    required this.rings,
    required this.path,
    required this.bounds,
  });

  /// Returns true if normalized coordinate (nx, ny) in [0..1] lies inside any component ring.
  bool containsNormalized(double nx, double ny) {
    for (final ring in rings) {
      if (_pointInRing(ring, nx, ny)) return true;
    }
    return false;
  }

  static bool _pointInRing(List<Offset> ring, double x, double y) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final xi = ring[i].dx;
      final yi = ring[i].dy;
      final xj = ring[j].dx;
      final yj = ring[j].dy;
      final intersect = ((yi > y) != (yj > y)) &&
          (x < (xj - xi) * (y - yi) / ((yj - yi) == 0 ? 1e-9 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }
}

/// Single authoritative real-world geography database backed by Natural Earth 50m.
class WorldDatabase {
  static const String assetPath = 'assets/data/world_geo.json';

  final String source;
  final String projection;
  final String countryStandard;
  final List<ContinentRecord> continents;
  final List<CountryRecord> countries;
  final List<List<Offset>> antarcticaWorldRings;
  final List<List<Offset>> _arcsWorld; // Normalized 0..1 Robinson
  final List<List<Offset>> _arcsLatLon; // Raw degrees (lon, lat)

  late final Map<String, ContinentRecord> _continentById;
  late final Map<String, CountryRecord> _countryById;
  late final Map<String, List<CountryRecord>> _countriesByContinent;
  final Map<String, List<List<Offset>>> _worldRingsCache = {};
  final Map<String, CountryLocalGeometry> _localGeomCache = {};

  WorldDatabase({
    required this.source,
    required this.projection,
    required this.countryStandard,
    required this.continents,
    required this.countries,
    required this.antarcticaWorldRings,
    required this._arcsWorld,
    required this._arcsLatLon,
  }) {
    _continentById = {for (final c in continents) c.id: c};
    _countryById = {for (final c in countries) c.id: c};
    _countriesByContinent = {};
    for (final c in continents) {
      _countriesByContinent[c.id] = [];
    }
    for (final c in countries) {
      _countriesByContinent.putIfAbsent(c.continentId, () => []).add(c);
    }
  }

  static WorldDatabase? _instance;
  static WorldDatabase? get maybeInstance => _instance;
  static bool get isLoaded => _instance != null;

  static Future<WorldDatabase> loadFromAssets() async {
    if (_instance != null) return _instance!;
    final raw = await rootBundle.loadString(assetPath);
    _instance = WorldDatabase.fromJsonString(raw);
    return _instance!;
  }

  static void setInstanceForTest(WorldDatabase db) {
    _instance = db;
  }

  factory WorldDatabase.fromJsonString(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final continents = (j['continents'] as List)
        .map((e) => ContinentRecord.fromJson(e as Map<String, dynamic>))
        .toList();
    final countries = (j['countries'] as List)
        .map((e) => CountryRecord.fromJson(e as Map<String, dynamic>))
        .toList();
    final arcsW = (j['arcsWorld'] as List)
        .map((arc) => (arc as List)
            .map((p) => Offset((p[0] as num).toDouble() / 10000.0, (p[1] as num).toDouble() / 10000.0))
            .toList())
        .toList();
    final arcsLL = (j['arcsLatLon'] as List)
        .map((arc) => (arc as List)
            .map((p) => Offset((p[0] as num).toDouble() / 10000.0, (p[1] as num).toDouble() / 10000.0))
            .toList())
        .toList();
    final ant = ((j['antarcticaRings'] as List?) ?? const [])
        .map((r) => (r as List)
            .map((p) => Offset((p[0] as num).toDouble() / 10000.0, (p[1] as num).toDouble() / 10000.0))
            .toList())
        .toList();

    return WorldDatabase(
      source: (j['source'] as String?) ?? 'Natural Earth 50m',
      projection: (j['projection'] as String?) ?? 'Robinson',
      countryStandard: (j['countryStandard'] as String?) ?? 'UN + Observers',
      continents: continents,
      countries: countries,
      antarcticaWorldRings: ant,
      arcsWorld: arcsW,
      arcsLatLon: arcsLL,
    );
  }

  List<ContinentRecord> get conquestContinents =>
      continents.where((c) => c.isConquestContinent).toList()
        ..sort((a, b) => a.order.compareTo(b.order));

  ContinentRecord? continentById(String id) => _continentById[id];
  CountryRecord? countryById(String id) => _countryById[id];
  List<CountryRecord> countriesInContinent(String continentId) =>
      _countriesByContinent[continentId] ?? const [];

  int get totalArcCount => _arcsWorld.length;

  /// Resolves a country's normalized Robinson world-map rings from shared arcs.
  List<List<Offset>> getWorldRings(String countryId) {
    return _worldRingsCache.putIfAbsent(countryId, () {
      final c = _countryById[countryId];
      if (c == null) return const [];
      return _decodeRings(c.rings, _arcsWorld);
    });
  }

  /// Builds world-space canvas Path scaled to `size`.
  Path buildWorldPath(String countryId, Size size) {
    final rings = getWorldRings(countryId);
    final path = Path();
    for (final ring in rings) {
      if (ring.length < 3) continue;
      path.moveTo(ring.first.dx * size.width, ring.first.dy * size.height);
      for (var i = 1; i < ring.length; i++) {
        path.lineTo(ring[i].dx * size.width, ring[i].dy * size.height);
      }
      path.close();
    }
    return path;
  }

  /// Builds Antarctica visual Path (non-conquest 7th continent).
  Path buildAntarcticaPath(Size size) {
    final path = Path();
    for (final ring in antarcticaWorldRings) {
      if (ring.length < 3) continue;
      path.moveTo(ring.first.dx * size.width, ring.first.dy * size.height);
      for (var i = 1; i < ring.length; i++) {
        path.lineTo(ring[i].dx * size.width, ring[i].dy * size.height);
      }
      path.close();
    }
    return path;
  }

  /// Derives normalized local-projection gameplay geometry for a country:
  /// - Unwraps longitudes across the ±180° antimeridian (Russia, NZ, Fiji)
  /// - Keeps nearby islands/archipelagos while trimming trans-oceanic exclaves
  ///   (e.g., French Guiana from Metropolitan France) so gameplay stays crisp
  /// - Uses cos(centerLat) aspect correction so shapes stay geographically true!
  CountryLocalGeometry getLocalGeometry(String countryId) {
    return _localGeomCache.putIfAbsent(countryId, () {
      final c = _countryById[countryId];
      if (c == null) {
        final fallback = [
          const Offset(0.2, 0.2),
          const Offset(0.8, 0.2),
          const Offset(0.8, 0.8),
          const Offset(0.2, 0.8),
        ];
        final p = Path()..addPolygon(fallback, true);
        return CountryLocalGeometry(
          countryId: countryId,
          rings: [fallback],
          path: p,
          bounds: const Rect.fromLTWH(0.2, 0.2, 0.6, 0.6),
        );
      }

      final rawRings = _decodeRings(c.rings, _arcsLatLon);
      if (rawRings.isEmpty) {
        final fallback = [
          const Offset(0.2, 0.2),
          const Offset(0.8, 0.2),
          const Offset(0.8, 0.8),
          const Offset(0.2, 0.8),
        ];
        return CountryLocalGeometry(
          countryId: countryId,
          rings: [fallback],
          path: Path()..addPolygon(fallback, true),
          bounds: const Rect.fromLTWH(0.2, 0.2, 0.6, 0.6),
        );
      }

      // Compute primary ring center for antimeridian unwrap + exclave filtering
      final primary = rawRings.first;
      final refLon = primary.first.dx;
      List<Offset> unwrap(List<Offset> ring) => ring.map((pt) {
        var lon = pt.dx;
        while (lon - refLon > 180) {
          lon -= 360;
        }
        while (lon - refLon < -180) {
          lon += 360;
        }
        return Offset(lon, pt.dy);
      }).toList();

      final primaryU = unwrap(primary);
      final pCx = primaryU.fold<double>(0, (s, p) => s + p.dx) / primaryU.length;
      final pCy = primaryU.fold<double>(0, (s, p) => s + p.dy) / primaryU.length;

      // Keep components within reasonable regional distance of the main landmass
      // (preserves Corsica with France, Hawaii/Alaska proximity? exclude distant >40° exclaves
      // like French Guiana from France while preserving multi-island archipelagos like JPN/IDN/PHL/NZL/FJI!)
      final maxDelta = (c.id == 'rus' || c.id == 'can') ? 100.0 : (c.id == 'idn' ? 40.0 : 28.0);
      final kept = <List<Offset>>[primaryU];
      for (var i = 1; i < rawRings.length; i++) {
        final rU = unwrap(rawRings[i]);
        final rCx = rU.fold<double>(0, (s, p) => s + p.dx) / rU.length;
        final rCy = rU.fold<double>(0, (s, p) => s + p.dy) / rU.length;
        if ((rCx - pCx).abs() <= maxDelta && (rCy - pCy).abs() <= maxDelta) {
          kept.add(rU);
        }
      }

      // Local equirectangular projection with cos(lat) horizontal correction
      final cosLat = math.cos(pCy * math.pi / 180.0).abs().clamp(0.28, 1.0);
      double minX = double.infinity, maxX = -double.infinity;
      double minY = double.infinity, maxY = -double.infinity;
      final projRings = kept.map((r) => r.map((pt) {
        final x = (pt.dx - pCx) * cosLat;
        final y = -(pt.dy - pCy); // flip latitude to screen Y-down
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        return Offset(x, y);
      }).toList()).toList();

      final spanX = math.max(1e-6, maxX - minX);
      final spanY = math.max(1e-6, maxY - minY);
      // Fit cleanly inside [0.10..0.90] x [0.10..0.90] preserving real aspect ratio
      const targetW = 0.80;
      const targetH = 0.78;
      final scale = math.min(targetW / spanX, targetH / spanY);
      final offX = 0.5 - ((minX + maxX) * 0.5) * scale;
      final offY = 0.5 - ((minY + maxY) * 0.5) * scale;

      final normRings = projRings
          .map((r) => r.map((pt) => Offset(pt.dx * scale + offX, pt.dy * scale + offY)).toList())
          .toList();

      final path = Path();
      for (final r in normRings) {
        if (r.length < 3) continue;
        path.moveTo(r.first.dx, r.first.dy);
        for (var i = 1; i < r.length; i++) {
          path.lineTo(r[i].dx, r[i].dy);
        }
        path.close();
      }
      return CountryLocalGeometry(
        countryId: countryId,
        rings: normRings,
        path: path,
        bounds: path.getBounds(),
      );
    });
  }

  /// Builds scaled gameplay Path inside `arenaSize`.
  Path buildLocalArenaPath(String countryId, Size arenaSize) {
    final g = getLocalGeometry(countryId);
    final path = Path();
    for (final ring in g.rings) {
      if (ring.length < 3) continue;
      path.moveTo(ring.first.dx * arenaSize.width, ring.first.dy * arenaSize.height);
      for (var i = 1; i < ring.length; i++) {
        path.lineTo(ring[i].dx * arenaSize.width, ring[i].dy * arenaSize.height);
      }
      path.close();
    }
    return path;
  }

  /// Hit-test a normalized Robinson coordinate (nx, ny) against unlocked/all countries.
  /// Checks smaller countries first so microstates tucked inside larger countries stay tappable!
  CountryRecord? hitTestWorld(double nx, double ny, {String? preferContinentId}) {
    final candidates = countries.toList()
      ..sort((a, b) => a.areaKm2.compareTo(b.areaKm2));
    for (final c in candidates) {
      if (preferContinentId != null && c.continentId != preferContinentId) continue;
      if ((nx - c.cx).abs() > 0.25 || (ny - c.cy).abs() > 0.25) continue;
      final rings = getWorldRings(c.id);
      for (final ring in rings) {
        if (CountryLocalGeometry._pointInRing(ring, nx, ny)) return c;
      }
    }
    return null;
  }

  /// Search helper for small countries and global discovery.
  List<CountryRecord> searchCountries(String query, {String? continentId}) {
    final q = query.trim().toLowerCase();
    return countries.where((c) {
      if (continentId != null && c.continentId != continentId) return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.code.toLowerCase().contains(q) ||
          c.iso2.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  List<List<Offset>> _decodeRings(List<List<int>> encodedRings, List<List<Offset>> arcs) {
    final out = <List<Offset>>[];
    for (final arcIds in encodedRings) {
      final pts = <Offset>[];
      for (final aid in arcIds) {
        final raw = aid >= 0 ? arcs[aid] : arcs[~aid].reversed.toList();
        if (pts.isEmpty) {
          pts.addAll(raw);
        } else {
          // Skip duplicate junction vertex between consecutive arcs
          pts.addAll(raw.skip(1));
        }
      }
      if (pts.length >= 4) out.add(pts);
    }
    return out;
  }
}
