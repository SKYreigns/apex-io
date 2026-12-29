import 'dart:math' as math;
import 'dart:typed_data';
import 'ownership_mask.dart';
import 'world_database.dart';

/// Visual ownership state of a country on the global world map.
enum GlobalCountryState { locked, available, selected, partial, conquered }

/// Record returned when committing a match result to persistent world conquest.
/// Guaranteed idempotent per `txId` — re-submitting the same `txId` grants zero duplicate rewards!
class MatchCommitOutcome {
  final String txId;
  final bool alreadyApplied;
  final String countryId;
  final String countryName;
  final String continentId;
  final String continentName;
  final double prevCountryPct;
  final double newCapturePct;
  final double repeatCapturePct;
  final double totalPermanentPct;
  final int repeatCaptureCoins;
  final int completionBonusCoins;
  final int completionBonusXp;
  final int continentBonusCoins;
  final int continentBonusXp;
  final bool countryNewlyConquered;
  final List<String> newlyUnlockedContinents;
  final List<CountryRecord> nextRecommendations;
  final List<String> unlockedRewardLabels;

  const MatchCommitOutcome({
    required this.txId,
    required this.alreadyApplied,
    required this.countryId,
    required this.countryName,
    required this.continentId,
    required this.continentName,
    required this.prevCountryPct,
    required this.newCapturePct,
    required this.repeatCapturePct,
    required this.totalPermanentPct,
    required this.repeatCaptureCoins,
    required this.completionBonusCoins,
    required this.completionBonusXp,
    required this.continentBonusCoins,
    required this.continentBonusXp,
    required this.countryNewlyConquered,
    required this.newlyUnlockedContinents,
    required this.nextRecommendations,
    required this.unlockedRewardLabels,
  });

  int get totalCoinsAwarded => repeatCaptureCoins + completionBonusCoins + continentBonusCoins;
  int get totalXpAwarded => completionBonusXp + continentBonusXp;
}

/// Manages currency conversion rules and anti-duplication transaction history.
/// Rule:
/// - Genuinely NEW permanent capture -> 0 coins (advances permanent country ownership)
/// - Repeated capture of already-owned territory -> converted to Coins
/// - 100% country completion -> one-time completion reward
class CurrencyManager {
  static const double repeatCoinsPerPercent = 2.0;
  final Set<String> appliedTxIds = {};

  bool hasApplied(String txId) => appliedTxIds.contains(txId);

  void markApplied(String txId) {
    appliedTxIds.add(txId);
    // Keep last 500 transaction IDs bounded in save storage
    if (appliedTxIds.length > 500) {
      appliedTxIds.remove(appliedTxIds.first);
    }
  }

  /// Calculates coins earned strictly from REPEATEDLY captured territory.
  int calculateRepeatCaptureCoins(double repeatPct) {
    if (repeatPct <= 0.05) return 0;
    return math.max(1, (repeatPct * repeatCoinsPerPercent).round());
  }

  Map<String, dynamic> toJson() => {
    'appliedTxIds': appliedTxIds.toList(),
  };

  void loadJson(Map<String, dynamic>? j) {
    appliedTxIds.clear();
    if (j == null) return;
    if (j['appliedTxIds'] is List) {
      appliedTxIds.addAll((j['appliedTxIds'] as List).map((e) => e.toString()));
    }
  }
}

/// Data-driven continent unlocking & real geographical adjacency recommendations.
/// Sequence: North America (start) -> South America -> Europe -> Africa -> Asia -> Oceania.
/// Antarctica is stored separately as a non-conquest landmark.
class ProgressionManager {
  final WorldDatabase db;
  final Map<String, double> continentThresholdOverrides;
  final double defaultUnlockThresholdPct;

  ProgressionManager(
    this.db, {
    this.defaultUnlockThresholdPct = 75.0,
    this.continentThresholdOverrides = const {},
  });

  double thresholdForContinent(String continentId) {
    final over = continentThresholdOverrides[continentId];
    if (over != null) return over;
    final rec = db.continentById(continentId);
    return rec?.unlockThresholdPct ?? defaultUnlockThresholdPct;
  }

