import 'dart:convert';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'conquest_manager.dart';
import 'world_database.dart';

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

/// Phase 1 controlled palette led by Sky Blue (player) & Coral Red (enemy).
const List<EmpireColor> kEmpireColors = [
  EmpireColor(
    id: 0, name: 'Sky Blue',
    fill: Color(0xFF2E9BFF), light: Color(0xFF6EC2FF),
    deep: Color(0xFF1B6EC2), rim: Color(0xFFD5EEFF),
  ),
  EmpireColor(
    id: 1, name: 'Coral',
    fill: Color(0xFFFF5A5F), light: Color(0xFFFF9397),
    deep: Color(0xFFC9383D), rim: Color(0xFFFFD8D9),
  ),
  EmpireColor(
    id: 2, name: 'Amber',
    fill: Color(0xFFFF9F43), light: Color(0xFFFFC88E),
    deep: Color(0xFFC96F1A), rim: Color(0xFFFFE9CF),
  ),
  EmpireColor(
    id: 3, name: 'Mint',
    fill: Color(0xFF2CE59B), light: Color(0xFF7BF1C2),
    deep: Color(0xFF18A86F), rim: Color(0xFFD3FCEB),
  ),
  EmpireColor(
    id: 4, name: 'Plum',
    fill: Color(0xFF8B6CE8), light: Color(0xFFBDABFA),
    deep: Color(0xFF5D3FC0), rim: Color(0xFFE9E2FF),
  ),
  EmpireColor(
    id: 5, name: 'Teal',
    fill: Color(0xFF22B8CF), light: Color(0xFF7ADCEE),
    deep: Color(0xFF0E7C90), rim: Color(0xFFD2F5FA),
  ),
  EmpireColor(
    id: 6, name: 'Rose',
    fill: Color(0xFFEF5DA8), light: Color(0xFFF7A2CD),
    deep: Color(0xFFB33275), rim: Color(0xFFFDE0EF),
  ),
  EmpireColor(
    id: 7, name: 'Slate',
    fill: Color(0xFF64748B), light: Color(0xFF94A3B8),
    deep: Color(0xFF334155), rim: Color(0xFFE2E8F0),
  ),
];

enum CharacterCategory { animals, objects, fantasy, food, nature }

extension CharacterCategoryMeta on CharacterCategory {
  String get label => switch (this) {
    CharacterCategory.animals => 'ANIMALS',
    CharacterCategory.objects => 'OBJECTS',
    CharacterCategory.fantasy => 'FANTASY',
    CharacterCategory.food => 'FOOD',
    CharacterCategory.nature => 'NATURE',
  };
  String get singular => switch (this) {
    CharacterCategory.animals => 'ANIMAL',
    CharacterCategory.objects => 'OBJECT',
    CharacterCategory.fantasy => 'FANTASY',
    CharacterCategory.food => 'FOOD',
    CharacterCategory.nature => 'NATURE',
  };
  Color get chipColor => switch (this) {
    CharacterCategory.animals => const Color(0xFFFF9F43),
    CharacterCategory.objects => const Color(0xFF2E9BFF),
    CharacterCategory.fantasy => const Color(0xFF8B6CE8),
    CharacterCategory.food => const Color(0xFFFF5A5F),
    CharacterCategory.nature => const Color(0xFF2CE59B),
  };
}

enum SkinRarity { common, rare, epic, legendary }

extension SkinRarityMeta on SkinRarity {
  String get label => switch (this) {
    SkinRarity.common => 'COMMON',
    SkinRarity.rare => 'RARE',
    SkinRarity.epic => 'EPIC',
    SkinRarity.legendary => 'LEGENDARY',
  };
  Color get color => switch (this) {
    SkinRarity.common => const Color(0xFF94A3B8),
    SkinRarity.rare => const Color(0xFF2E9BFF),
    SkinRarity.epic => const Color(0xFF8B6CE8),
    SkinRarity.legendary => const Color(0xFFFFB703),
  };
  Color get tint => switch (this) {
    SkinRarity.common => const Color(0xFFF1F5F9),
    SkinRarity.rare => const Color(0xFFE0F2FE),
    SkinRarity.epic => const Color(0xFFF3E8FF),
    SkinRarity.legendary => const Color(0xFFFEF3C7),
  };
}

enum GameModeId { conquest, blitz, survival }

class GameModeDef {
  final GameModeId id;
  final String title;
  final String subtitle;
  final String description;
  final String tag;
  final Color accent;
  final Color accentDeep;
  final IconData icon;
  final int timeLimitSeconds;
  final double botSpeedBonus;

  const GameModeDef({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.tag,
    required this.accent,
    required this.accentDeep,
    required this.icon,
    required this.timeLimitSeconds,
    this.botSpeedBonus = 1.0,
  });
}

