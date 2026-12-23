import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/outline_match.dart';
import 'package:morphable_shape/src/morph/ruler.dart';

/// A place on both outlines, as the share of the way around, see [Ruler].
typedef _Place = (double, double);

/// Two corners, or just two places, that become each other.
class _Pair {
  const _Pair(this.p, this.q, [this.pHalf = 0, this.qHalf = 0]);

  /// The middle of the corners.
  final double p, q;

  /// How far the corners reach to both sides, if they are rounded.
  final double pHalf, qHalf;
}

/// Finds out which places of two outlines should turn into each other.
///
/// It first looks for the way around both outlines on which the points move and
/// turn the least. Corners that end up next to each other on this way become
/// each other, and everything between them is spread out evenly.
class Matcher {
  Matcher(Outline p, Outline q, this.size)
      : p = Ruler(p),
        q = Ruler(q);

  final Size size;
  final Ruler p, q;

  /// The number of steps the outlines are divided into. Mirrored halves and
  /// quarters are made of whole steps.
  static const int _count = 120;

  static const double _directionWeight = 0.35;
  static const double _turnWeight = 0.5;
  static const double _stretchWeight = 0.02;

  /// How many steps both sides move on at once.
  static const List<(int, int)> _moves = [
    (1, 1), (1, 2), (2, 1), (1, 3), (3, 1), (2, 3), (3, 2), //
  ];

  /// Where the steps start.
  double _pStart = 0, _qStart = 0;

  late Samples _ps, _qs;

  /// What it costs to turn a step of p into a step of q.
  final Float64List _costs = Float64List(_count * _count);

  /// The places at which the two outlines have to be cut.
  (OutlineCuts, OutlineCuts) match() {
    // Shapes that share an axis are matched along it, to stay symmetric.
    final parts = _startAtAxis();
    _ps = Samples(p, _pStart, _count);
    _qs = Samples(q, _qStart, _count);
    _computeCosts();
    final way =
        parts == 1 ? _solveAround() : _mirror(_solve(0, 0, _count ~/ parts).$2);
    final pairs = _findPairs(way, [
      if (parts > 1)
        for (int i = 0; i < parts; i++)
          (way.first.$1 + i / parts, way.first.$2 + i / parts),
    ]);
    // Only one of the mirrored parts, so that all of them end up the same.
    return _cut(_mirror(_placesOf(pairs, 1 / parts)));
  }

  /// Lets the steps start at an axis both outlines have in common, if there is
  /// one. Returns how many parts they are made of that mirror each other.
  int _startAtAxis() {
    int parts = 1;
    for (final vertical in const [true, false]) {
      final pAxis = _axis(p, vertical: vertical);
      final qAxis = pAxis == null ? null : _axis(q, vertical: vertical);
      if (pAxis == null || qAxis == null) continue;
      if (parts == 1) {
        _pStart = pAxis;
        _qStart = qAxis;
      }
      parts *= 2;
    }
    return parts;
  }

  /// Mirrors a part of the way around the outlines until it is a full turn.
  static List<_Place> _mirror(List<_Place> places) {
    while (places.last.$1 - places.first.$1 < 1 - 1e-6) {
      final (s, u) = places.last;
      places = [
        ...places,
        for (final (x, y) in places.reversed.skip(1)) (2 * s - x, 2 * u - y),
      ];
    }
    return places;
  }

  /// The share at which the outline crosses its axis, if it is a mirror image of
  /// itself.
  ///
  /// It crosses the axis again half a turn later. This is the place where it
  /// goes to the right, or down. As both outlines run the same way around, that
  /// is the same end of both of them.
  double? _axis(Ruler ruler, {required bool vertical}) {
    const n = 2 * _count;
    final center = vertical ? size.width / 2 : size.height / 2;
    // On which side of the axis the outline is, and how far away from it.
    double side(double share) {
      final point = ruler.at(share);
      return (vertical ? point.dx : point.dy) - center;
    }

    bool isMirrored(double share) {
      for (int d = 1; d < _count; d += 2) {
        final a = ruler.at(share + d / n), b = ruler.at(share - d / n);
        final along = vertical ? a.dy - b.dy : a.dx - b.dx;
        final across = (vertical ? a.dx + b.dx : a.dy + b.dy) - 2 * center;
        if (max(along.abs(), across.abs()) > size.shortestSide * 0.02) {
          return false;
        }
      }
      return true;
    }

    double from = side(-1 / n);
    for (int i = 0; i <= _count; i++) {
      final to = side(i / n);
      if (from * to <= 0) {
        double low = (i - 1) / n, high = i / n;
        for (int k = 0; k < 24; k++) {
          final middle = (low + high) / 2;
          side(middle) * from > 0 ? low = middle : high = middle;
        }
        if (isMirrored(high)) return (to > from ? high : high + 0.5) % 1.0;
      }
      from = to;
    }
    return null;
  }