  /// Land-area weighted completion percentage for a continent:
  ///   C_continent = (Permanently conquered eligible land area / Total eligible land area) * 100
  double continentCompletionPct(
    String continentId,
    double Function(String countryId) permanentCountryPct,
  ) {
    final countries = db.countriesInContinent(continentId);
    if (countries.isEmpty) return 0.0;
    double totalArea = 0.0;
    double conqueredArea = 0.0;
    for (final c in countries) {
      totalArea += c.areaKm2;
      final pct = permanentCountryPct(c.id).clamp(0.0, 100.0);
      conqueredArea += c.areaKm2 * (pct / 100.0);
    }
    if (totalArea <= 0) return 0.0;
    return (conqueredArea / totalArea * 100.0).clamp(0.0, 100.0);
  }

  /// Evaluates which continents are unlocked under the configurable 75% sequence rule.
  /// North America is ALWAYS unlocked as the starting continent.
  Set<String> computeUnlockedContinents(
    double Function(String countryId) permanentCountryPct,
  ) {
    final ordered = db.conquestContinents;
    final unlocked = <String>{};
    if (ordered.isEmpty) return unlocked;

    // Starting continent: North America
    unlocked.add(ordered.first.id);
    for (var i = 0; i < ordered.length - 1; i++) {
      final cur = ordered[i];
      final next = ordered[i + 1];
      if (!unlocked.contains(cur.id)) break;
      final pct = continentCompletionPct(cur.id, permanentCountryPct);
      if (pct >= thresholdForContinent(cur.id)) {
        unlocked.add(next.id);
      } else {
        break;
      }
    }
    return unlocked;
  }

  /// Recommends up to `limit` (default 3) actual geographically adjacent countries
  /// that are unlocked and NOT yet 100% permanently conquered.
  List<CountryRecord> recommendNextCountries(
    String fromCountryId, {
    required Set<String> unlockedContinents,
    required Set<String> conqueredCountries,
    int limit = 3,
  }) {
    final origin = db.countryById(fromCountryId);
    if (origin == null) return const [];

    final direct = <CountryRecord>[];
    for (final nid in origin.neighbors) {
      final n = db.countryById(nid);
      if (n == null) continue;
      if (conqueredCountries.contains(n.id)) continue;
      if (!unlockedContinents.contains(n.continentId)) continue;
      direct.add(n);
    }

    // Score: prefer same continent, moderate manageable size, well-connected hub
    int score(CountryRecord c) {
      var s = 0;
      if (c.continentId == origin.continentId) s += 100;
      s += switch (c.sizeClass) {
        'small' => 30,
        'medium' => 35,
        'large' => 28,
        'very_large' => 20,
        _ => 12,
      };
      s += math.min(20, c.neighbors.length * 2);
      return s;
    }

    direct.sort((a, b) {
      final cmp = score(b).compareTo(score(a));
      if (cmp != 0) return cmp;
      return a.name.compareTo(b.name);
    });

    if (direct.length >= limit) {
      return direct.take(limit).toList();
    }

    // If a country has fewer than `limit` eligible direct neighbors (e.g. island or edge),
    // return the exact valid direct neighbors without inventing fake cross-ocean links!
    return direct;
  }
}

/// Authoritative persistent state manager for real-world country ownership,
/// match commit transactions, continent progress, and unlocks.
class ConquestManager {
  final WorldDatabase db;
  final CurrencyManager currency = CurrencyManager();
  late final ProgressionManager progression;

  final Map<String, CountryOwnershipMask> _masks = {};
  final Set<String> conqueredCountries = {};
  final Set<String> rewardedContinents = {};

  String selectedContinentId = 'north_america';
  String selectedCountryId = 'usa';
  String? lastCompletedCountryId;
  int _txCounter = 0;

  ConquestManager(this.db, {double unlockThresholdPct = 75.0}) {
    progression = ProgressionManager(db, defaultUnlockThresholdPct: unlockThresholdPct);
  }

  /// Generates a unique deterministic transaction ID per finished match attempt.
  String createMatchTxId(String countryId, {DateTime? now}) {
    _txCounter++;
    final ts = (now ?? DateTime.now()).microsecondsSinceEpoch;
    return 'tx_${countryId}_${ts}_$_txCounter';
  }

