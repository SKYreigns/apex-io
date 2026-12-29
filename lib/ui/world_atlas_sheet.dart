import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/catalog.dart';
import '../data/conquest_manager.dart';
import '../data/ownership_mask.dart';
import '../data/world_database.dart';
import '../engine/game_engine.dart';
import 'theme.dart';
import 'widgets.dart';

/// Interactive Real-World Global Conquest Map backed by Natural Earth 50m (197 countries + Antarctica).
/// Supports smooth pan & zoom, actual shared-arc borders, persistent partial ownership fills,
/// continent area-weighted progress bars (75% unlock threshold), searchable country list
/// (keeps Singapore, Monaco, Malta, Vatican, etc. always accessible), and real neighbor links!
class WorldAtlasSheet extends StatefulWidget {
  final PlayerProfile profile;
  final GameEngine engine;
  final VoidCallback onClose;
  final ValueChanged<String> onPlayCountry;
  final String? initialCountryId;

  const WorldAtlasSheet({
    super.key,
    required this.profile,
    required this.engine,
    required this.onClose,
    required this.onPlayCountry,
    this.initialCountryId,
  });

  @override
  State<WorldAtlasSheet> createState() => _WorldAtlasSheetState();
}

class _WorldAtlasSheetState extends State<WorldAtlasSheet> {
  final TransformationController _tx = TransformationController();
  final TextEditingController _searchCtrl = TextEditingController();
  String? _selectedCountryId;
  String? _filterContinentId;
  bool _showSearch = false;
  double _currentZoom = 1.0;

  @override
  void initState() {
    super.initState();
    _selectedCountryId = widget.initialCountryId ?? widget.profile.conquest?.selectedCountryId;
    _tx.addListener(_onZoomChange);
  }

  void _onZoomChange() {
    final z = _tx.value.getMaxScaleOnAxis();
    if ((z - _currentZoom).abs() > 0.12 && mounted) {
      setState(() => _currentZoom = z);
    }
  }