const List<GameModeDef> kGameModes = [
  GameModeDef(
    id: GameModeId.conquest,
    title: 'WORLD CONQUEST',
    subtitle: '197 Real Countries',
    description: 'Capture real countries permanently. Saved territory persists across matches and unlocks continents at 75%!',
    tag: 'PRIMARY • PERSISTENT',
    accent: Color(0xFF2E9BFF),
    accentDeep: Color(0xFF1B6EC2),
    icon: Icons.public_rounded,
    timeLimitSeconds: 180,
  ),
  GameModeDef(
    id: GameModeId.blitz,
    title: 'QUICK BLITZ',
    subtitle: '90-Second Sprint',
    description: 'Fast-paced 90s territory sprint with rapid boosts and aggressive rivals. Still saves captured land!',
    tag: 'FAST • 90s',
    accent: Color(0xFFFF9F43),
    accentDeep: Color(0xFFC96F1A),
    icon: Icons.bolt_rounded,
    timeLimitSeconds: 90,
    botSpeedBonus: 1.08,
  ),
  GameModeDef(
    id: GameModeId.survival,
    title: 'APEX SURVIVAL',
    subtitle: 'Eliminate All Rivals',
    description: 'High-stakes arena domination. Cut rival trails, guard your own, and sweep the country crown.',
    tag: 'COMPETITIVE',
    accent: Color(0xFFFF5A5F),
    accentDeep: Color(0xFFC9383D),
    icon: Icons.local_fire_department_rounded,
    timeLimitSeconds: 240,
    botSpeedBonus: 1.04,
  ),
];

class SkinDef {
  final String id;
  final String name;
  final int price;
  final CharacterCategory category;
  final SkinRarity rarity;
  final String unlockHint;
  const SkinDef(
    this.id,
    this.name,
    this.price,
    this.category, {
    this.rarity = SkinRarity.common,
    this.unlockHint = '',
  });
}

