import 'dart:ui';

/// Hand-crafted stylized World Atlas continent geometry (6 real-world continents)
/// normalized in 0..1 space, plus authentic country landmass silhouettes used
/// both on the Continent Stage Map and as the ACTUAL playable arena boundary!
class ContinentShape {
  final String continentId;
  final String label;
  final Offset labelPos;
  final List<Offset> points;
  final List<Offset> mountains;
  final List<Offset> trees;

  const ContinentShape({
    required this.continentId,
    required this.label,
    required this.labelPos,
    required this.points,
    this.mountains = const [],
    this.trees = const [],
  });

  Path buildSmoothPath(Size world) {
    final pts = points.map((p) => Offset(p.dx * world.width, p.dy * world.height)).toList();
    return chaikinClosed(pts, iterations: 2);
  }
}

/// Generates a smooth closed Bezier/Chaikin polygon path from control points.
Path chaikinClosed(List<Offset> pts, {int iterations = 2}) {
  var current = pts;
  for (var it = 0; it < iterations; it++) {
    final next = <Offset>[];
    for (var i = 0; i < current.length; i++) {
      final a = current[i];
      final b = current[(i + 1) % current.length];
      next.add(Offset(a.dx * 0.75 + b.dx * 0.25, a.dy * 0.75 + b.dy * 0.25));
      next.add(Offset(a.dx * 0.25 + b.dx * 0.75, a.dy * 0.25 + b.dy * 0.75));
    }
    current = next;
  }
  final path = Path();
  if (current.isEmpty) return path;
  path.moveTo(current.first.dx, current.first.dy);
  for (var i = 1; i < current.length; i++) {
    path.lineTo(current[i].dx, current[i].dy);
  }
  path.close();
  return path;
}