  @override
  void dispose() {
    _tx.removeListener(_onZoomChange);
    _tx.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _selectAndFocus(CountryRecord country, Size mapSize) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedCountryId = country.id;
      _showSearch = false;
    });
    widget.profile.conquest?.selectedCountryId = country.id;
    widget.profile.conquest?.selectedContinentId = country.continentId;
    widget.profile.save();
  }

  void _focusContinent(ContinentRecord cont) {
    HapticFeedback.selectionClick();
    setState(() {
      _filterContinentId = cont.id;
    });
    // Pick a nice representative zoomed transform if map is rendered
    final db = widget.profile.worldDb;
    if (db == null) return;
    final list = db.countriesInContinent(cont.id);
    if (list.isNotEmpty) {
      final cm = widget.profile.conquest;
      final firstOpen = list.firstWhere(
        (c) => !(cm?.conqueredCountries.contains(c.id) ?? false),
        orElse: () => list.first,
      );
      setState(() => _selectedCountryId = firstOpen.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = widget.profile.worldDb;
    final cm = widget.profile.conquest;
    if (db == null || cm == null) {
      return Material(
        color: ApexColors.oceanBottom,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Colors.white),
              const SizedBox(height: 12),
              const Text('Loading World Atlas...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              JuiceButton(
                color: ApexColors.cream,
                shadowColor: ApexColors.navy,
                onTap: widget.onClose,
                child: const Text('BACK', style: TextStyle(color: ApexColors.navy)),
              ),
            ],
          ),
        ),
      );
    }

    final selected = _selectedCountryId != null ? db.countryById(_selectedCountryId!) : null;
    final conquestContinents = db.conquestContinents;

    return Material(
      color: ApexColors.oceanBottom,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Zoomable / Pannable Real-World Topology-Preserved Map
          LayoutBuilder(
            builder: (ctx, box) {
              final mapSize = Size(box.maxWidth, box.maxHeight);
              return InteractiveViewer(
                transformationController: _tx,
                minScale: 1.0,
                maxScale: 9.0,
                boundaryMargin: const EdgeInsets.all(140),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) {
                    final nx = d.localPosition.dx / mapSize.width;
                    final ny = d.localPosition.dy / mapSize.height;
                    final hit = db.hitTestWorld(nx, ny);
                    if (hit != null) {
                      _selectAndFocus(hit, mapSize);
                    } else if (_selectedCountryId != null) {
                      setState(() => _selectedCountryId = null);
                    }
                  },
                  child: Stack(
                    children: [
                      CustomPaint(
                        size: mapSize,
                        painter: _GlobalWorldMapPainter(
                          db: db,
                          conquest: cm,
                          selectedCountryId: _selectedCountryId,
                          zoom: _currentZoom,
                        ),
                      ),
                      // Small country clickable pins at medium/high zoom
                      for (final c in db.countries)
                        if (c.isSmall && _currentZoom >= 1.6)
                          Positioned(
                            left: c.cx * mapSize.width - 7,
                            top: c.cy * mapSize.height - 7,
                            child: GestureDetector(
                              onTap: () => _selectAndFocus(c, mapSize),
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: cm.conqueredCountries.contains(c.id)
                                      ? ApexColors.skyBlue
                                      : (cm.isCountryUnlocked(c.id) ? ApexColors.gold : const Color(0xFF94A3B8)),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: ApexColors.navy, width: 1.5),
                                ),
                              ),
                            ),
                          ),
                      // Non-overlapping continent labels at low zoom
                      if (_currentZoom < 2.2)
                        for (final cont in conquestContinents)
                          _buildContinentMapTag(cont, db, cm, mapSize),
                      // Antarctica label (separate non-conquest 7th continent)
                      if (_currentZoom < 2.6)
                        Positioned(
                          left: mapSize.width * 0.42,
                          top: mapSize.height * 0.90,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: ApexColors.cream.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: ApexColors.navy, width: 1.2),
                            ),
                            child: const Text(
                              'ANTARCTICA • Polar Landmark',
                              style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: ApexColors.navySoft),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),

          // Top HUD Bar
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      BackSquareButton(onTap: widget.onClose),
                      const SizedBox(width: 8),
                      const NavyPill(
                        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Text('WORLD MAP', style: TextStyle(fontSize: 15, letterSpacing: 0.6)),
                      ),
                      const SizedBox(width: 8),
                      FrostedPill(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Text(
                          '${cm.conqueredCountries.length}/${db.countries.length} Countries • ${cm.globalCompletionPct.toStringAsFixed(1)}%',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: ApexColors.navy),
                        ),
                      ),
                      const Spacer(),
                      JuiceButton(
                        height: 40,
                        radius: 13,
                        color: _showSearch ? ApexColors.gold : ApexColors.cream,
                        shadowColor: const Color(0xFFCCB9A0),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        onTap: () => setState(() => _showSearch = !_showSearch),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.search_rounded, color: ApexColors.navy, size: 19),
                            SizedBox(width: 4),
                            Text('COUNTRIES', style: TextStyle(fontSize: 10.5, color: ApexColors.navy)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      CoinPill(coins: widget.profile.coins),
                    ],
                  ),
                  const Spacer(),
                  // Compact Continent Progress Strip (bottom)
                  if (!_showSearch)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final cont in conquestContinents)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _ContinentChip(
                                cont: cont,
                                pct: cm.continentCompletionPct(cont.id),
                                conquered: cm.conqueredCountInContinent(cont.id),
                                unlocked: cm.isContinentUnlocked(cont.id),
                                active: _filterContinentId == cont.id,
                                onTap: () => _focusContinent(cont),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Right-Side Country Detail Card
          if (selected != null && !_showSearch)
            SafeArea(
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 14, top: 62, bottom: 68),
                  child: _CountryDetailCard(
                    db: db,
                    cm: cm,
                    country: selected,
                    onClose: () => setState(() => _selectedCountryId = null),
                    onSelectNeighbor: (n) => setState(() => _selectedCountryId = n.id),
                    onEnterCountry: () => widget.onPlayCountry(selected.id),
                  ),
                ),
              ),
            ),

          // Searchable Country List Drawer (ensures ALL 197 incl. small countries are 1 tap away!)
          if (_showSearch)
            SafeArea(
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  width: 340,
                  margin: const EdgeInsets.fromLTRB(0, 62, 14, 14),
                  padding: const EdgeInsets.all(14),
                  decoration: apexCardDecoration(color: ApexColors.cream, radius: 22),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 38,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: ApexColors.ivory,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: ApexColors.navy, width: 2),
                              ),
                              child: TextField(
                                controller: _searchCtrl,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: ApexColors.navy),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  hintText: 'Search 197 countries (e.g. Singapore)...',
                                  hintStyle: TextStyle(fontSize: 11.5, color: ApexColors.muted),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            onPressed: () => setState(() => _showSearch = false),
                            icon: const Icon(Icons.close_rounded, color: ApexColors.navy),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _searchFilterPill('ALL', null),
                            for (final cont in conquestContinents) ...[
                              const SizedBox(width: 4),
                              _searchFilterPill(cont.name.split(' ').first, cont.id),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            final hits = db.searchCountries(_searchCtrl.text, continentId: _filterContinentId);
                            return ListView.separated(
                              itemCount: hits.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 5),
                              itemBuilder: (_, i) {
                                final c = hits[i];
                                final unlocked = cm.isCountryUnlocked(c.id);
                                final pct = cm.countryPermanentPct(c.id);
                                final won = cm.conqueredCountries.contains(c.id);
                                return GestureDetector(
                                  onTap: () => _selectAndFocus(c, const Size(1280, 720)),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: won
                                          ? const Color(0xFFDFF0FF)
                                          : (unlocked ? ApexColors.ivory : const Color(0xFFE7E8EC)),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: won ? ApexColors.skyBlue : ApexColors.navy,
                                        width: won ? 2.2 : 1.5,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Text(c.flagEmoji, style: const TextStyle(fontSize: 18)),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                c.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: ApexColors.navy),
                                              ),
                                              Text(
                                                '${db.continentById(c.continentId)?.name ?? ''} • ${c.difficultyLabel}',
                                                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: ApexColors.muted),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (!unlocked)
                                          const Icon(Icons.lock_rounded, size: 15, color: ApexColors.muted)
                                        else
                                          Text(
                                            '${pct.toStringAsFixed(0)}%',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w900,
                                              color: won ? ApexColors.skyBlueDeep : ApexColors.navy,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _searchFilterPill(String label, String? contId) {
    final active = _filterContinentId == contId;
    return GestureDetector(
      onTap: () => setState(() => _filterContinentId = contId),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? ApexColors.navy : ApexColors.ivory,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ApexColors.navy, width: 1.5),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: active ? Colors.white : ApexColors.navy),
        ),
      ),
    );
  }

  Widget _buildContinentMapTag(
    ContinentRecord cont,
    WorldDatabase db,
    ConquestManager cm,
    Size mapSize,
  ) {
    final pos = switch (cont.id) {
      'north_america' => const Offset(0.19, 0.25),
      'south_america' => const Offset(0.28, 0.63),
      'europe' => const Offset(0.50, 0.20),
      'africa' => const Offset(0.52, 0.50),
      'asia' => const Offset(0.73, 0.25),
      'oceania' => const Offset(0.82, 0.65),
      _ => const Offset(0.5, 0.9),
    };
    final unlocked = cm.isContinentUnlocked(cont.id);
    final pct = cm.continentCompletionPct(cont.id);

    return Positioned(
      left: (pos.dx * mapSize.width - 52).clamp(4, math.max(4, mapSize.width - 110)),
      top: (pos.dy * mapSize.height - 14).clamp(52, math.max(52, mapSize.height - 90)),
      child: GestureDetector(
        onTap: () => _focusContinent(cont),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: unlocked ? ApexColors.cream.withValues(alpha: 0.92) : const Color(0xFFD5DCE4).withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: ApexColors.navy, width: 1.6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!unlocked)
                const Padding(
                  padding: EdgeInsets.only(right: 3),
                  child: Icon(Icons.lock_rounded, size: 10, color: ApexColors.navySoft),
                ),
              Text(
                '${cont.name.split(' ').first} ${pct.toStringAsFixed(0)}%',
                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: ApexColors.navy),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinentChip extends StatelessWidget {
  final ContinentRecord cont;
  final double pct;
  final int conquered;
  final bool unlocked;
  final bool active;
  final VoidCallback onTap;

  const _ContinentChip({
    required this.cont,
    required this.pct,
    required this.conquered,
    required this.unlocked,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final thresh = cont.unlockThresholdPct.round();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: unlocked
              ? (active ? ApexColors.goldLight : ApexColors.cream)
              : const Color(0xFFD8DFE6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? ApexColors.goldDeep : ApexColors.navy,
            width: active ? 2.4 : 1.8,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!unlocked) const Icon(Icons.lock_rounded, size: 11, color: ApexColors.navySoft),
                if (!unlocked) const SizedBox(width: 3),
                Text(
                  '${cont.name}  $conquered/${cont.countryCount}',
                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: ApexColors.navy),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 64,
                  height: 6,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      color: ApexColors.navySoft,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: (pct / 100.0).clamp(0.0, 1.0),
                        child: Container(color: pct >= thresh ? ApexColors.mint : ApexColors.skyBlue),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '${pct.toStringAsFixed(0)}% / $thresh%',
                  style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: ApexColors.navySoft),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CountryDetailCard extends StatelessWidget {
  final WorldDatabase db;
  final ConquestManager cm;
  final CountryRecord country;
  final VoidCallback onClose;
  final ValueChanged<CountryRecord> onSelectNeighbor;
  final VoidCallback onEnterCountry;

  const _CountryDetailCard({
    required this.db,
    required this.cm,
    required this.country,
    required this.onClose,
    required this.onSelectNeighbor,
    required this.onEnterCountry,
  });

  @override
  Widget build(BuildContext context) {
    final cont = db.continentById(country.continentId);
    final unlocked = cm.isCountryUnlocked(country.id);
    final pct = cm.countryPermanentPct(country.id);
    final won = cm.conqueredCountries.contains(country.id);
    final mask = cm.getOrCreateMask(country.id);
    final neighbors = country.neighbors
        .map((id) => db.countryById(id))
        .whereType<CountryRecord>()
        .toList();

    return Container(
      width: 300,
      padding: const EdgeInsets.all(14),
      decoration: apexCardDecoration(color: ApexColors.cream, radius: 22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(country.flagEmoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        country.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: ApexColors.navy),
                      ),
                      Text(
                        '${cont?.name ?? ''} • ${country.difficultyLabel} (${country.botCount} bots)',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: ApexColors.navySoft),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onClose,
                  child: const Icon(Icons.close_rounded, color: ApexColors.navy, size: 22),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Exact normalized local country silhouette + persistent ownership overlay!
            Container(
              height: 86,
              width: double.infinity,
              decoration: BoxDecoration(
                color: ApexColors.oceanTop.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ApexColors.navy, width: 1.8),
              ),
              child: CustomPaint(
                painter: _CountrySilhouettePreviewPainter(
                  db: db,
                  countryId: country.id,
                  mask: mask,
                  won: won,
                  unlocked: unlocked,
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Permanent ownership progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 14,
                decoration: BoxDecoration(
                  color: ApexColors.creamDeep,
                  border: Border.all(color: ApexColors.navy, width: 1.8),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: (pct / 100.0).clamp(0.0, 1.0),
                  child: Container(color: won ? ApexColors.mint : ApexColors.skyBlue),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              won
                  ? '100% CONQUERED • Replay for repeat-capture coins'
                  : '${pct.toStringAsFixed(1)}% owned • ${(100 - pct).clamp(0, 100).toStringAsFixed(1)}% remaining',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: ApexColors.navy),
            ),
            if (neighbors.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('NEIGHBORS', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: ApexColors.muted)),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 5,
                runSpacing: 4,
                children: neighbors.take(5).map((n) {
                  return GestureDetector(
                    onTap: () => onSelectNeighbor(n),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: cm.conqueredCountries.contains(n.id) ? const Color(0xFFDFF0FF) : ApexColors.ivory,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: ApexColors.navy, width: 1.4),
                      ),
                      child: Text(
                        '${n.flagEmoji} ${n.name}',
                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: ApexColors.navy),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 10),
            if (!unlocked)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE7E8EC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ApexColors.navy, width: 1.6),
                ),
                child: Text(
                  'Locked: Reach 75% in the previous continent to unlock ${cont?.name ?? ''}.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: ApexColors.navySoft),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: JuiceButton(
                  height: 44,
                  radius: 14,
                  color: won ? ApexColors.skyBlue : ApexColors.mint,
                  shadowColor: won ? ApexColors.skyBlueDeep : ApexColors.mintDeep,
                  onTap: onEnterCountry,
                  child: Text(
                    won ? 'REPLAY COUNTRY' : (pct > 0 ? 'CONTINUE COUNTRY' : 'ENTER COUNTRY'),
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CountrySilhouettePreviewPainter extends CustomPainter {
  final WorldDatabase db;
  final String countryId;
  final CountryOwnershipMask mask;
  final bool won;
  final bool unlocked;

  _CountrySilhouettePreviewPainter({
    required this.db,
    required this.countryId,
    required this.mask,
    required this.won,
    required this.unlocked,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = db.buildLocalArenaPath(countryId, size);
    canvas.save();
    canvas.translate(0, 3);
    canvas.drawPath(path, Paint()..color = ApexColors.navy.withValues(alpha: 0.25));
    canvas.restore();

    final baseFill = won
        ? ApexColors.skyBlue
        : (unlocked ? ApexColors.neutralGrass : const Color(0xFFB7C3B6));
    canvas.drawPath(path, Paint()..color = baseFill);

    // Draw ACTUAL captured bitset cells clipped to the country silhouette!
    if (!won && mask.ownedCount > 0) {
      canvas.save();
      canvas.clipPath(path);
      final cw = size.width / CountryOwnershipMask.maskW;
      final ch = size.height / CountryOwnershipMask.maskH;
      final p = Paint()..color = ApexColors.skyBlue;
      for (var y = 0; y < CountryOwnershipMask.maskH; y++) {
        for (var x = 0; x < CountryOwnershipMask.maskW; x++) {
          if (mask.getBit(x, y)) {
            canvas.drawRect(Rect.fromLTWH(x * cw, y * ch, cw + 0.6, ch + 0.6), p);
          }
        }
      }
      canvas.restore();
    }

    canvas.drawPath(
      path,
      Paint()..style = PaintingStyle.stroke..strokeWidth = 2.0..color = ApexColors.navy,
    );
  }

  @override
  bool shouldRepaint(covariant _CountrySilhouettePreviewPainter old) =>
      old.countryId != countryId || old.won != won || old.mask.ownedCount != mask.ownedCount;
}

class _GlobalWorldMapPainter extends CustomPainter {
  final WorldDatabase db;
  final ConquestManager conquest;
  final String? selectedCountryId;
  final double zoom;

  _GlobalWorldMapPainter({
    required this.db,
    required this.conquest,
    this.selectedCountryId,
    required this.zoom,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sea = const RadialGradient(
      center: Alignment.center,
      radius: 0.95,
      colors: [ApexColors.oceanTop, ApexColors.oceanBottom],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..shader = sea);

    // Antarctica (separate 7th non-conquest polar continent)
    final antPath = db.buildAntarcticaPath(size);
    canvas.drawPath(antPath, Paint()..color = const Color(0xFFEAF3F8));
    canvas.drawPath(
      antPath,
      Paint()..style = PaintingStyle.stroke..strokeWidth = (1.2 / zoom).clamp(0.4, 1.5)..color = const Color(0xFF9EB5C4),
    );

    final borderW = (1.2 / math.sqrt(zoom)).clamp(0.35, 1.3);
    final unlockedConts = conquest.unlockedContinents;

    for (final c in db.countries) {
      final path = db.buildWorldPath(c.id, size);
      final unlocked = unlockedConts.contains(c.continentId);
      final won = conquest.conqueredCountries.contains(c.id);
      final pct = conquest.countryPermanentPct(c.id);
      final selected = c.id == selectedCountryId;

      final fillColor = won
          ? ApexColors.skyBlue
          : (!unlocked
              ? const Color(0xFFB5C1B4)
              : (selected ? ApexColors.goldLight : ApexColors.neutralGrass));
      canvas.drawPath(path, Paint()..color = fillColor);

      // Actual persistent captured portion inside partially conquered countries!
      if (!won && pct > 0.05) {
        final b = path.getBounds();
        if (!b.isEmpty) {
          final mask = conquest.getOrCreateMask(c.id);
          canvas.save();
          canvas.clipPath(path);
          final cw = b.width / CountryOwnershipMask.maskW;
          final ch = b.height / CountryOwnershipMask.maskH;
          final paint = Paint()..color = ApexColors.skyBlue;
          for (var y = 0; y < CountryOwnershipMask.maskH; y += 2) {
            for (var x = 0; x < CountryOwnershipMask.maskW; x += 2) {
              if (mask.getBit(x, y) || mask.getBit(x + 1, y) || mask.getBit(x, y + 1)) {
                canvas.drawRect(Rect.fromLTWH(b.left + x * cw, b.top + y * ch, cw * 2 + 0.5, ch * 2 + 0.5), paint);
              }
            }
          }
          canvas.restore();
        }
      }

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = selected ? (2.8 / math.sqrt(zoom)).clamp(0.8, 3.0) : borderW
          ..color = selected ? ApexColors.goldDeep : ApexColors.navy.withValues(alpha: unlocked ? 0.65 : 0.35),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GlobalWorldMapPainter old) =>
      old.selectedCountryId != selectedCountryId ||
      old.conquest.conqueredCountries.length != conquest.conqueredCountries.length ||
      (old.zoom - zoom).abs() > 0.2;
}