/// Complete 25-character cosmetic-only 2.5D collectible roster for APEX.io.
const List<SkinDef> kSkins = [
  SkinDef('fox', 'FOX', 0, CharacterCategory.animals, rarity: SkinRarity.common),
  SkinDef('wolf', 'WOLF', 0, CharacterCategory.animals, rarity: SkinRarity.rare),
  SkinDef('tiger', 'TIGER', 0, CharacterCategory.animals, rarity: SkinRarity.epic),
  SkinDef('panda', 'PANDA', 0, CharacterCategory.animals, rarity: SkinRarity.common),
  SkinDef('raccoon', 'RACCOON', 450, CharacterCategory.animals, rarity: SkinRarity.rare, unlockHint: 'N. America'),
  SkinDef('rabbit', 'RABBIT', 300, CharacterCategory.animals, rarity: SkinRarity.common),
  SkinDef('penguin', 'PENGUIN', 400, CharacterCategory.animals, rarity: SkinRarity.rare),
  SkinDef('hammer', 'HAMMER', 0, CharacterCategory.objects, rarity: SkinRarity.common),
  SkinDef('sword', 'SWORD', 0, CharacterCategory.objects, rarity: SkinRarity.rare),
  SkinDef('shield', 'SHIELD', 350, CharacterCategory.objects, rarity: SkinRarity.rare),
  SkinDef('rocket', 'ROCKET', 0, CharacterCategory.objects, rarity: SkinRarity.epic),
  SkinDef('chest', 'CHEST', 450, CharacterCategory.objects, rarity: SkinRarity.legendary),
  SkinDef('dragon', 'DRAGON', 0, CharacterCategory.fantasy, rarity: SkinRarity.legendary),
  SkinDef('ghost', 'GHOST', 0, CharacterCategory.fantasy, rarity: SkinRarity.rare),
  SkinDef('wizard', 'WIZARD', 550, CharacterCategory.fantasy, rarity: SkinRarity.epic),
  SkinDef('knight', 'KNIGHT', 0, CharacterCategory.fantasy, rarity: SkinRarity.epic),
  SkinDef('monster', 'MONSTER', 500, CharacterCategory.fantasy, rarity: SkinRarity.epic),
  SkinDef('strawberry', 'STRAWBERRY', 400, CharacterCategory.food, rarity: SkinRarity.common),
  SkinDef('burger', 'BURGER', 500, CharacterCategory.food, rarity: SkinRarity.rare),
  SkinDef('avocado', 'AVOCADO', 0, CharacterCategory.food, rarity: SkinRarity.common),
  SkinDef('pizza', 'PIZZA', 550, CharacterCategory.food, rarity: SkinRarity.epic),
  SkinDef('cactus', 'CACTUS', 600, CharacterCategory.nature, rarity: SkinRarity.legendary),
  SkinDef('mushroom', 'MUSHROOM', 300, CharacterCategory.nature, rarity: SkinRarity.common),
  SkinDef('tree', 'TREE', 0, CharacterCategory.nature, rarity: SkinRarity.common),
  SkinDef('flower', 'FLOWER', 350, CharacterCategory.nature, rarity: SkinRarity.rare),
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
  TrailDef('ribbon', 'Sky Ribbon', 'Smooth beveled trail', 0),
  TrailDef('wave', 'Wave Trail', 'Coastal bay shimmer', 0),
  TrailDef('chevron', 'Flow Arrows', 'Moving speed chevrons', 180),
  TrailDef('frost', 'Frost Trail', 'Icy peak shimmer', 260),
  TrailDef('ember', 'Solar Ember', 'Desert heat trail', 260),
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
    id: 'coast',
    name: 'Coastal',
    subtitle: 'Sunlit beaches & turquoise seas',
    oceanDeep: Color(0xFF2294B8),
    oceanMid: Color(0xFF3EC6D8),
    coastalShallow: Color(0xFF9BEBF2),
    sandBeach: Color(0xFFEAD7B7),
    landBase: Color(0xFF8FD175),
    landHighlight: Color(0xFFAADF93),
    landShadow: Color(0xFF68A653),
    mountainBase: Color(0xFF9BA8A0),
    mountainSnow: Color(0xFFFFF8EE),
    treeColor: Color(0xFF4F9A52),
    gridTint: Color(0x1CFFFFFF),
    frameColor: Color(0xFF1A7898),
  ),
  WorldBiome(
    id: 'meadow',
    name: 'Meadow',
    subtitle: 'Warm green plains & sunlit hills',
    oceanDeep: Color(0xFF2196BC),
    oceanMid: Color(0xFF41C4DC),
    coastalShallow: Color(0xFFA3ECF4),
    sandBeach: Color(0xFFF0DEC1),
    landBase: Color(0xFF94D672),
    landHighlight: Color(0xFFB3E694),
    landShadow: Color(0xFF6AA84F),
    mountainBase: Color(0xFF8F9E94),
    mountainSnow: Color(0xFFFFF8EE),
    treeColor: Color(0xFF498D49),
    gridTint: Color(0x1CFFFFFF),
    frameColor: Color(0xFF197595),
  ),
  WorldBiome(
    id: 'forest',
    name: 'Forest',
    subtitle: 'Evergreen highlands & timber valleys',
    oceanDeep: Color(0xFF1D84A8),
    oceanMid: Color(0xFF36AFC8),
    coastalShallow: Color(0xFF90DFEC),
    sandBeach: Color(0xFFE3CEA8),
    landBase: Color(0xFF79BF68),
    landHighlight: Color(0xFF97D284),
    landShadow: Color(0xFF538E48),
    mountainBase: Color(0xFF7F9085),
    mountainSnow: Color(0xFFF1F5F9),
    treeColor: Color(0xFF36733B),
    gridTint: Color(0x18FFFFFF),
    frameColor: Color(0xFF156786),
  ),
  WorldBiome(
    id: 'desert',
    name: 'Desert',
    subtitle: 'Golden sands & warm canyon mesas',
    oceanDeep: Color(0xFF2090B0),
    oceanMid: Color(0xFF3CB9D0),
    coastalShallow: Color(0xFF9CE7EF),
    sandBeach: Color(0xFFF5D89B),
    landBase: Color(0xFFEDC276),
    landHighlight: Color(0xFFF6D99C),
    landShadow: Color(0xFFC9974A),
    mountainBase: Color(0xFFC27F4E),
    mountainSnow: Color(0xFFF3CFA5),
    treeColor: Color(0xFF569E54),
    gridTint: Color(0x20FFFFFF),
    frameColor: Color(0xFF1A7391),
  ),
  WorldBiome(
    id: 'snow',
    name: 'Alpine',
    subtitle: 'Crisp northern peaks & snowfields',
    oceanDeep: Color(0xFF2E6B99),
    oceanMid: Color(0xFF4F96C4),
    coastalShallow: Color(0xFFBDE4F7),
    sandBeach: Color(0xFFE0EEF6),
    landBase: Color(0xFFDCEBF5),
    landHighlight: Color(0xFFF4FAFF),
    landShadow: Color(0xFFA7C1D6),
    mountainBase: Color(0xFF8396A8),
    mountainSnow: Color(0xFFFFFFFF),
    treeColor: Color(0xFF4B7F88),
    gridTint: Color(0x22FFFFFF),
    frameColor: Color(0xFF24547A),
  ),
];

/// Stage-based Country status inside a Continent.
enum CountryStatus { conquered, current, locked }

/// Continent status on the World Map.
enum ContinentStatus { conquered, active, available, locked }

