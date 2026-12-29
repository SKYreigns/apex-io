import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EmpireColor {
  final int id;
  final String name;
  final Color fill;
  final Color light;
  final Color deep;
  final Color rim;

  const EmpireColor({
    required this.id,
    required this.name,
    required this.fill,
    required this.light,
    required this.deep,
    required this.rim,
  });
}

const List<EmpireColor> kEmpireColors = [
  EmpireColor(
    id: 0, name: 'Crimson',
    fill: Color(0xFFFF4B6E), light: Color(0xFFFF92A8),
    deep: Color(0xFFC21E43), rim: Color(0xFFFFD3DC),
  ),
  EmpireColor(
    id: 1, name: 'Sapphire',
    fill: Color(0xFF2B8CFF), light: Color(0xFF7BC0FF),
    deep: Color(0xFF1356BA), rim: Color(0xFFCCE7FF),
  ),
  EmpireColor(
    id: 2, name: 'Emerald',
    fill: Color(0xFF19C37D), light: Color(0xFF6FEAB7),
    deep: Color(0xFF0A8250), rim: Color(0xFFCCF8E6),
  ),
  EmpireColor(
    id: 3, name: 'Sunburst',
    fill: Color(0xFFFFA726), light: Color(0xFFFFD07A),
    deep: Color(0xFFC97300), rim: Color(0xFFFFEBC2),
  ),
  EmpireColor(
    id: 4, name: 'Amethyst',
    fill: Color(0xFF8E5CFF), light: Color(0xFFC3A6FF),
    deep: Color(0xFF5A2EC7), rim: Color(0xFFE7DAFF),
  ),
  EmpireColor(
    id: 5, name: 'Coral',
    fill: Color(0xFFFF6D4D), light: Color(0xFFFFAA94),
    deep: Color(0xFFC93E20), rim: Color(0xFFFFDDD4),
  ),
  EmpireColor(
    id: 6, name: 'Lagoon',
    fill: Color(0xFF00BCD4), light: Color(0xFF6BE8F6),
    deep: Color(0xFF007B8E), rim: Color(0xFFCCF7FC),
  ),
  EmpireColor(
    id: 7, name: 'Berry',
    fill: Color(0xFFEC4899), light: Color(0xFFF99CCB),
    deep: Color(0xFFAE1B65), rim: Color(0xFFFDD7EA),
  ),
];

enum ItemRarity { starter, rare, epic, legendary }

extension RarityMeta on ItemRarity {
  String get label => switch (this) {
    ItemRarity.starter => 'STARTER',
    ItemRarity.rare => 'RARE',
    ItemRarity.epic => 'EPIC',
    ItemRarity.legendary => 'LEGEND',
  };
  Color get color => switch (this) {
    ItemRarity.starter => const Color(0xFF64748B),
    ItemRarity.rare => const Color(0xFF2563EB),
    ItemRarity.epic => const Color(0xFF7C3AED),
    ItemRarity.legendary => const Color(0xFFD97706),
  };
}

class SkinDef {
  final String id;
  final String name;
  final int price;
  final ItemRarity rarity;
  const SkinDef(this.id, this.name, this.price, this.rarity);
}

const List<SkinDef> kSkins = [
  SkinDef('apex', 'Apex Commander', 0, ItemRarity.starter),
  SkinDef('fox', 'Cyber Fox', 0, ItemRarity.starter),
  SkinDef('cube', 'Jelly Cube', 0, ItemRarity.starter),
  SkinDef('crown', 'Sun Monarch', 0, ItemRarity.starter),
  SkinDef('ninja', 'Shadow Ninja', 250, ItemRarity.rare),
  SkinDef('neko', 'Candy Neko', 300, ItemRarity.rare),
  SkinDef('shark', 'Reef Shark', 400, ItemRarity.epic),
  SkinDef('dragon', 'Solar Drake', 450, ItemRarity.epic),
  SkinDef('astro', 'Star Explorer', 500, ItemRarity.epic),
  SkinDef('galaxy', 'Nebula Lord', 800, ItemRarity.legendary),
];

