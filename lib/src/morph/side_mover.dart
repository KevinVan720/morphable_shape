import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/morph/outline.dart';

/// Moves the sides of an outline to where the edge of a border is.
///
/// The sides of a curve are the lines between its control points.
class SideMover {
  /// The distance is negative for the inside.
  SideMover(this._outline, double distance)
      : _distance = _outline.signedArea < 0 ? -distance : distance,
        _points = [
          for (int i = 0; i < _outline.length; i++)
            ..._outline.controlsOf(i).take(_outline.isLine(i) ? 1 : 3),
        ] {
    for (int side = 0; side < _points.length; side++) {
      final way = _points[(side + 1) % _points.length] - _points[side];
      _directions.add(way.distance < 1e-6 ? null : way / way.distance);
    }
  }

  final Outline _outline;

  /// How far the sides move to the left, seen in their direction.
  final double _distance;

  /// Where each side starts. It ends where the next one starts.
  final List<Offset> _points;

  /// The direction of each side, or null if it has no length.
  final List<Offset?> _directions = [];

  static double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  static double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

  /// Moves all sides at once. Those that vanish on the way are taken out, and the
  /// ones before and after them meet from then on.
  Outline move() {
    final left = [
      for (int side = 0; side < _points.length; side++)
        if (_directions[side] != null) side,
    ];
    while (left.length > 2) {
      // Both change evenly on the way, at least until the next side vanishes.
      final before = _startsOf(left, 0), after = _startsOf(left, _distance);
      double lengthOf(int z, List<Offset> starts) => _dot(
          starts[(z + 1) % left.length] - starts[z], _directions[left[z]]!);

      int? first;
      double least = double.infinity;
      for (int z = 0; z < left.length; z++) {
        final from = lengthOf(z, before), to = lengthOf(z, after);
        if (to >= -1e-6) continue;
        final time = from > 0 ? from / (from - to) : 0.0;
        if (time < least - 1e-9) {
          first = z;
          least = time;
        }
      }
      if (first == null) {
        final result = _connect(left, after);
        final isInsideOut = result.signedArea * _outline.signedArea <= 0;
        return isInsideOut ? _outline.shrink(0) : result;
      }

      final gone = [first];
      final prev = (first - 1) % left.length, next = (first + 1) % left.length;
      if (!_canMeet(left[prev], left[next])) {
        // They are on the same line now, so only one of them is left.
        double rest(int z) {
          final from = lengthOf(z, before);
          return from + (lengthOf(z, after) - from) * least;
        }

        gone.add(rest(prev) < rest(next) ? prev : next);
      }
      final sides = {for (final z in gone) left[z]};
      left.removeWhere(sides.contains);
    }
    return _outline.shrink(0);
  }

  /// Where the sides that are [left] start after they have moved by a [distance].
  List<Offset> _startsOf(List<int> left, double distance) => [
        for (int z = 0; z < left.length; z++)
          _corner(left[(z - 1) % left.length], left[z], distance),
      ];

  Offset _moved(Offset point, Offset direction, [double? distance]) =>
      point + Offset(direction.dy, -direction.dx) * (distance ?? _distance);

  bool _areNeighbors(int side, int next) =>
      (_points[next] - _points[(side + 1) % _points.length]).distance < 0.01;

  /// Whether a side and the [next] one end up at a corner.
  bool _canMeet(int side, int next) =>
      _areNeighbors(side, next) ||
      _cross(_directions[side]!, _directions[next]!).abs() > 1e-3;

  /// Where a side ends and the [next] one starts after they have moved.
  Offset _corner(int side, int next, double distance) {
    final a = _directions[side]!, b = _directions[next]!;
    final cross = _cross(a, b);
    final end = _points[(side + 1) % _points.length];
    if (_areNeighbors(side, next)) {
      // On the outside, corners are as sharp as a canvas would draw them.
      final isOutside = cross * distance > 0;
      final turn = max(isOutside ? 0.125 : 1e-6, 1 + _dot(a, b));
      return end + Offset(a.dy + b.dy, -a.dx - b.dx) * (distance / turn);
    }
    final from = _moved(end, a, distance);
    final to = _moved(_points[next], b, distance);
    return cross.abs() > 1e-3 ? from + a * (_cross(to - from, b) / cross) : to;
  }

  /// The outline with the sides that are [left], which have new [starts].
  Outline _connect(List<int> left, List<Offset> starts) {
    // A side that has vanished is where the next one starts.
    final moved = <Offset>[];
    for (int z = 0; z < left.length; z++) {
      while (moved.length <= left[z]) {
        moved.add(starts[z]);
      }
    }
    while (moved.length < _points.length) {
      moved.add(starts.first);
    }
    final vanished = [for (final direction in _directions) direction != null];
    for (final side in left) {
      vanished[side] = false;
    }

    final builder = OutlineBuilder();
    for (int i = 0, side = 0; i < _outline.length; i++) {
      final start = moved[side];
      if (_outline.isLine(i)) {
        side += 1;
        builder.add(start, null, null, moved[side % moved.length]);
      } else {
        final hasRoom =
            !vanished[side] && !vanished[side + 1] && !vanished[side + 2];
        final end = moved[(side + 3) % moved.length];
        final controls = hasRoom ? _controlsOf(i, side, start, end) : null;
        final (control1, control2) =
            controls ?? (moved[side + 1], moved[side + 2]);
        builder.add(start, control1, control2, end);
        side += 3;
      }
    }
    return builder.build();
  }

  /// The control points that keep a curve at the same distance everywhere, or null
  /// if there are none between its new [start] and [end].
  ///
  /// If only its sides had the right distance, the curve itself would be up to 7 %
  /// off. So it goes through the point where its middle has to be.
  (Offset, Offset)? _controlsOf(
      int segment, int side, Offset start, Offset end) {
    final a = _directions[side], b = _directions[side + 2];
    if (a == null || b == null) return null;
    final turn = _cross(a, b);
    if (turn.abs() < 1e-3) return null;
    final middle = _moved(
        _outline.pointAt(segment, 0.5), _outline.directionAt(segment, 0.5));
    final from = _moved(_points[side], a);
    final to = _moved(_points[(side + 3) % _points.length], b);
    final rest = (middle * 8 - (from + to) * 4) / 3;
    final control1 = from + a * (_cross(rest, b) / turn);
    final control2 = to - b * (_cross(rest, a) / turn);
    final fits = _dot(control1 - start, a) > 0 && _dot(end - control2, b) > 0;
    return fits ? (control1, control2) : null;
  }
}