  void _computeCosts() {
    final scale =
        4 / max(1e-9, size.width * size.width + size.height * size.height);
    for (int i = 0, at = 0; i < _count; i++) {
      final x = _ps.x[i], y = _ps.y[i], dx = _ps.dx[i], dy = _ps.dy[i];
      for (int j = 0; j < _count; j++) {
        final a = x - _qs.x[j], b = y - _qs.y[j];
        final cos = dx * _qs.dx[j] + dy * _qs.dy[j];
        _costs[at++] =
            (a * a + b * b) * scale + _directionWeight * (1 - cos) / 2;
      }
    }
  }

  double _cost(int i, int j) => _costs[(i % _count) * _count + j % _count];

  /// The cheapest way through [count] steps of both outlines, from step [i0] of p
  /// and step [j0] of q.
  (double, List<_Place>) _solve(int i0, int j0, int count) {
    final width = count + 4;
    final band = max(4, count * 2 ~/ 5);
    // Three empty rows and columns, to not have to check the bounds.
    final best = Float64List(width * width)
      ..fillRange(0, width * width, double.infinity);
    final from = Uint8List(width * width);
    best[3 * width + 3] = 0;
    final p = _ps.angle, q = _qs.angle;
    for (int i = 1; i <= count; i++) {
      final pi = i0 + i - 1;
      final p1 = p[pi] - (i > 1 ? p[pi - 1] : p[pi]);
      final p2 = i > 2 ? p[pi] - p[pi - 2] : p1;
      final p3 = i > 3 ? p[pi] - p[pi - 3] : p2;
      for (int j = max(1, i - band); j <= min(count, i + band); j++) {
        final qj = j0 + j - 1;
        final q1 = q[qj] - (j > 1 ? q[qj - 1] : q[qj]);
        final q2 = j > 2 ? q[qj] - q[qj - 2] : q1;
        final q3 = j > 3 ? q[qj] - q[qj - 3] : q2;
        final at = (i + 3) * width + j + 3;
        final here = _cost(pi, qj);
        double value = double.infinity;
        int move = 0;
        void attempt(int m, double before, double cost, double turn) {
          if (before == double.infinity) return;
          final sum = before + cost + _turnWeight * turn.abs();
          if (sum < value - 1e-12) {
            value = sum;
            move = m;
          }
        }

        attempt(0, best[at - width - 1], here, p1 - q1);
        final left = j > 1 ? _cost(pi, qj - 1) : here;
        final up = i > 1 ? _cost(pi - 1, qj) : here;
        attempt(1, best[at - width - 2], (here + left) * 0.75 + _stretchWeight,
            p1 - q2);
        attempt(2, best[at - 2 * width - 1],
            (here + up) * 0.75 + _stretchWeight, p2 - q1);
        if (j > 2) {
          attempt(
              3,
              best[at - width - 3],
              (here + left + _cost(pi, qj - 2)) * 2 / 3 + 2 * _stretchWeight,
              p1 - q3);
        }
        if (i > 2) {
          attempt(
              4,
              best[at - 3 * width - 1],
              (here + up + _cost(pi - 2, qj)) * 2 / 3 + 2 * _stretchWeight,
              p3 - q1);
        }
        if (i > 1 && j > 1) {
          final corner = _cost(pi - 1, qj - 1);
          if (j > 2) {
            attempt(
                5,
                best[at - 2 * width - 3],
                (here + left + corner + _cost(pi - 1, qj - 2)) * 0.625 +
                    _stretchWeight,
                p2 - q3);
          }
          if (i > 2) {
            attempt(
                6,
                best[at - 3 * width - 2],
                (here + up + corner + _cost(pi - 2, qj - 1)) * 0.625 +
                    _stretchWeight,
                p3 - q2);
          }
        }
        best[at] = value;
        from[at] = move;
      }
    }
    final cost = best[(count + 3) * width + count + 3];
    final way = <_Place>[];
    int i = count, j = count;
    while (i > 0 && j > 0 && cost < double.infinity) {
      way.add((_pStart + (i0 + i) / _count, _qStart + (j0 + j) / _count));
      final (x, y) = _moves[from[(i + 3) * width + j + 3]];
      i -= x;
      j -= y;
    }
    way.add((_pStart + i0 / _count, _qStart + j0 / _count));
    return (cost, way.reversed.toList());
  }

