import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:morphable_shape/src/morph/outline.dart';

/// Measures an outline by its length. A share of 0.25 is a quarter of the way
/// around, from the first node.
class Ruler {
  Ruler(this.outline) : _shares = Float64List(outline.length * _steps + 1) {
    Offset last = outline.pointAt(0, 0);
    double total = 0;
    int at = 0;
    for (int i = 0; i < outline.length; i++) {
      for (int k = 1; k <= _steps; k++) {
        final point = outline.pointAt(i, k / _steps);
        total += (point - last).distance;
        last = point;
        _shares[++at] = total;
      }
    }
    length = total;
    for (int i = 1; i <= at; i++) {
      _shares[i] = total > 1e-9 ? _shares[i] / total : i / at;
    }
  }

  static const int _steps = 8;

  final Outline outline;
  final Float64List _shares;
  late final double length;

  /// Shares that are this close to each other are the same. All points of a shape
  /// are rounded, so the two halves of a symmetric one are not exactly mirrored.
  late final double tolerance = max(0.01 / length, 1e-6);

  double shareOf(int node) => _shares[node * _steps];

  /// The share at a position in a [segment].
  double shareAt(int segment, double position) {
    final step = (segment + position) * _steps;
    final i = min(step.floor(), _shares.length - 2);
    return _shares[i] + (_shares[i + 1] - _shares[i]) * (step - i);
  }

  /// The segment and the position in it at a [share] from 0 to 1.
  (int, double) locate(double share) {
    int low = 0, high = _shares.length - 1;
    while (high - low > 1) {
      final middle = (low + high) >> 1;
      if (_shares[middle] <= share) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return (low ~/ _steps, (low % _steps + _part(low, share)) / _steps);
  }

  /// The position in a [segment] that is closest to a [share].
  double positionIn(int segment, double share) {
    final first = segment * _steps;
    if (share <= _shares[first]) return 0;
    if (share >= _shares[first + _steps]) return 1;
    int i = first;
    while (_shares[i + 1] <= share) {
      i++;
    }
    return (i - first + _part(i, share)) / _steps;
  }

  double _part(int step, double share) {
    final width = _shares[step + 1] - _shares[step];
    return width <= 0
        ? 0
        : ((share - _shares[step]) / width).clamp(0.0, 1.0).toDouble();
  }

  Offset at(double share) {
    final (segment, t) = locate(share - share.floorToDouble());
    return outline.pointAt(segment, t);
  }

  /// A change of direction of more than this, in radians, is a corner.
  static const double _sharp = 0.2;

  /// The corners of the outline.
  List<Corner> findCorners() {
    // Segments without a length have no direction.
    final segments = [
      for (int i = 0; i < outline.length; i++)
        if (shareOf(i + 1) - shareOf(i) > tolerance) i,
    ];
    final n = segments.length;
    if (n == 0) return const [];
    double angle(Offset a, Offset b) =>
        atan2(a.dx * b.dy - a.dy * b.dx, a.dx * b.dx + a.dy * b.dy);
    // The turn at the start of a segment, and the one along it.
    final starts = [
      for (int z = 0; z < n; z++)
        angle(outline.directionAt(segments[(z - 1) % n], 1),
            outline.directionAt(segments[z], 0)),
    ];
    final along = [
      for (final segment in segments)
        outline.isLine(segment)
            ? 0.0
            : [
                for (int k = 0; k < 4; k++)
                  angle(outline.directionAt(segment, k / 4),
                      outline.directionAt(segment, (k + 1) / 4)),
              ].reduce((a, b) => a + b),
    ];
    final corners = <Corner>[
      for (int z = 0; z < n; z++)
        if (starts[z].abs() > _sharp)
          Corner(shareOf(segments[z]), 0, starts[z]),
    ];
    // Curves that belong to the same rounded corner.
    bool continues(int z) =>
        along[z % n] * along[(z - 1) % n] > 0 && starts[z % n].abs() <= _sharp;
    for (int z = 0; z < n; z++) {
      if (along[z].abs() < 0.01 || continues(z)) continue;
      double turn = along[z];
      int last = z;
      while (last + 1 < z + n && continues(last + 1)) {
        last++;
        turn += starts[last % n] + along[last % n];
      }
      final start = shareOf(segments[z]);
      final end = shareOf(segments[last % n] + 1) + last ~/ n;
      // A circle turns once around in a share of 1. Corners turn faster.
      if (turn.abs() < _sharp || turn.abs() < 2 * pi * (end - start) * 1.2) {
        continue;
      }
      // The end of a stadium is two corners.
      final parts = turn.abs() < 3 ? 1 : (turn.abs() / (pi / 2)).round();
      final half = (end - start) / parts / 2;
      for (int k = 0; k < parts; k++) {
        corners.add(
            Corner((start + (2 * k + 1) * half) % 1.0, half, turn / parts));
      }
    }
    return corners;
  }
}

/// Places and directions at the middle of evenly long steps of an outline.
class Samples {
  Samples(Ruler ruler, double start, int count)
      : x = Float64List(count),
        y = Float64List(count),
        dx = Float64List(count),
        dy = Float64List(count),
        angle = Float64List(count * 2 + 1) {
    double last = 0;
    for (int i = 0; i < count; i++) {
      final share = start + (i + 0.5) / count;
      final (segment, t) = ruler.locate(share - share.floorToDouble());
      final point = ruler.outline.pointAt(segment, t);
      final direction = ruler.outline.directionAt(segment, t);
      x[i] = point.dx;
      y[i] = point.dy;
      dx[i] = direction.dx;
      dy[i] = direction.dy;
      double turn = atan2(direction.dy, direction.dx) - last;
      turn -= (turn / (2 * pi)).roundToDouble() * 2 * pi;
      angle[i] = last += turn;
    }
    // One more turn, to not have to start again at the first sample.
    double around = angle[0] - last;
    around -= (around / (2 * pi)).roundToDouble() * 2 * pi;
    final full = last + around - angle[0];
    for (int i = 0; i <= count; i++) {
      angle[count + i] = angle[i % count] + full * (i == count ? 2 : 1);
    }
  }

  final Float64List x, y, dx, dy;

  /// The direction in radians, without jumps from one full turn to the next.
  final Float64List angle;
}

/// A part of an outline that turns a lot. A sharp corner has no length.
class Corner {
  const Corner(this.middle, this.half, this.turn);

  /// The share in the middle of the corner.
  final double middle;

  /// The share from the middle to the start or the end of the corner.
  final double half;

  /// The change of direction in radians.
  final double turn;
}
