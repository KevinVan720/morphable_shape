import 'dart:math';
import 'dart:ui' show Offset, Path, PathMetric, Tangent;

import 'package:morphable_shape/src/morph/outline.dart';

/// Finds the nodes of a path, and fits curves between them.
///
/// Flutter doesn't tell what a [Path] was made of, only which points are on it.
/// The nodes are put where a path does something that it does in every size. So
/// it is still known which of them belong together when a shape is resized.
class PathReader {
  PathReader(this._contour, this.tolerance);

  /// How far the curves may be away from the path, in pixels.
  final double tolerance;

  final PathMetric _contour;
  late final double length = _contour.length;

  /// All contours of a [path] with a length. The longest one comes first.
  static List<PathMetric> contoursOf(Path path) {
    final contours = [
      for (final contour in path.computeMetrics(forceClosed: true))
        if (contour.length > 1e-3) contour,
    ];
    if (contours.isEmpty) return contours;
    final longest = contours.reduce((a, b) => b.length > a.length ? b : a);
    return [longest, ...contours.where((c) => !identical(c, longest))];
  }

  Tangent _at(double distance) =>
      _contour.getTangentForOffset(distance.clamp(0.0, length))!;

  static const int _steps = 128;
  late final double _step = length / _steps;
  late final List<Tangent> _samples = [
    for (int i = 0; i <= _steps; i++) _at(_step * i),
  ];

  /// Some places between two others, and how far on the way they are.
  List<(double, Tangent)> _between(double from, double to) {
    final first = from ~/ _step + 1, last = (to / _step).ceil() - 1;
    if (last - first < 3) {
      return [
        for (final share in const [0.2, 0.4, 0.6, 0.8])
          (share, _at(from + (to - from) * share)),
      ];
    }
    return [
      for (int i = first; i <= last; i++)
        ((_step * i - from) / (to - from), _samples[i]),
    ];
  }

  static double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

  /// The angle between two directions in radians.
  static double _turn(Offset a, Offset b) =>
      atan2(_cross(a, b), a.dx * b.dx + a.dy * b.dy);

  /// How much the path turns right here, which is a lot at a corner.
  double _turnAt(double distance) =>
      _turn(_at(distance - 1e-3).vector, _at(distance + 1e-3).vector);

  static bool _isSame(Offset a, Offset b) => _turn(a, b).abs() < 1e-6;

  /// The first place between two others that is [after] something.
  static double _search(
      double low, double high, bool Function(double distance) after) {
    while (high - low > 1e-3) {
      final middle = (low + high) / 2;
      after(middle) ? high = middle : low = middle;
    }
    return (low + high) / 2;
  }

  /// Adds the contour to [builder].
  void addTo(OutlineBuilder builder) {
    final nodes = [..._findNodes()..sort(), length];
    for (int i = 1; i < nodes.length; i++) {
      _fit(builder, nodes[i - 1], nodes[i]);
    }
  }

  /// The places where the path starts, where it has a corner, where its lines
  /// start and end, and where its curves are the outermost or bend the other way.
  List<double> _findNodes() {
    const steps = _steps;
    final step = _step;
    final directions = [for (final sample in _samples) sample.vector];
    final turns = [
      for (int i = 0; i < steps; i++) _turn(directions[i], directions[i + 1]),
    ];
    // Only a line has exactly the same direction everywhere.
    final lines = [
      for (int i = 0; i < steps; i++)
        directions[i] == directions[i + 1] &&
            directions[i] == _at(step * (i + 0.5)).vector,
    ];

    final nodes = <double>[0];
    double sign(double value, double error) =>
        value.abs() < error ? 0 : value.sign;
    double dx(double distance) => sign(_at(distance).vector.dx, 1e-4);
    double dy(double distance) => sign(_at(distance).vector.dy, 1e-4);
    double bend(double distance) => sign(_turnAt(distance), 1e-6);

    // Which way the path went and bent since the last node, and up to where.
    final last = <(double, double)?>[null, null, null];
    void follow(double to, Offset direction, [double turn = 0]) {
      for (final (k, now, at, of) in [
        (0, sign(direction.dx, 1e-4), to, dx),
        (1, sign(direction.dy, 1e-4), to, dy),
        (2, sign(turn, 1e-3), to - step, bend),
      ]) {
        if (now == 0) continue;
        if (last[k] case (final before, final from) when before != now) {
          // There can be a line in between. If it has no length it also gets two
          // nodes, or a box would lose some of them when its corners meet.
          nodes
            ..add(_search(from, to, (d) => of(d) != before))
            ..add(_search(from, to, (d) => of(d) == now));
        }
        last[k] = (now, at);
      }
    }

    void startAt(double distance, Offset direction) {
      last.fillRange(0, 3, null);
      follow(distance, direction);
    }

    startAt(1e-3, _at(1e-3).vector);
    for (int i = 0; i < steps; i++) {
      final from = step * i, to = step * (i + 1);
      final a = directions[i], b = directions[i + 1];
      final wasLine = lines[(i - 1) % steps];
      final willBeLine = lines[(i + 1) % steps];
      if (lines[i] || wasLine && willBeLine && turns[i].abs() < 1e-5) {
        startAt(to, b);
        continue;
      }
      final around =
          min(turns[(i - 1) % steps].abs(), turns[(i + 1) % steps].abs());
      if (turns[i].abs() > 1.5 * max(0.01, around)) {
        final corner = _search(from, to, (distance) {
          final direction = _at(distance).vector;
          return _turn(a, direction).abs() >= _turn(direction, b).abs();
        });
        if (_turnAt(corner).abs() > 0.08) {
          follow(corner - 1e-3, _at(corner - 1e-3).vector);
          nodes.add(corner);
          startAt(corner + 1e-3, _at(corner + 1e-3).vector);
          follow(to, b);
          continue;
        }
      }
      if (wasLine) nodes.add(_search(from, to, (d) => _at(d).vector != a));
      follow(to, b, turns[i]);
      if (willBeLine) nodes.add(_search(from, to, (d) => _at(d).vector == b));
    }
    return nodes;
  }

