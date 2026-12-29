import 'dart:convert';
import 'dart:typed_data';

/// Result of merging a single match's captured territory cells into the
/// persistent country ownership mask.
class CaptureMergeResult {
  final int prevOwnedCells;
  final int newOwnedCells;
  final int repeatCapturedCells;
  final int totalPermanentOwnedCells;
  final int totalPlayableCells;
  final double prevPct;
  final double newPct;
  final double repeatPct;
  final double totalPermanentPct;

  const CaptureMergeResult({
    required this.prevOwnedCells,
    required this.newOwnedCells,
    required this.repeatCapturedCells,
    required this.totalPermanentOwnedCells,
    required this.totalPlayableCells,
    required this.prevPct,
    required this.newPct,
    required this.repeatPct,
    required this.totalPermanentPct,
  });
}

/// Compact persistent cell-level ownership bitset for one real country.
/// Stores exact captured cells (NOT just a percentage float!) so two different
/// 30% captures accumulate to 60%, while capturing already-owned cells again
/// registers strictly as REPEAT capture (converted into currency!).
class CountryOwnershipMask {
  static const int maskW = 64;
  static const int maskH = 48;
  static const int totalBits = maskW * maskH; // 3072 bits = 384 bytes raw

  final Uint8List _bytes; // Packed bitset (384 bytes)
  int totalPlayableCells;

  CountryOwnershipMask({
    Uint8List? bytes,
    this.totalPlayableCells = totalBits,
  }) : _bytes = bytes != null && bytes.length == (totalBits >> 3)
            ? Uint8List.fromList(bytes)
            : Uint8List(totalBits >> 3);

  factory CountryOwnershipMask.fromBase64(String b64, {required int playableCells}) {
    try {
      final raw = base64Decode(b64);
      if (raw.length == (totalBits >> 3)) {
        return CountryOwnershipMask(bytes: raw, totalPlayableCells: playableCells);
      }
    } catch (_) {}
    return CountryOwnershipMask(totalPlayableCells: playableCells);
  }

  String toBase64() => base64Encode(_bytes);

  bool getBit(int mx, int my) {
    if (mx < 0 || mx >= maskW || my < 0 || my >= maskH) return false;
    final i = my * maskW + mx;
    return (_bytes[i >> 3] & (1 << (i & 7))) != 0;
  }

  void setBit(int mx, int my, bool val) {
    if (mx < 0 || mx >= maskW || my < 0 || my >= maskH) return;
    final i = my * maskW + mx;
    if (val) {
      _bytes[i >> 3] |= (1 << (i & 7));
    } else {
      _bytes[i >> 3] &= ~(1 << (i & 7));
    }
  }

  int get ownedCount {
    var count = 0;
    for (final b in _bytes) {
      var x = b;
      while (x != 0) {
        x &= (x - 1);
        count++;
      }
    }
    return count;
  }

  double get permanentPct {
    final denom = totalPlayableCells > 0 ? totalPlayableCells : 1;
    return (ownedCount / denom * 100.0).clamp(0.0, 100.0);
  }

  bool get isComplete => permanentPct >= 99.5 || (totalPlayableCells > 0 && ownedCount >= totalPlayableCells);

  /// Merges the cells captured during a match (`matchMask` length == totalBits,
  /// paired with `playableMask` length == totalBits) into permanent ownership.
  /// - Cells NOT previously owned -> increment `newOwnedCells` (permanent progress, 0 coin capture bonus)
  /// - Cells ALREADY permanently owned -> increment `repeatCapturedCells` (converted to currency!)
  CaptureMergeResult mergeMatchCapture({
    required Uint8List playableBits,
    required Uint8List capturedBits,
  }) {
    var playable = 0;
    var prevOwned = 0;
    var newlyOwned = 0;
    var repeated = 0;

    for (var i = 0; i < totalBits; i++) {
      final isPlayable = playableBits[i] != 0;
      if (!isPlayable) continue;
      playable++;
      final byteIdx = i >> 3;
      final bitMask = 1 << (i & 7);
      final wasOwned = (_bytes[byteIdx] & bitMask) != 0;
      final capturedNow = capturedBits[i] != 0;
      if (wasOwned) {
        prevOwned++;
        if (capturedNow) repeated++;
      } else if (capturedNow) {
        _bytes[byteIdx] |= bitMask;
        newlyOwned++;
      }
    }

    totalPlayableCells = playable > 0 ? playable : 1;
    final totalNow = prevOwned + newlyOwned;
    final denom = totalPlayableCells.toDouble();

    return CaptureMergeResult(
      prevOwnedCells: prevOwned,
      newOwnedCells: newlyOwned,
      repeatCapturedCells: repeated,
      totalPermanentOwnedCells: totalNow,
      totalPlayableCells: totalPlayableCells,
      prevPct: (prevOwned / denom * 100.0).clamp(0.0, 100.0),
      newPct: (newlyOwned / denom * 100.0).clamp(0.0, 100.0),
      repeatPct: (repeated / denom * 100.0).clamp(0.0, 100.0),
      totalPermanentPct: (totalNow / denom * 100.0).clamp(0.0, 100.0),
    );
  }

  /// Marks every playable bit as permanently owned (100% complete).
  void markAllPlayableOwned(Uint8List playableBits) {
    var playable = 0;
    for (var i = 0; i < totalBits; i++) {
      if (playableBits[i] != 0) {
        playable++;
        _bytes[i >> 3] |= (1 << (i & 7));
      }
    }
    totalPlayableCells = playable > 0 ? playable : 1;
  }

  /// Builds a normalized mask by testing `contains(nx, ny)` over the country geometry.
  static Uint8List rasterizePlayable(bool Function(double nx, double ny) contains) {
    final out = Uint8List(totalBits);
    for (var y = 0; y < maskH; y++) {
      final ny = (y + 0.5) / maskH;
      for (var x = 0; x < maskW; x++) {
        final nx = (x + 0.5) / maskW;
        out[y * maskW + x] = contains(nx, ny) ? 1 : 0;
      }
    }
    return out;
  }
}