  CountryOwnershipMask getOrCreateMask(String countryId) {
    return _masks.putIfAbsent(countryId, () {
      final playable = _rasterizeCountryPlayable(countryId);
      var count = 0;
      for (final b in playable) {
        if (b != 0) count++;
      }
      return CountryOwnershipMask(totalPlayableCells: math.max(1, count));
    });
  }

  Uint8List _rasterizeCountryPlayable(String countryId) {
    final g = db.getLocalGeometry(countryId);
    return CountryOwnershipMask.rasterizePlayable(g.containsNormalized);
  }

  double countryPermanentPct(String countryId) {
    if (conqueredCountries.contains(countryId)) return 100.0;
    final m = _masks[countryId];
    if (m == null) return 0.0;
    return m.permanentPct;
  }

  Set<String> get unlockedContinents =>
      progression.computeUnlockedContinents(countryPermanentPct);

  bool isContinentUnlocked(String continentId) => unlockedContinents.contains(continentId);

  bool isCountryUnlocked(String countryId) {
    final c = db.countryById(countryId);
    if (c == null) return false;
    return isContinentUnlocked(c.continentId);
  }

  double continentCompletionPct(String continentId) =>
      progression.continentCompletionPct(continentId, countryPermanentPct);

  int conqueredCountInContinent(String continentId) => db
      .countriesInContinent(continentId)
      .where((c) => conqueredCountries.contains(c.id))
      .length;

  double get globalCompletionPct {
    final conts = db.conquestContinents;
    double total = 0;
    double owned = 0;
    for (final cont in conts) {
      for (final c in db.countriesInContinent(cont.id)) {
        total += c.areaKm2;
        owned += c.areaKm2 * (countryPermanentPct(c.id) / 100.0);
      }
    }
    if (total <= 0) return 0;
    return (owned / total * 100.0).clamp(0.0, 100.0);
  }

  GlobalCountryState getCountryState(String countryId) {
    if (!isCountryUnlocked(countryId)) return GlobalCountryState.locked;
    if (conqueredCountries.contains(countryId)) return GlobalCountryState.conquered;
    if (selectedCountryId == countryId) return GlobalCountryState.selected;
    if (countryPermanentPct(countryId) > 0.01) return GlobalCountryState.partial;
    return GlobalCountryState.available;
  }

  List<CountryRecord> recommendNextFrom(String countryId, {int limit = 3}) {
    return progression.recommendNextCountries(
      countryId,
      unlockedContinents: unlockedContinents,
      conqueredCountries: conqueredCountries,
      limit: limit,
    );
  }