class PatternDef {
  final String id;
  final String name;
  final String desc;
  final int price;
  const PatternDef(this.id, this.name, this.desc, this.price);
}

const List<PatternDef> kPatterns = [
  PatternDef('gloss', 'Silk Gloss', 'Clean sunlit sheen', 0),
  PatternDef('stripes', 'Aero Stripes', 'Diagonal racing weave', 0),
  PatternDef('hex', 'Honeycomb', 'Tactical hex cells', 160),
  PatternDef('dots', 'Confetti Dots', 'Playful polka matrix', 180),
  PatternDef('diamonds', 'Royal Quilted', 'Stitched velvet plate', 240),
  PatternDef('stars', 'Celestial', 'Shimmering gold dust', 340),
];

class TrailDef {
  final String id;
  final String name;
  final String desc;
  final int price;
  const TrailDef(this.id, this.name, this.desc, this.price);
}

const List<TrailDef> kTrails = [
  TrailDef('ribbon', 'Clay Ribbon', 'Smooth 3D silk trail', 0),
  TrailDef('chevron', 'Flow Arrows', 'Moving speed chevrons', 0),
  TrailDef('electric', 'Storm Arc', 'Crackling sky bolts', 220),
  TrailDef('ember', 'Solar Ember', 'Molten flame ribbon', 260),
  TrailDef('frost', 'Glacier Mist', 'Icy crystal shimmer', 260),
  TrailDef('rainbow', 'Prism Wave', 'Full spectrum shimmer', 450),
];

class WorldBiome {
  final String id;
  final String name;
  final String subtitle;
  final Color oceanDeep;
  final Color oceanMid;
  final Color coastalShallow;
  final Color sandBeach;
  final Color landBase;
  final Color landHighlight;
  final Color landShadow;
  final Color mountainBase;
  final Color mountainSnow;
  final Color treeColor;
  final Color gridTint;
  final Color frameColor;
  final bool darkUI;

  const WorldBiome({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.oceanDeep,
    required this.oceanMid,
    required this.coastalShallow,
    required this.sandBeach,
    required this.landBase,
    required this.landHighlight,
    required this.landShadow,
    required this.mountainBase,
    required this.mountainSnow,
    required this.treeColor,
    required this.gridTint,
    required this.frameColor,
    this.darkUI = false,
  });
}