class CountryStageDef {
  final String id;
  final String name;
  final String code;
  final String continentId;
  final int stageIndex; // 0-based sequential order within the continent
  final String biomeId;
  final int rivalCount;
  final double rivalSpeedMul;
  final int rewardCoins;
  final int rewardXp;
  final Offset mapPos; // Normalized 0..1 node position inside Continent Stage Map
  final bool isCapital;

  const CountryStageDef({
    required this.id,
    required this.name,
    required this.code,
    required this.continentId,
    required this.stageIndex,
    required this.biomeId,
    required this.rivalCount,
    required this.rivalSpeedMul,
    required this.rewardCoins,
    required this.rewardXp,
    required this.mapPos,
    this.isCapital = false,
  });

  String get difficultyLabel => rivalCount <= 2
      ? 'Easy'
      : rivalCount == 3
          ? 'Easy–Med'
          : rivalCount == 4
              ? 'Medium'
              : rivalCount == 5
                  ? 'Hard'
                  : 'Boss';
}

class ContinentDef {
  final String id;
  final String name;
  final String shortName;
  final String biomeId;
  final double cx;
  final double cy;
  final int bonusCoins;
  final int bonusXp;
  final String rewardLabel;
  final String? unlockTrailId;
  final String? unlockSkinId;
  final List<CountryStageDef> countries;

  const ContinentDef({
    required this.id,
    required this.name,
    required this.shortName,
    required this.biomeId,
    required this.cx,
    required this.cy,
    required this.bonusCoins,
    required this.bonusXp,
    required this.rewardLabel,
    this.unlockTrailId,
    this.unlockSkinId,
    required this.countries,
  });
}