  /// Commits captured cells from a finished match into persistent country ownership.
  /// - Idempotent per `txId` (safe against re-entering Victory screen or app restart!).
  /// - Never loses previously owned territory on death or early exit.
  /// - Converts ONLY repeatedly captured territory into coins.
  /// - Awards completion reward ONCE when crossing 100%.
  MatchCommitOutcome commitMatchResult({
    required String txId,
    required String countryId,
    required Uint8List playableBits,
    required Uint8List capturedBits,
  }) {
    final country = db.countryById(countryId)!;
    final cont = db.continentById(country.continentId)!;

    if (currency.hasApplied(txId)) {
      return MatchCommitOutcome(
        txId: txId,
        alreadyApplied: true,
        countryId: country.id,
        countryName: country.name,
        continentId: cont.id,
        continentName: cont.name,
        prevCountryPct: countryPermanentPct(country.id),
        newCapturePct: 0,
        repeatCapturePct: 0,
        totalPermanentPct: countryPermanentPct(country.id),
        repeatCaptureCoins: 0,
        completionBonusCoins: 0,
        completionBonusXp: 0,
        continentBonusCoins: 0,
        continentBonusXp: 0,
        countryNewlyConquered: false,
        newlyUnlockedContinents: const [],
        nextRecommendations: recommendNextFrom(country.id),
        unlockedRewardLabels: const [],
      );
    }

    final beforeUnlocked = unlockedContinents;
    final mask = getOrCreateMask(country.id);
    final merge = mask.mergeMatchCapture(
      playableBits: playableBits,
      capturedBits: capturedBits,
    );

    final repeatCoins = currency.calculateRepeatCaptureCoins(merge.repeatPct);
    int completionCoins = 0;
    int completionXp = 0;
    bool newlyConquered = false;
    final rewardLabels = <String>[];

    // Consider >= 99.0% as full completion so tiny coastline corners never frustrate players!
    final nowComplete = merge.totalPermanentPct >= 99.0;
    if (nowComplete && conqueredCountries.add(country.id)) {
      newlyConquered = true;
      mask.markAllPlayableOwned(playableBits);
      completionCoins = country.rewardCoins;
      completionXp = country.rewardXp;
      lastCompletedCountryId = country.id;
      rewardLabels.add('${country.name} Conquered!');
    }

    final afterUnlocked = unlockedContinents;
    final newlyUnlockedConts = afterUnlocked.difference(beforeUnlocked).toList();
    int contCoins = 0;
    int contXp = 0;
    if (newlyUnlockedConts.isNotEmpty && rewardedContinents.add(cont.id)) {
      contCoins = cont.bonusCoins;
      contXp = cont.bonusXp;
      final nextName = db.continentById(newlyUnlockedConts.first)?.name ?? newlyUnlockedConts.first;
      rewardLabels.add('Unlocked $nextName!');
      if (cont.rewardLabel.isNotEmpty) {
        rewardLabels.add(cont.rewardLabel);
      }
    }

    currency.markApplied(txId);

    return MatchCommitOutcome(
      txId: txId,
      alreadyApplied: false,
      countryId: country.id,
      countryName: country.name,
      continentId: cont.id,
      continentName: cont.name,
      prevCountryPct: merge.prevPct,
      newCapturePct: merge.newPct,
      repeatCapturePct: merge.repeatPct,
      totalPermanentPct: nowComplete ? 100.0 : merge.totalPermanentPct,
      repeatCaptureCoins: repeatCoins,
      completionBonusCoins: completionCoins,
      completionBonusXp: completionXp,
      continentBonusCoins: contCoins,
      continentBonusXp: contXp,
      countryNewlyConquered: newlyConquered,
      newlyUnlockedContinents: newlyUnlockedConts,
      nextRecommendations: recommendNextFrom(country.id),
      unlockedRewardLabels: rewardLabels,
    );
  }

  /// Directly marks a country's ownership snapshot for testing/migration.
  void setMaskForCountry(String countryId, CountryOwnershipMask mask) {
    _masks[countryId] = mask;
    if (mask.isComplete) conqueredCountries.add(countryId);
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': 4,
    'selectedContinentId': selectedContinentId,
    'selectedCountryId': selectedCountryId,
    'lastCompletedCountryId': lastCompletedCountryId,
    'conqueredCountries': conqueredCountries.toList(),
    'rewardedContinents': rewardedContinents.toList(),
    'masks': {
      for (final e in _masks.entries)
        e.key: {
          'b64': e.value.toBase64(),
          'playable': e.value.totalPlayableCells,
        },
    },
    'currency': currency.toJson(),
  };

  void loadJson(Map<String, dynamic>? j) {
    if (j == null) return;
    selectedContinentId = (j['selectedContinentId'] as String?) ?? 'north_america';
    selectedCountryId = (j['selectedCountryId'] as String?) ?? 'usa';
    lastCompletedCountryId = j['lastCompletedCountryId'] as String?;
    conqueredCountries.clear();
    if (j['conqueredCountries'] is List) {
      conqueredCountries.addAll((j['conqueredCountries'] as List).map((e) => e.toString()));
    }
    rewardedContinents.clear();
    if (j['rewardedContinents'] is List) {
      rewardedContinents.addAll((j['rewardedContinents'] as List).map((e) => e.toString()));
    }
    _masks.clear();
    if (j['masks'] is Map) {
      (j['masks'] as Map).forEach((k, v) {
        if (v is Map && v['b64'] is String) {
          _masks[k.toString()] = CountryOwnershipMask.fromBase64(
            v['b64'] as String,
            playableCells: (v['playable'] as num?)?.toInt() ?? CountryOwnershipMask.totalBits,
          );
        }
      });
    }
    currency.loadJson(j['currency'] as Map<String, dynamic>?);
  }
}