  /// The cheapest way around both outlines, if they have no axis in common.
  List<_Place> _solveAround() {
    // What it costs to only turn q by a number of steps.
    final turned = Float64List(_count);
    for (int shift = 0; shift < _count; shift++) {
      for (int i = 0; i < _count; i += 2) {
        turned[shift] += _cost(i, i + shift);
      }
    }
    final shifts = [
      for (int s = 0; s < _count; s++)
        if (turned[s] <= turned[(s + 1) % _count] &&
            turned[s] <= turned[(s - 1) % _count])
          s,
    ]..sort((a, b) => turned[a].compareTo(turned[b]));

    double least = double.infinity;
    List<_Place> way = [];
    for (final shift in shifts.take(2)) {
      // Start in the middle of the part where the outlines are the closest.
      double costAround(int i) {
        double sum = 0;
        for (int k = i - 6 + _count; k <= i + 6 + _count; k++) {
          sum += _cost(k, k + shift);
        }
        return sum;
      }

      int start = 0;
      for (int i = 1; i < _count; i++) {
        if (costAround(i) < costAround(start)) start = i;
      }
      final (cost, found) = _solve(start, (start + shift) % _count, _count);
      if (cost < least) {
        least = cost;
        way = found;
      }
    }
    return way;
  }

  /// Corners become each other if they are not further apart than this share of
  /// the outline.
  static const double _reach = 5 / _count;