const List<WorldBiome> kBiomes = [
  WorldBiome(
    id: 'atlas',
    name: 'Sunlit Atlas',
    subtitle: 'Sapphire seas & emerald continents',
    oceanDeep: Color(0xFF1D74B3),
    oceanMid: Color(0xFF2B96D4),
    coastalShallow: Color(0xFF6CD6E8),
    sandBeach: Color(0xFFF6E0A6),
    landBase: Color(0xFF8BD17C),
    landHighlight: Color(0xFFADE494),
    landShadow: Color(0xFF5CA358),
    mountainBase: Color(0xFF9BA8A0),
    mountainSnow: Color(0xFFF8FAFC),
    treeColor: Color(0xFF4B914B),
    gridTint: Color(0x22FFFFFF),
    frameColor: Color(0xFF164D78),
  ),
  WorldBiome(
    id: 'archipelago',
    name: 'Coral Isles',
    subtitle: 'Turquoise lagoons & golden palms',
    oceanDeep: Color(0xFF0E8E9E),
    oceanMid: Color(0xFF1DB8C4),
    coastalShallow: Color(0xFF8EF0E6),
    sandBeach: Color(0xFFFFE5B4),
    landBase: Color(0xFFA6DC6F),
    landHighlight: Color(0xFFC8F08D),
    landShadow: Color(0xFF6BA644),
    mountainBase: Color(0xFFB5A08B),
    mountainSnow: Color(0xFFFFF5E6),
    treeColor: Color(0xFF538E39),
    gridTint: Color(0x24FFFFFF),
    frameColor: Color(0xFF0B5D69),
  ),
  WorldBiome(
    id: 'arctic',
    name: 'Arctic Frost',
    subtitle: 'Glacial fjords & snow peaks',
    oceanDeep: Color(0xFF3E6C99),
    oceanMid: Color(0xFF6194C4),
    coastalShallow: Color(0xFFBCE4F7),
    sandBeach: Color(0xFFE1F2FA),
    landBase: Color(0xFFEAF4FB),
    landHighlight: Color(0xFFFFFFFF),
    landShadow: Color(0xFFB5CFE3),
    mountainBase: Color(0xFF8CA5BD),
    mountainSnow: Color(0xFFFFFFFF),
    treeColor: Color(0xFF4F8796),
    gridTint: Color(0x24FFFFFF),
    frameColor: Color(0xFF284869),
  ),
  WorldBiome(
    id: 'twilight',
    name: 'Imperial Dusk',
    subtitle: 'Golden seas & velvet islands',
    oceanDeep: Color(0xFF1D2340),
    oceanMid: Color(0xFF2C3561),
    coastalShallow: Color(0xFF50609E),
    sandBeach: Color(0xFFD6B98C),
    landBase: Color(0xFF538068),
    landHighlight: Color(0xFF6EA383),
    landShadow: Color(0xFF335443),
    mountainBase: Color(0xFF666B85),
    mountainSnow: Color(0xFFE2E8F0),
    treeColor: Color(0xFF365E4B),
    gridTint: Color(0x1CFFFFFF),
    frameColor: Color(0xFF13172B),
    darkUI: true,
  ),
];

class RegionDef {
  final String id;
  final String name;
  final String shortName;
  final double cx; // Normalized 0..1 inside world map
  final double cy;
  final double radius;
  final int bonusCoins;
  const RegionDef(this.id, this.name, this.shortName, this.cx, this.cy, this.radius, this.bonusCoins);
}

const List<RegionDef> kWorldRegions = [
  RegionDef('namerica', 'North America', 'N. America', 0.21, 0.34, 0.13, 120),
  RegionDef('samerica', 'South America', 'S. America', 0.29, 0.69, 0.10, 110),
  RegionDef('europe', 'Europe', 'Europe', 0.50, 0.27, 0.09, 130),
  RegionDef('africa', 'Africa', 'Africa', 0.52, 0.59, 0.12, 130),
  RegionDef('asia', 'Asia', 'Asia', 0.72, 0.34, 0.15, 160),
  RegionDef('oceania', 'Oceania', 'Oceania', 0.80, 0.71, 0.09, 110),
];

class QuestDef {
  final String id;
  final String title;
  final String desc;
  final int goal;
  final int reward;
  final String unit;
  const QuestDef(this.id, this.title, this.desc, this.goal, this.reward, this.unit);
}

const List<QuestDef> kQuests = [
  QuestDef('q_area', 'World Conqueror', 'Hold 20% of the map in one match', 20, 220, '%'),
  QuestDef('q_kills', 'Trail Hunter', 'Eliminate 3 rivals total', 3, 250, ''),
  QuestDef('q_combo', 'Chain Tactician', 'Trigger a ×3 capture combo', 3, 180, '×'),
  QuestDef('q_region', 'Continent Ruler', 'Control a World Region in a match', 1, 260, ''),
  QuestDef('q_win', 'Grand Champion', 'Win a Blitz or Crown match', 1, 350, ''),
];

enum GameMode { classic, blitz, crown }

extension GameModeMeta on GameMode {
  String get label => switch (this) {
    GameMode.classic => 'Classic',
    GameMode.blitz => 'Blitz 90s',
    GameMode.crown => 'Crown 35%',
  };
}

