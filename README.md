# APEX.IO — World Conquest Edition

A native **Flutter Android** territory-conquest game with a sunlit tabletop World Atlas aesthetic, smooth rounded 3D-extruded clay territories, bespoke skins, seamless tile patterns, animated ribbon trails, active thumb abilities, and campaign conquest bonuses.

## Features
- **Illustrated World Atlas:** 6 stylized continents (*North America*, *South America*, *Europe*, *Africa*, *Asia*, *Oceania*) with turquoise coastal halos, beaches, snow-capped mountains, pine forests, animated ocean waves, and 4 selectable biomes (*Sunlit Atlas*, *Coral Isles*, *Arctic Frost*, *Imperial Dusk*).
- **Smooth 3D Territories:** Boundary edge chaining + Chaikin corner-rounding turns every empire into glossy, beveled 3D islands with zero pixel stair-stepping.
- **Armory & Skins:** 10 bespoke skins, 6 seamless territory patterns, 6 animated ribbon trails, and 8 empire colors with a live animated 3D podium preview.
- **Active Abilities:** Ergonomic circular thumb controls with radial cooldown arcs for **Boost** (`Space`), **Frost EMP** (`Q`), **Aegis Shield** (`E`), and **Warp Recall** (`R`).
- **Modes & Progression:** **Classic**, **Blitz 90s**, and **Crown 35%** with 7 smart AI rivals, Gold Capital Beacons, continent control bonuses, Apex Coins, Quests, and persistent saves via `shared_preferences`.

## Building the APK & Play Store AAB
Every push to `main` automatically runs `.github/workflows/build-android.yml` to build and upload:
- **`apex-io-release-apk`** (`app-release.apk` — install directly on Android)
- **`apex-io-playstore-aab`** (`app-release.aab` — ready for Google Play Console)

### Local build
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```