/// 6 Real-World Continents with 27 Sequential Country Stages!
/// Players pick ANY starting continent, start at Country Stage 1, defeat all
/// rivals (or capture ≥75% of the country landmass) to conquer that country
/// and unlock the next country stage — conquering the whole continent unlocks
/// the next continent!
const List<ContinentDef> kContinentsDef = [
  ContinentDef(
    id: 'asia',
    name: 'ASIA',
    shortName: 'ASIA',
    biomeId: 'meadow',
    cx: 0.73,
    cy: 0.34,
    bonusCoins: 650,
    bonusXp: 220,
    rewardLabel: 'Wave Trail',
    unlockTrailId: 'wave',
    countries: [
      CountryStageDef(id: 'india', name: 'INDIA', code: 'IN', continentId: 'asia', stageIndex: 0, biomeId: 'meadow', rivalCount: 2, rivalSpeedMul: 0.88, rewardCoins: 140, rewardXp: 60, mapPos: Offset(0.22, 0.66)),
      CountryStageDef(id: 'thailand', name: 'THAILAND', code: 'TH', continentId: 'asia', stageIndex: 1, biomeId: 'coast', rivalCount: 3, rivalSpeedMul: 0.94, rewardCoins: 170, rewardXp: 75, mapPos: Offset(0.39, 0.72)),
      CountryStageDef(id: 'china', name: 'CHINA', code: 'CN', continentId: 'asia', stageIndex: 2, biomeId: 'forest', rivalCount: 4, rivalSpeedMul: 1.00, rewardCoins: 210, rewardXp: 90, mapPos: Offset(0.51, 0.44)),
      CountryStageDef(id: 'south_korea', name: 'S. KOREA', code: 'KR', continentId: 'asia', stageIndex: 3, biomeId: 'coast', rivalCount: 4, rivalSpeedMul: 1.04, rewardCoins: 240, rewardXp: 105, mapPos: Offset(0.68, 0.48)),
      CountryStageDef(id: 'japan', name: 'JAPAN', code: 'JP', continentId: 'asia', stageIndex: 4, biomeId: 'coast', rivalCount: 5, rivalSpeedMul: 1.08, rewardCoins: 320, rewardXp: 130, mapPos: Offset(0.81, 0.34), isCapital: true),
    ],
  ),
  ContinentDef(
    id: 'europe',
    name: 'EUROPE',
    shortName: 'EUROPE',
    biomeId: 'forest',
    cx: 0.50,
    cy: 0.28,
    bonusCoins: 600,
    bonusXp: 210,
    rewardLabel: 'Flow Arrows',
    unlockTrailId: 'chevron',
    countries: [
      CountryStageDef(id: 'uk', name: 'U.K.', code: 'GB', continentId: 'europe', stageIndex: 0, biomeId: 'coast', rivalCount: 2, rivalSpeedMul: 0.88, rewardCoins: 140, rewardXp: 60, mapPos: Offset(0.20, 0.36)),
      CountryStageDef(id: 'france', name: 'FRANCE', code: 'FR', continentId: 'europe', stageIndex: 1, biomeId: 'meadow', rivalCount: 3, rivalSpeedMul: 0.94, rewardCoins: 170, rewardXp: 75, mapPos: Offset(0.37, 0.54)),
      CountryStageDef(id: 'spain', name: 'SPAIN', code: 'ES', continentId: 'europe', stageIndex: 2, biomeId: 'desert', rivalCount: 3, rivalSpeedMul: 0.98, rewardCoins: 190, rewardXp: 85, mapPos: Offset(0.28, 0.78)),
      CountryStageDef(id: 'italy', name: 'ITALY', code: 'IT', continentId: 'europe', stageIndex: 3, biomeId: 'coast', rivalCount: 4, rivalSpeedMul: 1.04, rewardCoins: 230, rewardXp: 100, mapPos: Offset(0.60, 0.70)),
      CountryStageDef(id: 'germany', name: 'GERMANY', code: 'DE', continentId: 'europe', stageIndex: 4, biomeId: 'forest', rivalCount: 5, rivalSpeedMul: 1.08, rewardCoins: 300, rewardXp: 125, mapPos: Offset(0.73, 0.38), isCapital: true),
    ],
  ),
  ContinentDef(
    id: 'namerica',
    name: 'N. AMERICA',
    shortName: 'N. AMERICA',
    biomeId: 'forest',
    cx: 0.20,
    cy: 0.34,
    bonusCoins: 600,
    bonusXp: 210,
    rewardLabel: 'Raccoon',
    unlockSkinId: 'raccoon',
    countries: [
      CountryStageDef(id: 'cuba', name: 'CUBA', code: 'CU', continentId: 'namerica', stageIndex: 0, biomeId: 'coast', rivalCount: 2, rivalSpeedMul: 0.88, rewardCoins: 140, rewardXp: 60, mapPos: Offset(0.74, 0.74)),
      CountryStageDef(id: 'mexico', name: 'MEXICO', code: 'MX', continentId: 'namerica', stageIndex: 1, biomeId: 'desert', rivalCount: 3, rivalSpeedMul: 0.95, rewardCoins: 180, rewardXp: 80, mapPos: Offset(0.36, 0.74)),
      CountryStageDef(id: 'usa', name: 'USA', code: 'US', continentId: 'namerica', stageIndex: 2, biomeId: 'meadow', rivalCount: 4, rivalSpeedMul: 1.02, rewardCoins: 230, rewardXp: 100, mapPos: Offset(0.50, 0.50)),
      CountryStageDef(id: 'canada', name: 'CANADA', code: 'CA', continentId: 'namerica', stageIndex: 3, biomeId: 'snow', rivalCount: 5, rivalSpeedMul: 1.08, rewardCoins: 300, rewardXp: 125, mapPos: Offset(0.46, 0.26), isCapital: true),
    ],
  ),
  ContinentDef(
    id: 'samerica',
    name: 'S. AMERICA',
    shortName: 'S. AMERICA',
    biomeId: 'forest',
    cx: 0.29,
    cy: 0.70,
    bonusCoins: 550,
    bonusXp: 200,
    rewardLabel: 'Ember Trail',
    unlockTrailId: 'ember',
    countries: [
      CountryStageDef(id: 'colombia', name: 'COLOMBIA', code: 'CO', continentId: 'samerica', stageIndex: 0, biomeId: 'forest', rivalCount: 2, rivalSpeedMul: 0.88, rewardCoins: 140, rewardXp: 60, mapPos: Offset(0.36, 0.26)),
      CountryStageDef(id: 'peru', name: 'PERU', code: 'PE', continentId: 'samerica', stageIndex: 1, biomeId: 'meadow', rivalCount: 3, rivalSpeedMul: 0.95, rewardCoins: 180, rewardXp: 80, mapPos: Offset(0.24, 0.50)),
      CountryStageDef(id: 'argentina', name: 'ARGENTINA', code: 'AR', continentId: 'samerica', stageIndex: 2, biomeId: 'snow', rivalCount: 4, rivalSpeedMul: 1.02, rewardCoins: 220, rewardXp: 95, mapPos: Offset(0.44, 0.78)),
      CountryStageDef(id: 'brazil', name: 'BRAZIL', code: 'BR', continentId: 'samerica', stageIndex: 3, biomeId: 'forest', rivalCount: 5, rivalSpeedMul: 1.08, rewardCoins: 300, rewardXp: 125, mapPos: Offset(0.70, 0.48), isCapital: true),
    ],
  ),
  ContinentDef(
    id: 'africa',
    name: 'AFRICA',
    shortName: 'AFRICA',
    biomeId: 'desert',
    cx: 0.52,
    cy: 0.61,
    bonusCoins: 650,
    bonusXp: 220,
    rewardLabel: 'Frost Trail',
    unlockTrailId: 'frost',
    countries: [
      CountryStageDef(id: 'morocco', name: 'MOROCCO', code: 'MA', continentId: 'africa', stageIndex: 0, biomeId: 'desert', rivalCount: 2, rivalSpeedMul: 0.88, rewardCoins: 140, rewardXp: 60, mapPos: Offset(0.26, 0.28)),
      CountryStageDef(id: 'nigeria', name: 'NIGERIA', code: 'NG', continentId: 'africa', stageIndex: 1, biomeId: 'meadow', rivalCount: 3, rivalSpeedMul: 0.94, rewardCoins: 170, rewardXp: 75, mapPos: Offset(0.32, 0.54)),
      CountryStageDef(id: 'kenya', name: 'KENYA', code: 'KE', continentId: 'africa', stageIndex: 2, biomeId: 'meadow', rivalCount: 3, rivalSpeedMul: 1.00, rewardCoins: 200, rewardXp: 90, mapPos: Offset(0.68, 0.56)),
      CountryStageDef(id: 'south_africa', name: 'S. AFRICA', code: 'ZA', continentId: 'africa', stageIndex: 3, biomeId: 'coast', rivalCount: 4, rivalSpeedMul: 1.04, rewardCoins: 240, rewardXp: 105, mapPos: Offset(0.50, 0.82)),
      CountryStageDef(id: 'egypt', name: 'EGYPT', code: 'EG', continentId: 'africa', stageIndex: 4, biomeId: 'desert', rivalCount: 5, rivalSpeedMul: 1.08, rewardCoins: 320, rewardXp: 130, mapPos: Offset(0.68, 0.28), isCapital: true),
    ],
  ),
  ContinentDef(
    id: 'oceania',
    name: 'OCEANIA',
    shortName: 'OCEANIA',
    biomeId: 'coast',
    cx: 0.81,
    cy: 0.73,
    bonusCoins: 700,
    bonusXp: 240,
    rewardLabel: 'Prism Wave',
    unlockTrailId: 'rainbow',
    countries: [
      CountryStageDef(id: 'fiji', name: 'FIJI', code: 'FJ', continentId: 'oceania', stageIndex: 0, biomeId: 'coast', rivalCount: 2, rivalSpeedMul: 0.88, rewardCoins: 140, rewardXp: 60, mapPos: Offset(0.76, 0.34)),
      CountryStageDef(id: 'papua_ng', name: 'PAPUA N.G.', code: 'PG', continentId: 'oceania', stageIndex: 1, biomeId: 'forest', rivalCount: 3, rivalSpeedMul: 0.96, rewardCoins: 190, rewardXp: 85, mapPos: Offset(0.46, 0.30)),
      CountryStageDef(id: 'new_zealand', name: 'N. ZEALAND', code: 'NZ', continentId: 'oceania', stageIndex: 2, biomeId: 'snow', rivalCount: 4, rivalSpeedMul: 1.02, rewardCoins: 230, rewardXp: 100, mapPos: Offset(0.74, 0.74)),
      CountryStageDef(id: 'australia', name: 'AUSTRALIA', code: 'AU', continentId: 'oceania', stageIndex: 3, biomeId: 'desert', rivalCount: 5, rivalSpeedMul: 1.08, rewardCoins: 320, rewardXp: 130, mapPos: Offset(0.32, 0.64), isCapital: true),
    ],
  ),
];