class PlayerProfile extends ChangeNotifier {
  static const _storageKey = 'apex_io_flutter_v1';

  String name = 'Commander';
  int colorIdx = 0;
  String skinId = 'apex';
  String patternId = 'stripes';
  String trailId = 'ribbon';
  String biomeId = 'atlas';
  GameMode mode = GameMode.classic;
  int coins = 600;
  double bestPct = 0.0;
  int totalWins = 0;
  bool muted = false;

  Set<String> ownedSkins = {'apex', 'fox', 'cube', 'crown'};
  Set<String> ownedPatterns = {'gloss', 'stripes'};
  Set<String> ownedTrails = {'ribbon', 'chevron'};
  Set<String> conqueredRegions = {};
  Set<String> claimedQuests = {};
  Map<String, int> questProgress = {
    'q_area': 0,
    'q_kills': 0,
    'q_combo': 0,
    'q_region': 0,
    'q_win': 0,
  };

  WorldBiome get biome => kBiomes.firstWhere((b) => b.id == biomeId, orElse: () => kBiomes.first);
  EmpireColor get color => kEmpireColors[colorIdx.clamp(0, kEmpireColors.length - 1)];
  SkinDef get skin => kSkins.firstWhere((s) => s.id == skinId, orElse: () => kSkins.first);
  PatternDef get pattern => kPatterns.firstWhere((p) => p.id == patternId, orElse: () => kPatterns.first);
  TrailDef get trail => kTrails.firstWhere((t) => t.id == trailId, orElse: () => kTrails.first);

  bool get hasClaimableQuest => kQuests.any(
    (q) => (questProgress[q.id] ?? 0) >= q.goal && !claimedQuests.contains(q.id),
  );

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      name = (map['name'] as String?) ?? name;
      colorIdx = (map['colorIdx'] as int?) ?? colorIdx;
      skinId = (map['skinId'] as String?) ?? skinId;
      patternId = (map['patternId'] as String?) ?? patternId;
      trailId = (map['trailId'] as String?) ?? trailId;
      biomeId = (map['biomeId'] as String?) ?? biomeId;
      coins = (map['coins'] as int?) ?? coins;
      bestPct = ((map['bestPct'] as num?) ?? bestPct).toDouble();
      totalWins = (map['totalWins'] as int?) ?? totalWins;
      muted = (map['muted'] as bool?) ?? muted;
      if (map['ownedSkins'] is List) ownedSkins = Set<String>.from(map['ownedSkins'] as List);
      if (map['ownedPatterns'] is List) ownedPatterns = Set<String>.from(map['ownedPatterns'] as List);
      if (map['ownedTrails'] is List) ownedTrails = Set<String>.from(map['ownedTrails'] as List);
      if (map['conqueredRegions'] is List) conqueredRegions = Set<String>.from(map['conqueredRegions'] as List);
      if (map['claimedQuests'] is List) claimedQuests = Set<String>.from(map['claimedQuests'] as List);
      if (map['questProgress'] is Map) {
        (map['questProgress'] as Map).forEach((k, v) {
          questProgress[k.toString()] = (v as num).toInt();
        });
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode({
        'name': name,
        'colorIdx': colorIdx,
        'skinId': skinId,
        'patternId': patternId,
        'trailId': trailId,
        'biomeId': biomeId,
        'coins': coins,
        'bestPct': bestPct,
        'totalWins': totalWins,
        'muted': muted,
        'ownedSkins': ownedSkins.toList(),
        'ownedPatterns': ownedPatterns.toList(),
        'ownedTrails': ownedTrails.toList(),
        'conqueredRegions': conqueredRegions.toList(),
        'claimedQuests': claimedQuests.toList(),
        'questProgress': questProgress,
      });
      await prefs.setString(_storageKey, raw);
    } catch (_) {}
  }

  void notifyAndSave() {
    notifyListeners();
    save();
  }
}
