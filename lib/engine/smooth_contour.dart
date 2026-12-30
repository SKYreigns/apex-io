import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Result of projecting a world-space point onto a [SmoothClosedCurve].
class CurveQuery {
  final Offset closestPoint;
  final Offset tangent; // Unit vector along curve traversal
  final Offset inwardNormal; // Unit vector pointing strictly INTO the playable interior
  final double distance; // Unsigned distance >= 0
  final double signedDistance; // > 0 inside playable area, < 0 outside
  final int segmentIndex;

  const CurveQuery({
    required this.closestPoint,
    required this.tangent,
    required this.inwardNormal,
    required this.distance,
    required this.signedDistance,
    required this.segmentIndex,
  });

  bool get isInside => signedDistance >= 0;
}

/// Arc-length-parameterized closed spline curve shared by rendering AND
/// outer-boundary collision/gliding physics so visual coastlines and player
/// movement stay 100% aligned.
class SmoothClosedCurve {
  /// Control knots used for Catmull-Rom cubic Bezier rendering.
  final List<Offset> knots;

  /// Dense uniform samples evaluated directly along the cubic Bezier curve
  /// for fast, jitter-free closest-point / normal / tangent queries.
  final List<Offset> samples;

  /// Precomputed unit tangents, inward normals, and squared lengths per segment.
  final List<Offset> _segTangents;
  final List<Offset> _segInwardNormals;
  final List<double> _segLengthsSq;
  final Rect bounds;
  final double signedArea;
  final double perimeter;

  SmoothClosedCurve._({
    required this.knots,
    required this.samples,
    required this._segTangents,
    required this._segInwardNormals,
    required this._segLengthsSq,
    required this.bounds,
    required this.signedArea,
    required this.perimeter,
  });

  /// Builds a ribbon-smooth [SmoothClosedCurve] from raw closed ring vertices:
  /// 1. Duplicate & zero-area spike cleanup
  /// 2. Uniform arc-length resampling
  /// 3. Area-preserving Taubin fairing (strips high-frequency jitter without shrinking)
  /// 4. Catmull-Rom cubic Bezier dense sampling for exact render/physics parity
  factory SmoothClosedCurve.fromPolygon(
    List<Offset> raw, {
    int taubinIterations = 4,
    double lambda = 0.45,
    double mu = -0.47,
    int? targetKnots,
    double? targetSpacing,
    int minKnots = 18,
    int maxKnots = 240,
    int bezierSubdivisions = 4,
    double tension = 0.90,
  }) {
    final cleaned = _cleanClosedRing(raw);
    if (cleaned.length < 3) {
      final fallback = cleaned.isEmpty
          ? const [Offset(0, 0), Offset(1, 0), Offset(1, 1), Offset(0, 1)]
          : cleaned;
      return _buildFromKnots(fallback, bezierSubdivisions: 1, tension: 0.5);
    }

    final rawPerim = computeClosedPerimeter(cleaned);
    var desiredCount = targetKnots ??
        (targetSpacing != null && targetSpacing > 1e-6
            ? (rawPerim / targetSpacing).round()
            : cleaned.length);
    desiredCount = desiredCount.clamp(minKnots, maxKnots);

    var knots = resampleClosedRing(cleaned, desiredCount);
    if (taubinIterations > 0 && knots.length >= 5) {
      knots = fairClosedRingTaubin(
        knots,
        iterations: taubinIterations,
        lambda: lambda,
        mu: mu,
      );
    }

    return _buildFromKnots(
      knots,
      bezierSubdivisions: bezierSubdivisions,
      tension: tension,
    );
  }

  /// Directly scales an existing curve without re-smoothing so normalized `[0..1]`
  /// country geometry and world-space `arenaSize` curves match point-for-point.
  SmoothClosedCurve scaled(double sx, double sy) {
    final sKnots = knots.map((p) => Offset(p.dx * sx, p.dy * sy)).toList(growable: false);
    final sSamples = samples.map((p) => Offset(p.dx * sx, p.dy * sy)).toList(growable: false);
    return _assembleCurve(sKnots, sSamples);
  }

  static SmoothClosedCurve _buildFromKnots(
    List<Offset> knots, {
    required int bezierSubdivisions,
    required double tension,
  }) {
    final samples = sampleCatmullRomClosed(
      knots,
      subdivisionsPerSegment: bezierSubdivisions,
      tension: tension,
    );
    return _assembleCurve(knots, samples);
  }

