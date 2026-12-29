import 'dart:typed_data';
import 'dart:ui';

/// Extracts silky-smooth, rounded organic closed polygon Paths from a discrete
/// ownership grid using boundary edge chaining + Chaikin corner rounding.
///
/// This eliminates blocky pixel stair-stepping so every empire looks like
/// glossy, hand-sculpted 3D clay sitting on the illustrated World Map!
Path buildSmoothTerritoryPath({
  required Uint8List grid,
  required int cols,
  required int rows,
  required double cellSize,
  required int entityId,
  int smoothIterations = 2,
}) {
  // Collect directed boundary edges (clockwise around owned cells so interior
  // fills cleanly with PathFillType.evenOdd).
  // Encode grid vertex (vx, vy) as int key: vy * (cols + 1) + vx.
  final stride = cols + 1;
  final Map<int, List<int>> outgoing = {};

  void addEdge(int x0, int y0, int x1, int y1) {
    final k0 = y0 * stride + x0;
    final k1 = y1 * stride + x1;
    (outgoing[k0] ??= []).add(k1);
  }

  for (var y = 0; y < rows; y++) {
    final rowBase = y * cols;
    for (var x = 0; x < cols; x++) {
      if (grid[rowBase + x] != entityId) continue;
      // Top edge (left -> right)
      if (y == 0 || grid[rowBase - cols + x] != entityId) {
        addEdge(x, y, x + 1, y);
      }
      // Right edge (top -> bottom)
      if (x + 1 == cols || grid[rowBase + x + 1] != entityId) {
        addEdge(x + 1, y, x + 1, y + 1);
      }
      // Bottom edge (right -> left)
      if (y + 1 == rows || grid[rowBase + cols + x] != entityId) {
        addEdge(x + 1, y + 1, x, y + 1);
      }
      // Left edge (bottom -> top)
      if (x == 0 || grid[rowBase + x - 1] != entityId) {
        addEdge(x, y + 1, x, y);
      }
    }
  }

  final path = Path()..fillType = PathFillType.evenOdd;
  if (outgoing.isEmpty) return path;

  // Chain edges into closed loops
  while (outgoing.isNotEmpty) {
    final startKey = outgoing.keys.first;
    final startList = outgoing[startKey]!;
    var cur = startKey;
    var next = startList.removeLast();
    if (startList.isEmpty) outgoing.remove(startKey);

    final raw = <Offset>[
      Offset((cur % stride) * cellSize, (cur ~/ stride) * cellSize),
    ];
    var guard = 0;
    var prev = cur;
    cur = next;

    while (cur != startKey && guard < 12000) {
      guard++;
      final cx = cur % stride;
      final cy = cur ~/ stride;
      raw.add(Offset(cx * cellSize, cy * cellSize));

      final options = outgoing[cur];
      if (options == null || options.isEmpty) break;

      int chosenIdx = 0;
      if (options.length > 1) {
        // Resolve diagonal pinch points with sharpest right turn (keeps blobs separate & clean)
        final dx = cx - (prev % stride);
        final dy = cy - (prev ~/ stride);
        var bestScore = -999;
        for (var i = 0; i < options.length; i++) {
          final nx = options[i] % stride - cx;
          final ny = options[i] ~/ stride - cy;
          // Cross product favors turning clockwise to keep distinct loops clean
          final cross = dx * ny - dy * nx;
          final dot = dx * nx + dy * ny;
          final score = cross * 2 + dot;
          if (score > bestScore) {
            bestScore = score;
            chosenIdx = i;
          }
        }
      }
      prev = cur;
      final target = options.removeAt(chosenIdx);
      if (options.isEmpty) outgoing.remove(cur);
      cur = target;
    }

    if (raw.length < 3) continue;

    // Simplify collinear vertices first for super fast & clean Chaikin curves
    final simplified = <Offset>[];
    for (var i = 0; i < raw.length; i++) {
      final a = raw[(i - 1 + raw.length) % raw.length];
      final b = raw[i];
      final c = raw[(i + 1) % raw.length];
      final abx = b.dx - a.dx;
      final aby = b.dy - a.dy;
      final bcx = c.dx - b.dx;
      final bcy = c.dy - b.dy;
      if ((abx * bcy - aby * bcx).abs() > 0.01) {
        simplified.add(b);
      }
    }
    if (simplified.length < 3) continue;

    // Apply Chaikin corner-rounding passes for lush organic curves
    var pts = simplified;
    for (var pass = 0; pass < smoothIterations; pass++) {
      if (pts.length > 900) break; // safety cap for massive empires
      final nextPts = <Offset>[];
      for (var i = 0; i < pts.length; i++) {
        final a = pts[i];
        final b = pts[(i + 1) % pts.length];
        nextPts.add(Offset(a.dx * 0.72 + b.dx * 0.28, a.dy * 0.72 + b.dy * 0.28));
        nextPts.add(Offset(a.dx * 0.28 + b.dx * 0.72, a.dy * 0.28 + b.dy * 0.72));
      }
      pts = nextPts;
    }

    path.moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    path.close();
  }

  return path;
}