/// The 6 real-world stylized continents on the World Conquest Atlas.
const List<ContinentShape> kContinents = [
  // North America
  ContinentShape(
    continentId: 'namerica',
    label: 'NORTH AMERICA',
    labelPos: Offset(0.20, 0.34),
    points: [
      Offset(0.08, 0.20), Offset(0.16, 0.14), Offset(0.27, 0.16),
      Offset(0.33, 0.23), Offset(0.34, 0.34), Offset(0.28, 0.43),
      Offset(0.25, 0.50), Offset(0.20, 0.51), Offset(0.14, 0.43),
      Offset(0.09, 0.33), Offset(0.06, 0.26),
    ],
    mountains: [Offset(0.14, 0.26), Offset(0.16, 0.32), Offset(0.19, 0.38)],
    trees: [
      Offset(0.23, 0.22), Offset(0.26, 0.27), Offset(0.28, 0.32),
      Offset(0.21, 0.29), Offset(0.24, 0.39),
    ],
  ),

  // Greenland (decorative Arctic landmass grouped visually with North America)
  ContinentShape(
    continentId: 'namerica',
    label: '',
    labelPos: Offset(0.37, 0.16),
    points: [
      Offset(0.33, 0.12), Offset(0.39, 0.10), Offset(0.43, 0.15),
      Offset(0.41, 0.21), Offset(0.35, 0.22), Offset(0.32, 0.17),
    ],
    mountains: [Offset(0.37, 0.15)],
  ),

  // South America
  ContinentShape(
    continentId: 'samerica',
    label: 'SOUTH AMERICA',
    labelPos: Offset(0.29, 0.70),
    points: [
      Offset(0.22, 0.55), Offset(0.30, 0.54), Offset(0.36, 0.60),
      Offset(0.38, 0.69), Offset(0.34, 0.79), Offset(0.29, 0.89),
      Offset(0.24, 0.89), Offset(0.22, 0.79), Offset(0.19, 0.66),
    ],
    mountains: [Offset(0.23, 0.64), Offset(0.25, 0.73), Offset(0.26, 0.82)],
    trees: [
      Offset(0.30, 0.61), Offset(0.33, 0.65), Offset(0.31, 0.70),
      Offset(0.34, 0.73),
    ],
  ),

  // Europe
  ContinentShape(
    continentId: 'europe',
    label: 'EUROPE',
    labelPos: Offset(0.50, 0.28),
    points: [
      Offset(0.44, 0.20), Offset(0.50, 0.15), Offset(0.57, 0.18),
      Offset(0.59, 0.27), Offset(0.56, 0.37), Offset(0.49, 0.39),
      Offset(0.43, 0.36), Offset(0.42, 0.29),
    ],
    mountains: [Offset(0.51, 0.29), Offset(0.54, 0.24)],
    trees: [Offset(0.47, 0.23), Offset(0.52, 0.22), Offset(0.46, 0.32)],
  ),

  // Africa
  ContinentShape(
    continentId: 'africa',
    label: 'AFRICA',
    labelPos: Offset(0.52, 0.61),
    points: [
      Offset(0.43, 0.44), Offset(0.52, 0.42), Offset(0.60, 0.46),
      Offset(0.64, 0.55), Offset(0.60, 0.67), Offset(0.57, 0.80),
      Offset(0.51, 0.85), Offset(0.47, 0.77), Offset(0.45, 0.64),
      Offset(0.40, 0.55),
    ],
    mountains: [Offset(0.57, 0.57), Offset(0.58, 0.64)],
    trees: [Offset(0.48, 0.58), Offset(0.52, 0.65), Offset(0.50, 0.74)],
  ),

  // Madagascar (paired with Africa)
  ContinentShape(
    continentId: 'africa',
    label: '',
    labelPos: Offset(0.65, 0.76),
    points: [
      Offset(0.64, 0.70), Offset(0.67, 0.70), Offset(0.67, 0.79),
      Offset(0.64, 0.80),
    ],
  ),

  // Asia
  ContinentShape(
    continentId: 'asia',
    label: 'ASIA',
    labelPos: Offset(0.73, 0.34),
    points: [
      Offset(0.60, 0.19), Offset(0.70, 0.14), Offset(0.83, 0.16),
      Offset(0.92, 0.24), Offset(0.93, 0.35), Offset(0.87, 0.46),
      Offset(0.80, 0.53), Offset(0.72, 0.53), Offset(0.66, 0.49),
      Offset(0.61, 0.41), Offset(0.60, 0.31),
    ],
    mountains: [
      Offset(0.71, 0.39), Offset(0.75, 0.37), Offset(0.82, 0.26),
    ],
    trees: [
      Offset(0.67, 0.25), Offset(0.74, 0.23), Offset(0.86, 0.29),
      Offset(0.83, 0.39),
    ],
  ),

  // Oceania
  ContinentShape(
    continentId: 'oceania',
    label: 'OCEANIA',
    labelPos: Offset(0.81, 0.73),
    points: [
      Offset(0.72, 0.64), Offset(0.80, 0.60), Offset(0.89, 0.64),
      Offset(0.92, 0.74), Offset(0.87, 0.82), Offset(0.76, 0.82),
      Offset(0.71, 0.74),
    ],
    mountains: [Offset(0.86, 0.73), Offset(0.78, 0.70)],
    trees: [Offset(0.76, 0.67), Offset(0.83, 0.66)],
  ),

  // New Zealand (paired with Oceania)
  ContinentShape(
    continentId: 'oceania',
    label: '',
    labelPos: Offset(0.94, 0.84),
    points: [
      Offset(0.92, 0.81), Offset(0.96, 0.80), Offset(0.96, 0.87),
      Offset(0.93, 0.88),
    ],
  ),
];

/// Decorative sea-lanes / flight arcs between continents.
const List<(Offset, Offset)> kWorldRoads = [
  (Offset(0.32, 0.34), Offset(0.43, 0.29)),
  (Offset(0.26, 0.50), Offset(0.27, 0.56)),
  (Offset(0.51, 0.38), Offset(0.51, 0.44)),
  (Offset(0.58, 0.29), Offset(0.63, 0.30)),
  (Offset(0.77, 0.52), Offset(0.80, 0.61)),
];

/// Stylized small coastal islets scattered across the ocean.
const List<Offset> kOceanIslets = [
  Offset(0.11, 0.57),
  Offset(0.14, 0.66),
  Offset(0.39, 0.50),
  Offset(0.41, 0.82),
  Offset(0.68, 0.60),
  Offset(0.92, 0.51),
];