/// Flattened lookup of all 27 countries.
List<CountryStageDef> get kAllCountries => [
  for (final c in kContinentsDef) ...c.countries,
];

int get kTotalCountriesCount => kAllCountries.length;

CountryStageDef findCountry(String id) => kAllCountries.firstWhere(
  (c) => c.id == id,
  orElse: () => kContinentsDef.first.countries.first,
);

ContinentDef findContinent(String id) => kContinentsDef.firstWhere(
  (c) => c.id == id,
  orElse: () => kContinentsDef.first,
);

class MatchResult {
  final String continentId;
  final String continentName;
  final String countryId;
  final String countryName;
  final int stageNumber;
  final int totalStages;
  final bool won;
  final String reason;
  final double finalPct;
  final double peakPct;
  final int eliminations;
  final int totalRivals;
  final int rank;
  final int coinsEarned;
  final int xpEarned;
  final bool countryNewlyConquered;
  final bool continentJustConquered;
  final bool worldConquered;
  final String? nextCountryId;
  final String? nextCountryName;
  final List<String> unlockedRewards;

  const MatchResult({
    required this.continentId,
    required this.continentName,
    required this.countryId,
    required this.countryName,
    required this.stageNumber,
    required this.totalStages,
    required this.won,
    required this.reason,
    required this.finalPct,
    required this.peakPct,
    required this.eliminations,
    required this.totalRivals,
    required this.rank,
    required this.coinsEarned,
    required this.xpEarned,
    required this.countryNewlyConquered,
    required this.continentJustConquered,
    required this.worldConquered,
    this.nextCountryId,
    this.nextCountryName,
    required this.unlockedRewards,
  });
}

