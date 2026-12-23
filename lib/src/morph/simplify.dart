import 'dart:ui' show Offset;

import 'package:morphable_shape/src/morph/outline.dart';

/// Leaves out the nodes of outlines that can't be seen.
///
/// Every morph cuts both of its outlines at the nodes of the other one. Without
/// this, a shape that is interrupted again and again would get more and more.
///
/// The [outlines] have to have the same number of segments, and they lose the
/// same nodes. A segment is only joined with the one before it if [canJoin] says
/// so. Also returns the first of the old segments that each new one is made of.
(List<Outline>, List<int>) simplify(
    List<Outline> outlines, bool Function(int segment) canJoin,
    {double tolerance = 0.03}) {
  final joined = [for (final _ in outlines) <_Part>[]];
  final firsts = <int>[];
  for (int i = 0; i < outlines.first.length; i++) {
    final parts = [for (final outline in outlines) _Part.of(outline, i)];
    final together = firsts.isEmpty || !canJoin(i)
        ? const <_Part?>[null]
        : [
            for (int k = 0; k < parts.length; k++)
              joined[k].last.join(parts[k], tolerance),
          ];
    final isJoined = !together.contains(null);
    for (int k = 0; k < parts.length; k++) {
      if (isJoined) joined[k].removeLast();
      joined[k].add(isJoined ? together[k]! : parts[k]);
    }
    if (!isJoined) firsts.add(i);
  }
  return (
    [
      for (final parts in joined)
        (() {
          final builder = OutlineBuilder();
          for (final part in parts) {
            builder.add(part.p0, part.isLine ? null : part.p1,
                part.isLine ? null : part.p2, part.p3);
          }
          return builder.build();
        })(),
    ],
    firsts,
  );
}

/// One or more segments of an outline, as a single curve.
class _Part {
  _Part(this.p0, this.p1, this.p2, this.p3, this.isLine, this._checks);

  factory _Part.of(Outline outline, int segment) {
    final [p0, p1, p2, p3] = outline.controlsOf(segment);
    return _Part(p0, p1, p2, p3, outline.isLine(segment), [
      for (final t in const [0.25, 0.5, 0.75]) (t, outline.pointAt(segment, t)),
    ]);
  }

  final Offset p0, p1, p2, p3;
  final bool isLine;

  /// Points of the old outline, and where on this curve they should be.
  final List<(double, Offset)> _checks;

  bool get _isPoint =>
      (p3 - p0).distance < 1e-6 &&
      (p1 - p0).distance < 1e-6 &&
      (p2 - p0).distance < 1e-6;

  Offset _at(double t) {
    final u = 1 - t;
    return p0 * (u * u * u) +
        p1 * (3 * u * u * t) +
        p2 * (3 * u * t * t) +
        p3 * (t * t * t);
  }

  /// A single curve instead of this one and the [next] one, or null if that
  /// would look different.
  _Part? join(_Part next, double tolerance) {
    if (_isPoint) return next;
    if (next._isPoint) return this;
    // Where a curve is cut, the lengths of both handles tell the position.
    final before = (p3 - p2).distance, after = (next.p1 - next.p0).distance;
    if (before < 1e-6 || after < 1e-6) return null;
    final t = before / (before + after);
    final start = p0, end = next.p3;
    final isStraight = isLine && next.isLine;
    final curve = _Part(
      start,
      isStraight ? start + (end - start) / 3 : start + (p1 - start) / t,
      isStraight ? end - (end - start) / 3 : end - (end - next.p2) / (1 - t),
      end,
      isStraight,
      [
        for (final (at, point) in _checks) (at * t, point),
        (t, p3),
        for (final (at, point) in next._checks) (t + at * (1 - t), point),
      ],
    );
    for (final (at, point) in curve._checks) {
      if ((curve._at(at) - point).distance > tolerance) return null;
    }
    return curve;
  }
}
