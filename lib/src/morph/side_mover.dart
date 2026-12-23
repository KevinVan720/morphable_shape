import 'dart:collection';
import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/morph/outline.dart';

/// Moves the sides of an outline to where the edge of a border is.
///
/// The sides of a curve are the lines between its control points.
class SideMover {
  /// The distance is negative for the inside.
  ///
  /// If the outline is only a [Outline.part] of another one, that is the [whole].
  /// Then both of its ends stay where they are, seen along the outline.
  SideMover(this._outline, double distance, {Outline? whole})
      : _isOpen = whole != null,
        _isInward = distance < 0,
        _distance = (whole ?? _outline).signedArea < 0 ? -distance : distance,
        _points = [
          for (int i = 0; i < _outline.length; i++)
            ..._outline.controlsOf(i).take(_outline.isLine(i) ? 1 : 3),
        ] {
    for (int side = 0; side < _points.length; side++) {
      final way = _points[(side + 1) % _points.length] - _points[side];
      _directions.add(way.distance < 1e-6 ? null : way / way.distance);
    }
    if (!_isInward) _cutTips();
  }

  /// Turns a side without a length into one that cuts off a sharp tip, as far away
  /// from it as the sides next to it.
  void _cutTips() {
    final n = _points.length;
    final sides = [
      for (int side = 0; side < n; side++)
        if (_directions[side] != null) side,
    ];
    for (int z = 0; z < sides.length; z++) {
      final side = sides[z], next = sides[(z + 1) % sides.length];
      final a = _directions[side]!, b = _directions[next]!;
      final isTip = !_isGap(side) &&
          !_isGap(next) &&
          _areNeighbors(side, next) &&
          1 + _dot(a, b) < _sharpest &&
          _cross(a, b) * _distance > -1e-9;
      if (!isTip) continue;
      _isExact = false;
      if ((next - side) % n == 1) continue;
      // Both sides can go back and forth on the same line.
      final way = a + b + Offset(-a.dy, a.dx) * (1e-6 * _distance.sign);
      _directions[(side + 1) % n] = way / way.distance;
    }
  }

  final Outline _outline;
  final bool _isOpen, _isInward;

  /// How far the sides move to the left, seen in their direction.
  final double _distance;

  /// Where each side starts. It ends where the next one starts.
  final List<Offset> _points;

  /// The direction of each side, or null if it has no length.
  final List<Offset?> _directions = [];

  static double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  static double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

  /// Whether a side is the line back to the start of an open outline.
  bool _isGap(int side) => _isOpen && side == _points.length - 1;

  /// Whether a stroke along the outline that [move] has returned looks the same
  /// as one that was moved itself. Its corners are too sharp where a side has
  /// vanished, and sharp tips are cut off.
  bool get isExact => _isExact;
  bool _isExact = true;