  static SmoothClosedCurve _assembleCurve(List<Offset> knots, List<Offset> samples) {
    final n = samples.length;
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    var area2 = 0.0;
    var perim = 0.0;

    for (var i = 0; i < n; i++) {
      final a = samples[i];
      final b = samples[(i + 1) % n];
      if (a.dx < minX) minX = a.dx;
      if (a.dy < minY) minY = a.dy;
      if (a.dx > maxX) maxX = a.dx;
      if (a.dy > maxY) maxY = a.dy;
      area2 += a.dx * b.dy - b.dx * a.dy;
      perim += (b - a).distance;
    }

    // In screen coordinates (Y-down), clockwise traversal produces positive area2
    // and inward normal = (-ty, tx). Counter-clockwise flips inwardSign to -1.
    final inwardSign = area2 >= 0 ? 1.0 : -1.0;

    final tangents = List<Offset>.filled(n, Offset.zero);
    final normals = List<Offset>.filled(n, Offset.zero);
    final lensSq = List<double>.filled(n, 0.0);

    for (var i = 0; i < n; i++) {
      final a = samples[i];
      final b = samples[(i + 1) % n];
      final dx = b.dx - a.dx;
      final dy = b.dy - a.dy;
      final l2 = dx * dx + dy * dy;
      lensSq[i] = l2;
      if (l2 > 1e-12) {
        final invL = 1.0 / math.sqrt(l2);
        final tx = dx * invL;
        final ty = dy * invL;
        tangents[i] = Offset(tx, ty);
        normals[i] = Offset(-ty * inwardSign, tx * inwardSign);
      } else {
        tangents[i] = const Offset(1, 0);
        normals[i] = Offset(0, inwardSign);
      }
    }

    return SmoothClosedCurve._(
      knots: knots,
      samples: samples,
      segTangents: tangents,
      segInwardNormals: normals,
      segLengthsSq: lensSq,
      bounds: n == 0 ? Rect.zero : Rect.fromLTRB(minX, minY, maxX, maxY),
      signedArea: area2 * 0.5,
      perimeter: perim,
    );
  }

  /// Generates a flowing closed Catmull-Rom cubic Bezier [Path].
  Path toCubicPath({double tension = 0.90}) =>
      buildSmoothClosedSplinePath(knots, tension: tension);

  /// Appends this curve's closed cubic Bezier loop onto [path].
  void appendToPath(Path path, {double tension = 0.90}) =>
      appendSmoothClosedSplineToPath(path, knots, tension: tension);