class QuestDef {
  final String id;
  final String title;
  final String desc;
  final int goal;
  final int reward;
  final String iconKind; // flag | swords | island | trophy | crown
  const QuestDef(this.id, this.title, this.desc, this.goal, this.reward, this.iconKind);
}

/// Stage-based World Conquest missions.
const List<QuestDef> kQuests = [
  QuestDef('m_country1', 'Conquer 1 Country', 'Defeat all rivals or reach 75% area', 1, 150, 'flag'),
  QuestDef('m_kills', 'Defeat 3 Rivals', 'Cut exposed rival trails', 3, 200, 'swords'),
  QuestDef('m_area', 'Cover 50% of a Country', 'Expand across half the map', 50, 220, 'island'),
  QuestDef('m_country3', 'Conquer 3 Countries', 'Advance through continent stages', 3, 300, 'trophy'),
  QuestDef('m_continent', 'Conquer 1 Continent', 'Clear every country stage in a continent', 1, 500, 'crown'),
];

class PlayerProfile extends ChangeNotifier {
  static const _storageKey = 'apex_io_global_v4';
  static const int objectiveChestReward = 350;

  String name = 'KAI';
  int colorIdx = 0; // Sky Blue
  String skinId = 'fox';
  String patternId = 'gloss';
  String trailId = 'ribbon';

  /// Global real-world database & persistent ownership manager (attached on boot).
  WorldDatabase? worldDb;
  ConquestManager? conquest;
  Map<String, dynamic>? _pendingConquestJson;

  /// Legacy stage fallback pointers (kept synchronized when worldDb isn't attached).
  String? activeContinentId = 'north_america';
  String? activeCountryId = 'usa';

  int coins = 600;
  int xp = 0;
  double bestPct = 0.0;
  int totalWins = 0;
  int totalElims = 0;
  bool muted = false;
  bool chestClaimed = false;

  /// Starter collection (12/25 unlocked).
  Set<String> ownedSkins = {
    'fox', 'wolf', 'tiger', 'panda',
    'dragon', 'knight', 'ghost', 'rocket',
    'hammer', 'avocado', 'sword', 'tree',
  };
  Set<String> ownedPatterns = {'gloss', 'stripes'};
  Set<String> ownedTrails = {'ribbon'};

  Set<String> conqueredCountries = {};
  Set<String> conqueredContinents = {};

  Set<String> claimedQuests = {};
  Map<String, int> questProgress = {
    'm_country1': 0,
    'm_kills': 0,
    'm_area': 0,
    'm_country3': 0,
    'm_continent': 0,
  };

  void attachWorldDatabase(WorldDatabase db, {double unlockThresholdPct = 75.0}) {
    worldDb = db;
    conquest = ConquestManager(db, unlockThresholdPct: unlockThresholdPct);
    if (_pendingConquestJson != null) {
      conquest!.loadJson(_pendingConquestJson);
      _pendingConquestJson = null;
    }
    conqueredCountries = conquest!.conqueredCountries;
    activeContinentId = conquest!.selectedContinentId;
    activeCountryId = conquest!.selectedCountryId;
    syncMissionSnapshots();
  }

  int get level => (xp ~/ 100) + 1;
  double get levelProgress => (xp % 100) / 100.0;

  CountryRecord? get currentCountryRecord {
    final cm = conquest;
    final db = worldDb;
    if (cm == null || db == null) return null;
    return db.countryById(cm.selectedCountryId) ?? db.countriesInContinent('north_america').first;
  }

  ContinentRecord? get currentContinentRecord {
    final c = currentCountryRecord;
    final db = worldDb;
    if (c == null || db == null) return null;
    return db.continentById(c.continentId);
  }

  bool get needsContinentPick => false;

  WorldBiome biomeForId(String id) => kBiomes.firstWhere(
    (b) => b.id == id,
    orElse: () => kBiomes.first,
  );

  WorldBiome get biome {
    final cr = currentCountryRecord;
    if (cr != null) return biomeForId(cr.biomeId);
    return kBiomes.first;
  }

  EmpireColor get color => kEmpireColors[colorIdx.clamp(0, kEmpireColors.length - 1)];
  SkinDef get skin => kSkins.firstWhere((s) => s.id == skinId, orElse: () => kSkins.first);
  PatternDef get pattern => kPatterns.firstWhere((p) => p.id == patternId, orElse: () => kPatterns.first);
  TrailDef get trail => kTrails.firstWhere((t) => t.id == trailId, orElse: () => kTrails.first);

  int get totalCountriesConquered => conquest?.conqueredCountries.length ?? conqueredCountries.length;
  int get totalContinentsUnlocked => conquest?.unlockedContinents.length ?? 1;

