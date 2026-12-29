import 'dart:ui';

/// Hand-crafted stylized World Atlas continent geometry normalized in 0..1 space.
/// Gives APEX.IO an unmistakable, sunlit tabletop Risk / Paper.io 2 World Map feel!
class ContinentShape {
  final String regionId;
  final String label;
  final Offset labelPos;
  final List<Offset> points;
  final List<Offset> mountains; // 0..1 ridge peak positions
  final List<Offset> trees;     // 0..1 stylized pine cluster positions

  const ContinentShape({
    required this.regionId,
    required this.label,
    required this.labelPos,
    required this.points,
    this.mountains = const [],
    this.trees = const [],
  });

  Path buildSmoothPath(Size world) {
    final pts = points.map((p) => Offset(p.dx * world.width, p.dy * world.height)).toList();
    return _chaikinClosed(pts, iterations: 2);
  }
}

/// Generates a silky-smooth closed Bezier/Chaikin path from control points.
Path _chaikinClosed(List<Offset> pts, {int iterations = 2}) {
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

const List<ContinentShape> kContinents = [
  // North America
  ContinentShape(
    regionId: 'namerica',
    label: 'N. AMERICA',
    labelPos: Offset(0.20, 0.34),
    points: [
      Offset(0.08, 0.19), Offset(0.16, 0.14), Offset(0.26, 0.15),
      Offset(0.32, 0.22), Offset(0.34, 0.32), Offset(0.28, 0.41),
      Offset(0.25, 0.48), Offset(0.21, 0.52), Offset(0.18, 0.48),
      Offset(0.14, 0.41), Offset(0.09, 0.32), Offset(0.06, 0.25),
    ],
    mountains: [Offset(0.14, 0.26), Offset(0.16, 0.31), Offset(0.19, 0.37)],
    trees: [
      Offset(0.23, 0.22), Offset(0.26, 0.26), Offset(0.28, 0.31),
      Offset(0.21, 0.28), Offset(0.24, 0.39), Offset(0.18, 0.24),
    ],
  ),

  // Greenland (Arctic landmark)
  ContinentShape(
    regionId: 'europe',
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
    regionId: 'samerica',
    label: 'S. AMERICA',
    labelPos: Offset(0.29, 0.69),
    points: [
      Offset(0.23, 0.54), Offset(0.29, 0.53), Offset(0.35, 0.59),
      Offset(0.38, 0.67), Offset(0.34, 0.77), Offset(0.29, 0.87),
      Offset(0.25, 0.88), Offset(0.23, 0.78), Offset(0.20, 0.65),
    ],
    mountains: [Offset(0.24, 0.62), Offset(0.25, 0.71), Offset(0.27, 0.80)],
    trees: [
      Offset(0.30, 0.60), Offset(0.33, 0.64), Offset(0.31, 0.68),
      Offset(0.34, 0.72), Offset(0.29, 0.75),
    ],
  ),

  // Europe
  ContinentShape(
    regionId: 'europe',
    label: 'EUROPE',
    labelPos: Offset(0.50, 0.27),
    points: [
      Offset(0.44, 0.20), Offset(0.50, 0.15), Offset(0.57, 0.17),
      Offset(0.59, 0.26), Offset(0.56, 0.36), Offset(0.50, 0.39),
      Offset(0.44, 0.36), Offset(0.42, 0.29),
    ],
    mountains: [Offset(0.51, 0.29), Offset(0.54, 0.24)],
    trees: [
      Offset(0.47, 0.23), Offset(0.52, 0.21), Offset(0.55, 0.31),
      Offset(0.46, 0.32),
    ],
  ),

  // Africa
  ContinentShape(
    regionId: 'africa',
    label: 'AFRICA',
    labelPos: Offset(0.52, 0.59),
    points: [
      Offset(0.43, 0.43), Offset(0.52, 0.41), Offset(0.60, 0.45),
      Offset(0.64, 0.54), Offset(0.60, 0.65), Offset(0.57, 0.78),
      Offset(0.51, 0.83), Offset(0.47, 0.76), Offset(0.45, 0.63),
      Offset(0.40, 0.54),
    ],
    mountains: [Offset(0.57, 0.56), Offset(0.58, 0.62), Offset(0.48, 0.49)],
    trees: [
      Offset(0.48, 0.58), Offset(0.52, 0.64), Offset(0.50, 0.72),
      Offset(0.55, 0.70), Offset(0.46, 0.53),
    ],
  ),

  // Madagascar
  ContinentShape(
    regionId: 'africa',
    label: '',
    labelPos: Offset(0.65, 0.75),
    points: [
      Offset(0.64, 0.69), Offset(0.67, 0.69), Offset(0.67, 0.78),
      Offset(0.64, 0.79),
    ],
  ),

  // Asia
  ContinentShape(
    regionId: 'asia',
    label: 'ASIA',
    labelPos: Offset(0.73, 0.34),
    points: [
      Offset(0.60, 0.19), Offset(0.70, 0.14), Offset(0.82, 0.15),
      Offset(0.91, 0.22), Offset(0.93, 0.34), Offset(0.87, 0.44),
      Offset(0.80, 0.51), Offset(0.73, 0.52), Offset(0.67, 0.49),
      Offset(0.62, 0.42), Offset(0.60, 0.31),
    ],
    mountains: [
      Offset(0.71, 0.38), Offset(0.75, 0.36), Offset(0.78, 0.39),
      Offset(0.82, 0.25),
    ],
    trees: [
      Offset(0.67, 0.24), Offset(0.73, 0.23), Offset(0.79, 0.21),
      Offset(0.86, 0.28), Offset(0.84, 0.38), Offset(0.66, 0.35),
      Offset(0.77, 0.46),
    ],
  ),

  // Japan / Tropical Archipelago Cluster
  ContinentShape(
    regionId: 'asia',
    label: '',
    labelPos: Offset(0.92, 0.46),
    points: [
      Offset(0.90, 0.43), Offset(0.94, 0.42), Offset(0.95, 0.48),
      Offset(0.91, 0.50),
    ],
  ),

  // Oceania / Australia
  ContinentShape(
    regionId: 'oceania',
    label: 'OCEANIA',
    labelPos: Offset(0.80, 0.71),
    points: [
      Offset(0.72, 0.63), Offset(0.80, 0.59), Offset(0.88, 0.63),
      Offset(0.91, 0.72), Offset(0.86, 0.80), Offset(0.76, 0.80),
      Offset(0.71, 0.73),
    ],
    mountains: [Offset(0.85, 0.72), Offset(0.78, 0.69)],
    trees: [
      Offset(0.76, 0.65), Offset(0.83, 0.65), Offset(0.80, 0.75),
    ],
  ),

  // Small New Zealand / Pacific Atoll
  ContinentShape(
    regionId: 'oceania',
    label: '',
    labelPos: Offset(0.93, 0.83),
    points: [
      Offset(0.91, 0.80), Offset(0.95, 0.79), Offset(0.95, 0.86),
      Offset(0.92, 0.87),
    ],
  ),
];

/// Bonus tropical island specks scattered in the sunlit ocean.
const List<Offset> kOceanIslets = [
  Offset(0.39, 0.48),
  Offset(0.41, 0.51),
  Offset(0.11, 0.55),
  Offset(0.14, 0.62),
  Offset(0.68, 0.58),
  Offset(0.71, 0.56),
  Offset(0.89, 0.55),
  Offset(0.42, 0.80),
  Offset(0.65, 0.86),
];