  /// The place between two others at which the path runs in a [direction]. It
  /// has to bend towards it all the way.
  double _whereParallel(double from, double to, Offset direction) {
    double low = from, high = to;
    double atLow = _cross(_at(low + 1e-3).vector, direction);
    double atHigh = _cross(_at(high - 1e-3).vector, direction);
    if (atLow * atHigh >= 0) return (from + to) / 2;
    double at = low;
    for (int i = 0; high - low > 1e-3; i++) {
      // In an arc the first try is right. If the path bends more at one end, it
      // takes some of them, and it helps to look in the middle in between.
      final share = i.isEven ? atLow / (atLow - atHigh) : 0.5;
      at = low + (high - low) * share;
      final turn = _cross(_at(at).vector, direction);
      if (turn.abs() < 1e-5) break;
      if (turn * atLow > 0) {
        (low, atLow) = (at, turn);
      } else {
        (high, atHigh) = (at, turn);
      }
    }
    return at;
  }

  void _fit(OutlineBuilder builder, double from, double to,
      {bool isPart = false}) {
    final inset = min(1e-3, (to - from) / 8);
    final a = _at(from + inset).vector, b = _at(to - inset).vector;
    final start = _at(from).position, end = _at(to).position;
    final samples = _between(from, to);
    if (_isSame(a, b) &&
        samples.every((sample) => _isSame(a, sample.$2.vector))) {
      return builder.add(start, null, null, end);
    }
    double handle1 = (to - from) / 3, handle2 = handle1;
    final way = end - start;
    // How far it is from both ends to where their directions meet.
    final most1 = _cross(way, b) / _cross(a, b);
    final most2 = _cross(a, way) / _cross(a, b);
    if (min(most1, most2) > 0) {
      // The point that is the furthest from the straight way between both ends.
      // It is still the same one if the shape is stretched.
      final top = _at(_whereParallel(from, to, way)).position - start;
      final x = _cross(top, b) / _cross(way, b);
      final y = _cross(a, top) / _cross(a, way);
      // An arc is there halfway, and other parts are too short to matter.
      final t = isPart || (x + y - 1).abs() < 2e-3 ? 0.5 : _timeAt(x, y);
      final u = 1 - t, end = t * t * (3 - 2 * t);
      final share1 = (x - end) / (3 * u * u * t);
      final share2 = (end - y) / (3 * u * t * t);
      // With longer handles, a part of the curve would run backwards.
      if (min(share1, share2) > 0) {
        handle1 = min(share1, 1) * most1;
        handle2 = min(share2, 1) * most2;
      }
    }
    final control1 = start + a * handle1;
    final control2 = end - b * handle2;

    // Whether one curve is enough must not depend on the size.
    final limit = isPart ? tolerance : max(0.01, (to - from) * 5e-4);
    final isClose = samples.every((sample) =>
        _distance(
            sample.$2.position, sample.$1, start, control1, control2, end) <=
        limit);
    if (isClose || to - from < length / 1024) {
      return builder.add(start, control1, control2, end);
    }
    double last = from;
    void addUntil(double next) {
      _fit(builder, last, next, isPart: true);
      last = next;
    }

    if (isPart) {
      addUntil((from + to) / 2);
    } else {
      // Most of them are where a flat curve begins to bend, as in a superellipse.
      final turn = _turn(a, b);
      for (final share in const [
        1 / 64, 1 / 16, 1 / 4, 1 / 2, 3 / 4, 15 / 16, 63 / 64, //
      ]) {
        addUntil(_whereParallel(
            last, to, Offset.fromDirection(a.direction + turn * share)));
      }
    }
    addUntil(to);
  }

  /// When a curve is at the point that is the furthest from the straight way
  /// between its ends, from 0 to 1. The curve goes from (0, 0) to (1, 1), starts
  /// to the right and ends upwards. The point is at ([x], [y]).
  static double _timeAt(double x, double y) {
    double error(double t) =>
        t * t * (2 * t - 3) + x * (3 * t - 1) + y * (2 - 3 * t);
    // A curve can't be there earlier or later.
    double low = 1 / 3, high = 2 / 3;
    final atLow = error(low);
    if (atLow * error(high) >= 0) return 0.5;
    for (int i = 0; i < 30; i++) {
      final middle = (low + high) / 2;
      error(middle) * atLow > 0 ? low = middle : high = middle;
    }
    return high;
  }

  /// How far away a point is from a curve, which it should be on at about [t].
  static double _distance(
      Offset point, double t, Offset p0, Offset p1, Offset p2, Offset p3) {
    Offset rest = Offset.zero;
    // Newton's method: walk along the curve until the point is beside it.
    for (int i = 0; i < 10; i++) {
      final u = 1 - t;
      rest = point -
          p0 * (u * u * u) -
          p1 * (3 * u * u * t) -
          p2 * (3 * u * t * t) -
          p3 * (t * t * t);
      final slope = (p1 - p0) * (3 * u * u) +
          (p2 - p1) * (6 * u * t) +
          (p3 - p2) * (3 * t * t);
      if (slope.distanceSquared < 1e-12) break;
      final step =
          (rest.dx * slope.dx + rest.dy * slope.dy) / slope.distanceSquared;
      if (step.abs() < 1e-2) return _cross(rest, slope).abs() / slope.distance;
      t = (t + step).clamp(0.0, 1.0);
    }
    return rest.distance;
  }
}