  /// The corners that are next to each other on the [way] around both outlines,
  /// in order. The places on the [axes] always belong together.
  List<_Pair> _findPairs(List<_Place> way, List<_Place> axes) {
    final ps = p.findCorners(), qs = q.findCorners();

    // The same place, in the turn that is the nearest to another place.
    double near(double place, double share) =>
        share + (place - share).roundToDouble();

    // How much of a rounded corner shrinks into a sharp one, or into one with
    // another radius: the part that turns as much as the other corner.
    double usedHalf(Corner corner, Corner other, List<Corner> others,
        double place, int side) {
      if (corner.half == 0) return 0;
      final turns = (other.turn / corner.turn).abs();
      if (other.half > 0 && (turns < 0.8 || turns > 1.25)) return 0;
      // Nothing of it if it could as well be a part of one more corner.
      final low = _interpolate(way, place - corner.half, side) - 1e-3;
      final high = _interpolate(way, place + corner.half, side) + 1e-3;
      for (final c in others) {
        if (identical(c, other) || c.turn * corner.turn < 0) continue;
        final middle = near((low + high) / 2, c.middle);
        if (middle > low && middle < high) return 0;
      }
      return corner.half * min(1, turns);
    }

    _Pair pair(Corner a, double s, Corner b, double u) =>
        _Pair(s, u, usedHalf(a, b, qs, s, 0), usedHalf(b, a, ps, u, 1));

    final pairs = <_Pair>[];
    for (final (s, u) in axes) {
      Corner? on(List<Corner> corners, double share) => corners
          .where((c) => (near(share, c.middle) - share).abs() < 1e-3)
          .firstOrNull;
      final a = on(ps, s), b = on(qs, u);
      pairs.add(a != null && b != null && a.turn * b.turn > 0
          ? pair(a, s, b, u)
          : _Pair(s, u));
    }

    final candidates = <(double, Corner, double, Corner, double)>[];
    for (final a in ps) {
      final u = _interpolate(way, a.middle, 0);
      for (final b in qs) {
        if (a.turn * b.turn <= 0) continue;
        final v = near(u, b.middle);
        final distance =
            (v - u).abs() + (_interpolate(way, v, 1) - a.middle).abs();
        if (distance < _reach + (a.half + b.half) / 2) {
          candidates.add((distance, a, a.middle, b, v));
        }
      }
    }
    candidates.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, a, s, b, u) in candidates) {
      // Both outlines have to reach all pairs in the same order, and none of them
      // in the same place.
      final fits = pairs.every((other) {
        final turns = (s - other.p).roundToDouble();
        final x = s - other.p - turns, y = u - other.q - turns;
        return x * y > 0 && min(x.abs(), y.abs()) > 1e-3;
      });
      if (fits) pairs.add(pair(a, s, b, u));
    }
    if (pairs.isEmpty) pairs.add(_Pair(way.first.$1, way.first.$2));

    final first = pairs.first.p;
    return [
      for (final pair in pairs)
        () {
          final turns = ((first - pair.p) - 1e-9).ceilToDouble();
          return _Pair(pair.p + turns, pair.q + turns, pair.pHalf, pair.qHalf);
        }(),
    ]..sort((a, b) => a.p.compareTo(b.p));
  }

  /// The places that describe a match, from the first of the [pairs] to a
  /// [share] of a turn after it. Between them both outlines move on evenly.
  static List<_Place> _placesOf(List<_Pair> pairs, double share) {
    final n = pairs.length;
    // How much of the corners fits between each pair and the next one.
    final room = [
      for (int i = 0; i < n; i++)
        () {
          final a = pairs[i], b = pairs[(i + 1) % n], turn = (i + 1) ~/ n;
          final p = a.pHalf + b.pHalf, q = a.qHalf + b.qHalf;
          return min(p > 0 ? min(1.0, (b.p + turn - a.p) / p) : 1.0,
              q > 0 ? (b.q + turn - a.q) / q : 1.0);
        }(),
    ];
    final places = <_Place>[];
    final end = pairs.first.p + share;
    for (int i = 0; i <= n; i++) {
      final pair = pairs[i % n];
      final p = pair.p + i ~/ n, q = pair.q + i ~/ n;
      final isLast = p > end - 1e-6;
      final isRound = pair.pHalf + pair.qHalf > 0;
      final part = min(room[(i - 1) % n], room[i % n]);
      final pHalf = pair.pHalf * part, qHalf = pair.qHalf * part;
      if (isRound && i > 0) places.add((p - pHalf, q - qHalf));
      places.add((p, q));
      if (isLast) break;
      if (isRound) places.add((p + pHalf, q + qHalf));
    }
    return places;
  }

  /// The place that belongs to [value] on a [way] of one full turn. [side] is 0
  /// if the value is a share of p, and 1 if it is a share of q.
  static double _interpolate(List<_Place> way, double value, int side) {
    double key(_Place place) => side == 0 ? place.$1 : place.$2;
    final turns = ((value - key(way.first)) + 1e-12).floorToDouble();
    final x = value - turns;
    int low = 0, high = way.length - 1;
    while (high - low > 1) {
      final middle = (low + high) >> 1;
      if (key(way[middle]) <= x) {
        low = middle;
      } else {
        high = middle;
      }
    }
    final (s0, u0) = way[low];
    final (s1, u1) = way[high];
    final width = side == 0 ? s1 - s0 : u1 - u0;
    final part =
        width <= 0 ? 0.5 : ((x - key(way[low])) / width).clamp(0.0, 1.0);
    return turns + (side == 0 ? u0 + (u1 - u0) * part : s0 + (s1 - s0) * part);
  }

  /// Cuts both outlines at the nodes of both.
  (OutlineCuts, OutlineCuts) _cut(List<_Place> places) {
    final (s0, u0) = places.first;
    // The way along the match, on which both sides never move back.
    final way = Float64List(places.length);
    for (int i = 0; i < places.length; i++) {
      way[i] = places[i].$1 + places[i].$2;
    }
    double wayAt(double value, int side) {
      double key(int i) => side == 0 ? places[i].$1 : places[i].$2;
      final tolerance = (side == 0 ? p : q).tolerance;
      int i = 1;
      while (i < places.length - 1 && key(i) < value - tolerance) {
        i++;
      }
      if (key(i) > value + tolerance) {
        final part = ((value - key(i - 1)) / (key(i) - key(i - 1)))
            .clamp(0.0, 1.0)
            .toDouble();
        return way[i - 1] + (way[i] - way[i - 1]) * part;
      }
      // The other side may move on alone here, take the middle of that.
      final start = key(i - 1) > value - tolerance ? i - 1 : i;
      while (i < places.length - 1 && key(i + 1) <= value + tolerance) {
        i++;
      }
      // The first place is the middle already, half of this comes before it. The
      // last one is the same place.
      if (start == 0) return way.first;
      if (i == places.length - 1) return way.last;
      return (way[start] + way[i]) / 2;
    }

    _Place placeAt(double at) {
      int i = 0;
      while (i < places.length - 2 && way[i + 1] <= at) {
        i++;
      }
      final width = way[i + 1] - way[i];
      final part =
          width <= 0 ? 0.0 : ((at - way[i]) / width).clamp(0.0, 1.0).toDouble();
      final (a, b) = places[i];
      final (c, d) = places[i + 1];
      return (a + (c - a) * part, b + (d - b) * part);
    }

    // The nodes of an outline in the order in which the match reaches them.
    List<(int, int, double)> nodesOf(Ruler ruler, double start, int side) {
      final n = ruler.outline.length;
      final turns = [
        for (int i = 0; i < n; i++) ((start - ruler.shareOf(i)) - 1e-9).ceil(),
      ];
      int first = 0;
      while (first < n && turns[first] >= turns[(first - 1) % n]) {
        first++;
      }
      first %= n;
      return [
        for (int k = 0; k < n; k++)
          () {
            final i = (first + k) % n;
            return (
              i,
              turns[i],
              wayAt(ruler.shareOf(i) + turns[i], side),
            );
          }(),
      ];
    }

    final ps = nodesOf(p, s0, 0), qs = nodesOf(q, u0, 1);
    final pCuts = <(int, double)>[], qCuts = <(int, double)>[];
    // The segment, and the turn it is in, that the cuts are in.
    var (pNode, pTurn, _) = ps.last;
    var (qNode, qTurn, _) = qs.last;
    pTurn--;
    qTurn--;
    int i = 0, j = 0;
    while (i < ps.length || j < qs.length) {
      final a = i < ps.length ? ps[i].$3 : double.infinity;
      final b = j < qs.length ? qs[j].$3 : double.infinity;
      final isBoth = (a - b).abs() < 1e-3;
      final isQ = isBoth || b < a;
      final (s, u) = placeAt(min(a, b));
      if (isBoth || !isQ) {
        (pNode, pTurn, _) = ps[i++];
        pCuts.add((pNode, 0));
      } else {
        pCuts.add((pNode, p.positionIn(pNode, s - pTurn)));
      }
      if (isQ) {
        (qNode, qTurn, _) = qs[j++];
        qCuts.add((qNode, 0));
      } else {
        qCuts.add((qNode, q.positionIn(qNode, u - qTurn)));
      }
    }

    // Start at the first node of p.
    final first = max(0, pCuts.indexOf((0, 0)));
    OutlineCuts cuts(Ruler ruler, List<(int, double)> cuts) {
      final n = cuts.length;
      final segments = Int32List(n);
      final positions = Float64List(n);
      for (int z = 0; z < n; z++) {
        final (segment, position) = cuts[(first + z) % n];
        segments[z] = segment;
        positions[z] = z > 0 && segments[z - 1] == segment
            ? max(position, positions[z - 1])
            : position;
      }
      return OutlineCuts(ruler.outline.length, segments, positions);
    }

    return (cuts(p, pCuts), cuts(q, qCuts));
  }
}