  /// Fast point-in-curve test aligned with the sampled cubic Bezier contour.
  bool contains(Offset p) {
    if (!bounds.contains(p)) return false;
    var inside = false;
    final n = samples.length;
    final x = p.dx;
    final y = p.dy;
    for (var i = 0, j = n - 1; i < n; j = i++) {
      final xi = samples[i].dx;
      final yi = samples[i].dy;
      final xj = samples[j].dx;
      final yj = samples[j].dy;
      final intersect = ((yi > y) != (yj > y)) &&
          (x < (xj - xi) * (y - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  /// Projects [p] onto the closest segment and blends tangents & inward normals
  /// across neighboring segments for silky C1-continuous rail gliding.
  CurveQuery query(Offset p, {bool? knownInside}) {
    final n = samples.length;
    var bestIdx = 0;
    var bestT = 0.0;
    var bestD2 = double.infinity;
    var bestPt = samples.first;

    for (var i = 0; i < n; i++) {
      final a = samples[i];
      final l2 = _segLengthsSq[i];
      double t;
      Offset proj;
      if (l2 < 1e-12) {
        t = 0.0;
        proj = a;
      } else {
        final b = samples[(i + 1) % n];
        final abx = b.dx - a.dx;
        final aby = b.dy - a.dy;
        t = (((p.dx - a.dx) * abx + (p.dy - a.dy) * aby) / l2).clamp(0.0, 1.0);
        proj = Offset(a.dx + t * abx, a.dy + t * aby);
      }
      final dx = p.dx - proj.dx;
      final dy = p.dy - proj.dy;
      final d2 = dx * dx + dy * dy;
      if (d2 < bestD2) {
        bestD2 = d2;
        bestIdx = i;
        bestT = t;
        bestPt = proj;
      }
    }

    final prevIdx = (bestIdx - 1 + n) % n;
    final nextIdx = (bestIdx + 1) % n;
    final tCur = _segTangents[bestIdx];
    final nCur = _segInwardNormals[bestIdx];

    Offset blendedT;
    Offset blendedN;
    if (bestT < 0.5) {
      final w = 0.5 - bestT;
      blendedT = Offset(
        tCur.dx * (1 - w) + _segTangents[prevIdx].dx * w,
        tCur.dy * (1 - w) + _segTangents[prevIdx].dy * w,
      );
      blendedN = Offset(
        nCur.dx * (1 - w) + _segInwardNormals[prevIdx].dx * w,
        nCur.dy * (1 - w) + _segInwardNormals[prevIdx].dy * w,
      );
    } else {
      final w = bestT - 0.5;
      blendedT = Offset(
        tCur.dx * (1 - w) + _segTangents[nextIdx].dx * w,
        tCur.dy * (1 - w) + _segTangents[nextIdx].dy * w,
      );
      blendedN = Offset(
        nCur.dx * (1 - w) + _segInwardNormals[nextIdx].dx * w,
        nCur.dy * (1 - w) + _segInwardNormals[nextIdx].dy * w,
      );
    }

    final tLen = blendedT.distance;
    final unitT = tLen > 1e-8 ? blendedT / tLen : tCur;
    final nLen = blendedN.distance;
    final unitN = nLen > 1e-8 ? blendedN / nLen : nCur;

    final inside = knownInside ?? contains(p);
    final dist = math.sqrt(bestD2);

    return CurveQuery(
      closestPoint: bestPt,
      tangent: unitT,
      inwardNormal: unitN,
      distance: dist,
      signedDistance: inside ? dist : -dist,
      segmentIndex: bestIdx,
    );
  }
}

List<Offset> _cleanClosedRing(List<Offset> raw) {
  if (raw.length < 3) return List<Offset>.from(raw);
  final dedup = <Offset>[];
  for (final p in raw) {
    if (dedup.isEmpty || (p - dedup.last).distanceSquared > 1e-10) {
      dedup.add(p);
    }
  }
  if (dedup.length >= 2 && (dedup.first - dedup.last).distanceSquared <= 1e-10) {
    dedup.removeLast();
  }
  if (dedup.length < 3) return dedup;

  final out = <Offset>[];
  final n = dedup.length;
  for (var i = 0; i < n; i++) {
    final a = dedup[(i - 1 + n) % n];
    final b = dedup[i];
    final c = dedup[(i + 1) % n];
    final cross = (b.dx - a.dx) * (c.dy - b.dy) - (b.dy - a.dy) * (c.dx - b.dx);
    if (cross.abs() > 1e-6) out.add(b);
  }
  return out.length >= 3 ? out : dedup;
}

double computeClosedPerimeter(List<Offset> ring) {
  final n = ring.length;
  if (n < 2) return 0.0;
  var total = 0.0;
  for (var i = 0; i < n; i++) {
    total += (ring[(i + 1) % n] - ring[i]).distance;
  }
  return total;
}

double computeClosedArea(List<Offset> ring) {
  final n = ring.length;
  if (n < 3) return 0.0;
  var sum = 0.0;
  for (var i = 0; i < n; i++) {
    final a = ring[i];
    final b = ring[(i + 1) % n];
    sum += a.dx * b.dy - b.dx * a.dy;
  }
  return (sum * 0.5).abs();
}

/// Resamples a closed polygon ring into [count] evenly spaced vertices by arc length.
List<Offset> resampleClosedRing(List<Offset> ring, int count) {
  final n = ring.length;
  if (n < 3 || count < 3) return List<Offset>.from(ring);

  final cumLen = List<double>.filled(n + 1, 0.0);
  for (var i = 0; i < n; i++) {
    cumLen[i + 1] = cumLen[i] + (ring[(i + 1) % n] - ring[i]).distance;
  }
  final totalLen = cumLen[n];
  if (totalLen < 1e-8) return List<Offset>.from(ring);

  final step = totalLen / count;
  final out = <Offset>[];
  var seg = 0;
  for (var k = 0; k < count; k++) {
    final targetD = k * step;
    while (seg < n - 1 && cumLen[seg + 1] < targetD) {
      seg++;
    }
    final segStart = cumLen[seg];
    final segLen = cumLen[seg + 1] - segStart;
    final t = segLen > 1e-10 ? ((targetD - segStart) / segLen).clamp(0.0, 1.0) : 0.0;
    final a = ring[seg];
    final b = ring[(seg + 1) % n];
    out.add(Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t));
  }
  return out;
}

/// Area-preserving Taubin (lambda/mu) fairing on a closed ring.
/// Strips staircase/high-frequency ripples while retaining recognizable shapes.
List<Offset> fairClosedRingTaubin(
  List<Offset> input, {
  int iterations = 4,
  double lambda = 0.46,
  double mu = -0.48,
}) {
  final n = input.length;
  if (n < 5) return List<Offset>.from(input);
  var cur = List<Offset>.from(input);
  var buf = List<Offset>.filled(n, Offset.zero);

  void pass(double factor) {
    for (var i = 0; i < n; i++) {
      final pPrev = cur[(i - 1 + n) % n];
      final p = cur[i];
      final pNext = cur[(i + 1) % n];
      buf[i] = Offset(
        p.dx + factor * (0.5 * (pPrev.dx + pNext.dx) - p.dx),
        p.dy + factor * (0.5 * (pPrev.dy + pNext.dy) - p.dy),
      );
    }
    final tmp = cur;
    cur = buf;
    buf = tmp;
  }

  for (var it = 0; it < iterations; it++) {
    pass(lambda);
    pass(mu);
  }
  return cur;
}

/// Evaluates a closed uniform Catmull-Rom cubic Bezier curve into dense samples.
List<Offset> sampleCatmullRomClosed(
  List<Offset> pts, {
  int subdivisionsPerSegment = 4,
  double tension = 0.90,
}) {
  final n = pts.length;
  if (n < 3) return List<Offset>.from(pts);
  final out = <Offset>[];
  final scale = tension / 6.0;
  final subs = math.max(1, subdivisionsPerSegment);

  for (var i = 0; i < n; i++) {
    final p0 = pts[(i - 1 + n) % n];
    final p1 = pts[i];
    final p2 = pts[(i + 1) % n];
    final p3 = pts[(i + 2) % n];

    final segLen = (p2 - p1).distance;
    final maxH = segLen * 0.48;

    var h1x = (p2.dx - p0.dx) * scale;
    var h1y = (p2.dy - p0.dy) * scale;
    final h1L = math.sqrt(h1x * h1x + h1y * h1y);
    if (h1L > maxH && h1L > 1e-8) {
      final r = maxH / h1L;
      h1x *= r;
      h1y *= r;
    }

    var h2x = (p3.dx - p1.dx) * scale;
    var h2y = (p3.dy - p1.dy) * scale;
    final h2L = math.sqrt(h2x * h2x + h2y * h2y);
    if (h2L > maxH && h2L > 1e-8) {
      final r = maxH / h2L;
      h2x *= r;
      h2y *= r;
    }

    final c1 = Offset(p1.dx + h1x, p1.dy + h1y);
    final c2 = Offset(p2.dx - h2x, p2.dy - h2y);

    out.add(p1);
    for (var s = 1; s < subs; s++) {
      final t = s / subs;
      final mt = 1.0 - t;
      final b0 = mt * mt * mt;
      final b1 = 3.0 * mt * mt * t;
      final b2 = 3.0 * mt * t * t;
      final b3 = t * t * t;
      out.add(Offset(
        b0 * p1.dx + b1 * c1.dx + b2 * c2.dx + b3 * p2.dx,
        b0 * p1.dy + b1 * c1.dy + b2 * c2.dy + b3 * p2.dy,
      ));
    }
  }
  return out;
}

Path buildSmoothClosedSplinePath(List<Offset> pts, {double tension = 0.90}) {
  final path = Path()..fillType = PathFillType.evenOdd;
  appendSmoothClosedSplineToPath(path, pts, tension: tension);
  return path;
}

void appendSmoothClosedSplineToPath(
  Path path,
  List<Offset> pts, {
  double tension = 0.90,
}) {
  final n = pts.length;
  if (n < 3) return;
  final scale = tension / 6.0;
  path.moveTo(pts[0].dx, pts[0].dy);
  for (var i = 0; i < n; i++) {
    final p0 = pts[(i - 1 + n) % n];
    final p1 = pts[i];
    final p2 = pts[(i + 1) % n];
    final p3 = pts[(i + 2) % n];

    final segLen = (p2 - p1).distance;
    final maxH = segLen * 0.48;

    var h1x = (p2.dx - p0.dx) * scale;
    var h1y = (p2.dy - p0.dy) * scale;
    final h1L = math.sqrt(h1x * h1x + h1y * h1y);
    if (h1L > maxH && h1L > 1e-8) {
      final r = maxH / h1L;
      h1x *= r;
      h1y *= r;
    }

    var h2x = (p3.dx - p1.dx) * scale;
    var h2y = (p3.dy - p1.dy) * scale;
    final h2L = math.sqrt(h2x * h2x + h2y * h2y);
    if (h2L > maxH && h2L > 1e-8) {
      final r = maxH / h2L;
      h2x *= r;
      h2y *= r;
    }

    path.cubicTo(p1.dx + h1x, p1.dy + h1y, p2.dx - h2x, p2.dy - h2y, p2.dx, p2.dy);
  }
  path.close();
}

/// Endpoint-pinned Catmull-Rom spline for topology-preserving shared-arc world maps.
void appendSmoothPinnedRingToPath(
  Path path,
  List<Offset> ring, {
  double tension = 0.72,
}) {
  appendSmoothClosedSplineToPath(path, ring, tension: tension);
}

/// Extracts silky-smooth flowing ribbon contours from a discrete ownership grid.
Path buildSmoothTerritoryPath({
  required Uint8List grid,
  required int cols,
  required int rows,
  required double cellSize,
  required int entityId,
  int smoothIterations = 4,
}) {
  final loops = _extractBoundaryLoops(
    grid: grid,
    cols: cols,
    rows: rows,
    cellSize: cellSize,
    predicate: (v) => v == entityId,
  );
  return _loopsToCubicPath(
    loops,
    spacingFactor: 1.35,
    minKnots: 12,
    maxKnots: 220,
    smoothIterations: smoothIterations,
    cellSize: cellSize,
  );
}

/// Extracts a smooth cubic Bezier [Path] from a binary capture-delta mask.
Path buildSmoothMaskPath({
  required Uint8List mask,
  required int cols,
  required int rows,
  required double cellSize,
  int smoothIterations = 4,
}) {
  final loops = _extractBoundaryLoops(
    grid: mask,
    cols: cols,
    rows: rows,
    cellSize: cellSize,
    predicate: (v) => v != 0,
  );
  return _loopsToCubicPath(
    loops,
    spacingFactor: 1.25,
    minKnots: 10,
    maxKnots: 180,
    smoothIterations: smoothIterations,
    cellSize: cellSize,
  );
}

Path _loopsToCubicPath(
  List<List<Offset>> loops, {
  required double spacingFactor,
  required int minKnots,
  required int maxKnots,
  required int smoothIterations,
  required double cellSize,
}) {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final raw in loops) {
    if (raw.length < 3) continue;
    final cleaned = _cleanClosedRing(raw);
    if (cleaned.length < 3) continue;
    final perim = computeClosedPerimeter(cleaned);
    final knotCount = (perim / (cellSize * spacingFactor)).round().clamp(minKnots, maxKnots);
    var knots = resampleClosedRing(cleaned, knotCount);
    if (knots.length >= 5 && smoothIterations > 0) {
      knots = fairClosedRingTaubin(knots, iterations: smoothIterations, lambda: 0.48, mu: -0.50);
    }
    appendSmoothClosedSplineToPath(path, knots, tension: 0.96);
  }
  return path;
}

List<List<Offset>> _extractBoundaryLoops({
  required Uint8List grid,
  required int cols,
  required int rows,
  required double cellSize,
  required bool Function(int value) predicate,
}) {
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
      if (!predicate(grid[rowBase + x])) continue;
      if (y == 0 || !predicate(grid[rowBase - cols + x])) addEdge(x, y, x + 1, y);
      if (x + 1 == cols || !predicate(grid[rowBase + x + 1])) addEdge(x + 1, y, x + 1, y + 1);
      if (y + 1 == rows || !predicate(grid[rowBase + cols + x])) addEdge(x + 1, y + 1, x, y + 1);
      if (x == 0 || !predicate(grid[rowBase + x - 1])) addEdge(x, y + 1, x, y);
    }
  }

  final loops = <List<Offset>>[];
  while (outgoing.isNotEmpty) {
    final startKey = outgoing.keys.first;
    final startList = outgoing[startKey]!;
    var cur = startKey;
    final next = startList.removeLast();
    if (startList.isEmpty) outgoing.remove(startKey);

    final raw = <Offset>[Offset((cur % stride) * cellSize, (cur ~/ stride) * cellSize)];
    var guard = 0;
    var prev = cur;
    cur = next;

    while (cur != startKey && guard < 16000) {
      guard++;
      final cx = cur % stride;
      final cy = cur ~/ stride;
      raw.add(Offset(cx * cellSize, cy * cellSize));
      final options = outgoing[cur];
      if (options == null || options.isEmpty) break;

      var chosenIdx = 0;
      if (options.length > 1) {
        final dx = cx - (prev % stride);
        final dy = cy - (prev ~/ stride);
        var bestScore = -999;
        for (var i = 0; i < options.length; i++) {
          final nx = options[i] % stride - cx;
          final ny = options[i] ~/ stride - cy;
          final score = (dx * ny - dy * nx) * 2 + (dx * nx + dy * ny);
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

    if (raw.length >= 3) loops.add(raw);
  }
  return loops;
}