/// Stylized playable silhouette polygons for each country (normalized in 0.12..0.88
/// so every country has comfortable coastal margin inside the 16:9 arena).
const Map<String, List<Offset>> kCountrySilhouettes = {
  // === NORTH AMERICA ===
  'canada': [
    Offset(0.12, 0.32), Offset(0.26, 0.16), Offset(0.48, 0.14), Offset(0.72, 0.18),
    Offset(0.86, 0.30), Offset(0.84, 0.54), Offset(0.72, 0.72), Offset(0.54, 0.74),
    Offset(0.40, 0.80), Offset(0.22, 0.78), Offset(0.14, 0.60),
  ],
  'usa': [
    Offset(0.12, 0.24), Offset(0.36, 0.20), Offset(0.66, 0.20), Offset(0.88, 0.28),
    Offset(0.86, 0.52), Offset(0.74, 0.76), Offset(0.62, 0.70), Offset(0.48, 0.78),
    Offset(0.30, 0.74), Offset(0.14, 0.62), Offset(0.10, 0.42),
  ],
  'mexico': [
    Offset(0.16, 0.18), Offset(0.40, 0.18), Offset(0.58, 0.34), Offset(0.82, 0.48),
    Offset(0.86, 0.68), Offset(0.68, 0.82), Offset(0.46, 0.76), Offset(0.32, 0.58),
    Offset(0.14, 0.38),
  ],
  'cuba': [
    Offset(0.12, 0.56), Offset(0.28, 0.32), Offset(0.52, 0.26), Offset(0.74, 0.36),
    Offset(0.88, 0.50), Offset(0.78, 0.68), Offset(0.54, 0.72), Offset(0.30, 0.66),
    Offset(0.16, 0.70),
  ],

  // === SOUTH AMERICA ===
  'brazil': [
    Offset(0.24, 0.16), Offset(0.48, 0.14), Offset(0.76, 0.28), Offset(0.86, 0.48),
    Offset(0.72, 0.72), Offset(0.56, 0.86), Offset(0.38, 0.76), Offset(0.22, 0.58),
    Offset(0.16, 0.36),
  ],
  'argentina': [
    Offset(0.34, 0.14), Offset(0.64, 0.18), Offset(0.76, 0.42), Offset(0.66, 0.66),
    Offset(0.56, 0.88), Offset(0.40, 0.84), Offset(0.30, 0.60), Offset(0.26, 0.34),
  ],
  'peru': [
    Offset(0.22, 0.16), Offset(0.52, 0.16), Offset(0.72, 0.36), Offset(0.80, 0.62),
    Offset(0.66, 0.84), Offset(0.42, 0.76), Offset(0.26, 0.52), Offset(0.18, 0.32),
  ],
  'colombia': [
    Offset(0.26, 0.16), Offset(0.56, 0.16), Offset(0.78, 0.34), Offset(0.82, 0.58),
    Offset(0.68, 0.80), Offset(0.42, 0.84), Offset(0.22, 0.64), Offset(0.18, 0.38),
  ],

  // === EUROPE ===
  'uk': [
    Offset(0.36, 0.14), Offset(0.58, 0.18), Offset(0.66, 0.38), Offset(0.76, 0.60),
    Offset(0.70, 0.80), Offset(0.44, 0.84), Offset(0.24, 0.74), Offset(0.30, 0.52),
    Offset(0.28, 0.30),
  ],
  'france': [
    Offset(0.30, 0.16), Offset(0.60, 0.18), Offset(0.80, 0.36), Offset(0.80, 0.66),
    Offset(0.62, 0.82), Offset(0.34, 0.82), Offset(0.18, 0.60), Offset(0.20, 0.34),
  ],
  'spain': [
    Offset(0.14, 0.24), Offset(0.46, 0.16), Offset(0.78, 0.24), Offset(0.86, 0.50),
    Offset(0.74, 0.78), Offset(0.42, 0.84), Offset(0.16, 0.72), Offset(0.12, 0.46),
  ],
  'italy': [
    Offset(0.22, 0.16), Offset(0.48, 0.14), Offset(0.62, 0.36), Offset(0.78, 0.60),
    Offset(0.82, 0.82), Offset(0.58, 0.84), Offset(0.44, 0.62), Offset(0.30, 0.40),
    Offset(0.18, 0.28),
  ],
  'germany': [
    Offset(0.28, 0.16), Offset(0.56, 0.14), Offset(0.78, 0.28), Offset(0.80, 0.56),
    Offset(0.72, 0.80), Offset(0.44, 0.84), Offset(0.20, 0.70), Offset(0.18, 0.42),
  ],

  // === AFRICA ===
  'egypt': [
    Offset(0.18, 0.20), Offset(0.56, 0.18), Offset(0.82, 0.24), Offset(0.84, 0.58),
    Offset(0.76, 0.82), Offset(0.24, 0.82), Offset(0.16, 0.56),
  ],
  'kenya': [
    Offset(0.28, 0.14), Offset(0.64, 0.16), Offset(0.82, 0.40), Offset(0.78, 0.72),
    Offset(0.56, 0.86), Offset(0.28, 0.74), Offset(0.18, 0.46),
  ],
  'south_africa': [
    Offset(0.18, 0.30), Offset(0.48, 0.18), Offset(0.80, 0.26), Offset(0.86, 0.54),
    Offset(0.70, 0.80), Offset(0.40, 0.86), Offset(0.16, 0.70), Offset(0.14, 0.50),
  ],
  'nigeria': [
    Offset(0.16, 0.22), Offset(0.52, 0.16), Offset(0.82, 0.26), Offset(0.84, 0.58),
    Offset(0.68, 0.82), Offset(0.36, 0.80), Offset(0.14, 0.62),
  ],
  'morocco': [
    Offset(0.28, 0.18), Offset(0.64, 0.16), Offset(0.84, 0.34), Offset(0.78, 0.62),
    Offset(0.56, 0.82), Offset(0.22, 0.84), Offset(0.16, 0.60), Offset(0.24, 0.38),
  ],

  // === ASIA ===
  'india': [
    Offset(0.36, 0.12), Offset(0.60, 0.16), Offset(0.78, 0.32), Offset(0.84, 0.48),
    Offset(0.66, 0.64), Offset(0.52, 0.88), Offset(0.36, 0.68), Offset(0.18, 0.48),
    Offset(0.24, 0.28),
  ],
  'japan': [
    Offset(0.62, 0.14), Offset(0.82, 0.22), Offset(0.78, 0.46), Offset(0.62, 0.66),
    Offset(0.36, 0.82), Offset(0.18, 0.72), Offset(0.28, 0.52), Offset(0.48, 0.34),
  ],
  'thailand': [
    Offset(0.30, 0.14), Offset(0.62, 0.18), Offset(0.78, 0.38), Offset(0.66, 0.58),
    Offset(0.58, 0.86), Offset(0.38, 0.82), Offset(0.32, 0.58), Offset(0.20, 0.36),
  ],
  'china': [
    Offset(0.12, 0.30), Offset(0.38, 0.16), Offset(0.70, 0.16), Offset(0.88, 0.32),
    Offset(0.84, 0.60), Offset(0.64, 0.80), Offset(0.36, 0.82), Offset(0.14, 0.64),
  ],
  'south_korea': [
    Offset(0.34, 0.14), Offset(0.64, 0.18), Offset(0.76, 0.44), Offset(0.68, 0.74),
    Offset(0.44, 0.86), Offset(0.24, 0.70), Offset(0.26, 0.38),
  ],

  // === OCEANIA ===
  'australia': [
    Offset(0.14, 0.32), Offset(0.38, 0.16), Offset(0.66, 0.16), Offset(0.86, 0.34),
    Offset(0.88, 0.64), Offset(0.70, 0.82), Offset(0.42, 0.82), Offset(0.16, 0.68),
  ],
  'new_zealand': [
    Offset(0.58, 0.14), Offset(0.78, 0.24), Offset(0.72, 0.50), Offset(0.52, 0.72),
    Offset(0.30, 0.86), Offset(0.18, 0.72), Offset(0.32, 0.48), Offset(0.48, 0.28),
  ],
  'fiji': [
    Offset(0.22, 0.32), Offset(0.48, 0.18), Offset(0.76, 0.26), Offset(0.84, 0.52),
    Offset(0.70, 0.78), Offset(0.38, 0.82), Offset(0.16, 0.62),
  ],
  'papua_ng': [
    Offset(0.14, 0.34), Offset(0.42, 0.20), Offset(0.74, 0.34), Offset(0.88, 0.58),
    Offset(0.74, 0.78), Offset(0.44, 0.74), Offset(0.18, 0.60),
  ],
};