  /// Moves all sides at once. Those that vanish on the way are taken out, and the
  /// ones before and after them meet from then on.
  Outline move() {
    final n = _points.length;
    final left = {
      for (int side = 0; side < n; side++)
        if (_directions[side] != null) side,
    };
    // Which sides are next to each other.
    final prev = List.filled(n, 0), next = List.filled(n, 0);
    int last = left.lastOrNull ?? 0;
    for (final side in left) {
      prev[side] = last;
      last = next[last] = side;
    }

    /// How long a side is once it has moved by a part of the distance.
    double lengthOf(int side, double part) => _dot(
        _corner(side, next[side], _distance * part) -
            _corner(prev[side], side, _distance * part),
        _directions[side]!);

    // When each side vanishes, if it does. Lengths change evenly on the way, at
    // least until the next side is gone.
    final times = List.filled(n, double.infinity);
    final vanishing = SplayTreeSet<int>((a, b) {
      final order = times[a].compareTo(times[b]);
      return order != 0 ? order : a - b;
    });
    void update(int side) {
      if (_isGap(side)) return;
      vanishing.remove(side);
      final from = lengthOf(side, 0), to = lengthOf(side, 1);
      times[side] = switch (to) {
        >= -1e-6 => double.infinity,
        _ => from > 0 ? from / (from - to) : 0,
      };
      if (times[side].isFinite) vanishing.add(side);
    }

    void remove(int side) {
      _isExact = false;
      vanishing.remove(side);
      left.remove(side);
      next[prev[side]] = next[side];
      prev[next[side]] = prev[side];
    }

    if (_isInward) {
      // A part without any width has no inside.
      for (int a in left.toList()) {
        int b = next[a];
        while (left.length > 2 && left.contains(a) && _comesBack(a, b)) {
          final difference = lengthOf(a, 0) - lengthOf(b, 0);
          if (difference < 0.01) {
            remove(a);
            a = prev[a];
          }
          if (difference > -0.01) {
            remove(b);
            b = next[b];
          }
        }
      }
    }
    left.forEach(update);
    while (left.length > 2 && vanishing.isNotEmpty) {
      final gone = vanishing.first;
      final time = times[gone];
      remove(gone);
      int a = prev[gone], b = next[gone];
      while (left.length > 2 && !_canMeet(a, b)) {
        // They are on the same line now, so only one of them is left.
        if (lengthOf(a, time) < lengthOf(b, time)) {
          remove(a);
          a = prev[a];
        } else {
          remove(b);
          b = next[b];
        }
      }
      update(a);
      update(b);
    }
    if (left.length < (_isOpen ? 2 : 3)) return _outline.shrink(0);
    final result = _connect(left.toList(),
        [for (final side in left) _corner(prev[side], side, _distance)]);
    if (_isOpen) return result;
    final isInsideOut = result.signedArea * _outline.signedArea <= 0;
    return isInsideOut ? _outline.shrink(0) : result;
  }

  Offset _moved(Offset point, Offset direction, [double? distance]) =>
      point + Offset(direction.dy, -direction.dx) * (distance ?? _distance);

  bool _areNeighbors(int side, int next) =>
      (_points[next] - _points[(side + 1) % _points.length]).distance < 0.01;

  /// Whether the [next] side goes back over the same line.
  bool _comesBack(int side, int next) =>
      !_isGap(side) &&
      !_isGap(next) &&
      _areNeighbors(side, next) &&
      1 + _dot(_directions[side]!, _directions[next]!) < 1e-6;

  /// Whether a side and the [next] one end up at a corner.
  bool _canMeet(int side, int next) =>
      _isGap(side) ||
      _isGap(next) ||
      _areNeighbors(side, next) ||
      _cross(_directions[side]!, _directions[next]!).abs() > 1e-3;

  /// How far two directions differ at the sharpest corner that a canvas draws,
  /// which is four times as far away as the edge of a stroke.
  static const double _sharpest = 0.125;

  /// Where a side ends and the [next] one starts after they have moved.
  Offset _corner(int side, int next, double distance) {
    final a = _directions[side]!, b = _directions[next]!;
    final cross = _cross(a, b);
    final end = _points[(side + 1) % _points.length];
    if (_isGap(side)) return _moved(_points[next], b, distance);
    if (_isGap(next)) return _moved(end, a, distance);
    if (!_areNeighbors(side, next)) {
      final from = _moved(end, a, distance);
      final to = _moved(_points[next], b, distance);
      return cross.abs() > 1e-3
          ? from + a * (_cross(to - from, b) / cross)
          : to;
    }
    final turn = 1 + _dot(a, b);
    if (turn < _sharpest) _isExact = false;
    // If the outline comes back on the same line, it is a tip and not a notch.
    final isOutside = cross.abs() < 1e-9 ? !_isInward : cross * distance > 0;
    if (isOutside) {
      // Corners are as sharp as a canvas would draw them.
      return end +
          Offset(a.dy + b.dy, -a.dx - b.dx) * (distance / max(_sharpest, turn));
    }
    // The sharper a tip is, the further its corner moves back.
    final back = turn < 1e-6 ? 1e4 : min(1e4, cross.abs() / turn);
    return _moved(end, a, distance) - a * (distance.abs() * back);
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