  int get completedObjectivesCount => kQuests
      .where((q) => (questProgress[q.id] ?? 0) >= q.goal)
      .length;

  bool get hasClaimableQuest =>
      kQuests.any((q) => (questProgress[q.id] ?? 0) >= q.goal && !claimedQuests.contains(q.id)) ||
      (completedObjectivesCount >= kQuests.length && !chestClaimed);

  void syncMissionSnapshots() {
    final cCount = totalCountriesConquered;
    questProgress['m_country1'] = math.max(questProgress['m_country1'] ?? 0, cCount);
    questProgress['m_country3'] = math.max(questProgress['m_country3'] ?? 0, cCount);
    final unlockedOther = totalContinentsUnlocked >= 2 ? 1 : 0;
    questProgress['m_continent'] = math.max(questProgress['m_continent'] ?? 0, unlockedOther);
    questProgress['m_kills'] = math.max(questProgress['m_kills'] ?? 0, totalElims);
  }

  void grantContinentCosmetic(ContinentRecord cont) {
    if (cont.rewardId == null) return;
    if (cont.rewardType == 'skin') ownedSkins.add(cont.rewardId!);
    if (cont.rewardType == 'trail') ownedTrails.add(cont.rewardId!);
  }

  Future<void> load({SharedPreferences? prefsOverride}) async {
    try {
      final prefs = prefsOverride ?? await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      name = (map['name'] as String?) ?? name;
      colorIdx = (map['colorIdx'] as int?) ?? colorIdx;
      skinId = (map['skinId'] as String?) ?? skinId;
      patternId = (map['patternId'] as String?) ?? patternId;
      trailId = (map['trailId'] as String?) ?? trailId;
      activeContinentId = (map['activeContinentId'] as String?) ?? activeContinentId;
      activeCountryId = (map['activeCountryId'] as String?) ?? activeCountryId;
      coins = (map['coins'] as int?) ?? coins;
      xp = (map['xp'] as int?) ?? xp;
      bestPct = ((map['bestPct'] as num?) ?? bestPct).toDouble();
      totalWins = (map['totalWins'] as int?) ?? totalWins;
      totalElims = (map['totalElims'] as int?) ?? totalElims;
      muted = (map['muted'] as bool?) ?? muted;
      chestClaimed = (map['chestClaimed'] as bool?) ?? chestClaimed;
      if (map['ownedSkins'] is List) ownedSkins = Set<String>.from(map['ownedSkins'] as List);
      if (map['ownedPatterns'] is List) ownedPatterns = Set<String>.from(map['ownedPatterns'] as List);
      if (map['ownedTrails'] is List) ownedTrails = Set<String>.from(map['ownedTrails'] as List);
      if (map['claimedQuests'] is List) claimedQuests = Set<String>.from(map['claimedQuests'] as List);
      if (map['questProgress'] is Map) {
        (map['questProgress'] as Map).forEach((k, v) {
          questProgress[k.toString()] = (v as num).toInt();
        });
      }
      if (map['conquest'] is Map<String, dynamic>) {
        final cj = map['conquest'] as Map<String, dynamic>;
        if (conquest != null) {
          conquest!.loadJson(cj);
          conqueredCountries = conquest!.conqueredCountries;
          activeContinentId = conquest!.selectedContinentId;
          activeCountryId = conquest!.selectedCountryId;
        } else {
          _pendingConquestJson = cj;
        }
      }
      syncMissionSnapshots();
      notifyListeners();
    } catch (_) {}
  }

  /// Atomic snapshot persistence (writes single coherent JSON payload per save).
  Future<void> save({SharedPreferences? prefsOverride}) async {
    try {
      final prefs = prefsOverride ?? await SharedPreferences.getInstance();
      final conquestJson = conquest?.toJson() ?? _pendingConquestJson;
      final raw = jsonEncode({
        'schemaVersion': 4,
        'name': name,
        'colorIdx': colorIdx,
        'skinId': skinId,
        'patternId': patternId,
        'trailId': trailId,
        'activeContinentId': conquest?.selectedContinentId ?? activeContinentId,
        'activeCountryId': conquest?.selectedCountryId ?? activeCountryId,
        'coins': coins,
        'xp': xp,
        'bestPct': bestPct,
        'totalWins': totalWins,
        'totalElims': totalElims,
        'muted': muted,
        'chestClaimed': chestClaimed,
        'ownedSkins': ownedSkins.toList(),
        'ownedPatterns': ownedPatterns.toList(),
        'ownedTrails': ownedTrails.toList(),
        'claimedQuests': claimedQuests.toList(),
        'questProgress': questProgress,
        'conquest': ?conquestJson,
      });
      await prefs.setString(_storageKey, raw);
    } catch (_) {}
  }

  void notifyAndSave() {
    notifyListeners();
    save();
  }
}