/// Returns the smooth Path for any country silhouette inside `boundsSize`.
Path buildCountryPath(String countryId, Size boundsSize) {
  final raw = kCountrySilhouettes[countryId] ?? const [
    Offset(0.14, 0.22), Offset(0.50, 0.14), Offset(0.86, 0.24),
    Offset(0.88, 0.72), Offset(0.50, 0.86), Offset(0.14, 0.74),
  ];
  final pts = raw.map((p) => Offset(p.dx * boundsSize.width, p.dy * boundsSize.height)).toList();
  return chaikinClosed(pts, iterations: 2);
}

/// Ray-casting point-in-polygon helper (in normalized 0..1 coordinates).
bool pointInCountry(String countryId, double nx, double ny) {
  final raw = kCountrySilhouettes[countryId];
  if (raw == null || raw.isEmpty) return true;
  var inside = false;
  for (var i = 0, j = raw.length - 1; i < raw.length; j = i++) {
    final xi = raw[i].dx;
    final yi = raw[i].dy;
    final xj = raw[j].dx;
    final yj = raw[j].dy;
    final intersect = ((yi > ny) != (yj > ny)) &&
        (nx < (xj - xi) * (ny - yi) / ((yj - yi) == 0 ? 1e-9 : (yj - yi)) + xi);
    if (intersect) inside = !inside;
  }
  return inside;
}
