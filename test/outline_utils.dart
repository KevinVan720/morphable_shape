import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/ruler.dart';
import 'package:morphable_shape/src/morph/shape_outline.dart';

/// The outline of a [shape] and its border, with its top left corner at the
/// origin.
ShapeOutline shapeOutlineOf(ShapeBorder shape, Size size) =>
    ShapeOutline.of(shape, size, TextDirection.ltr);

/// The outline of a [shape] with its top left corner at the origin.
Outline outlineOf(ShapeBorder shape, Size size) =>
    shapeOutlineOf(shape, size).outer;

/// Points along an outline: one for each line, and [perCurve] for each curve.
List<Offset> pointsOf(Outline outline, {int perCurve = 8}) => [
      for (int i = 0; i < outline.length; i++)
        if (outline.isLine(i))
          outline.pointAt(i, 0)
        else
          for (int k = 0; k < perCurve; k++) outline.pointAt(i, k / perCurve),
    ];

/// Points along the longest contour of a [path], [step] pixels apart.
List<Offset> pointsOfPath(Path path, {double step = 0.5}) {
  final metrics = path.computeMetrics(forceClosed: true).toList();
  if (metrics.isEmpty) return [];
  final longest = metrics.reduce((a, b) => b.length > a.length ? b : a);
  return [
    for (double at = 0; at < longest.length; at += step)
      longest.getTangentForOffset(at)!.position,
  ];
}

/// How far the worst of the [points] is from the closed line through [others].
double farthest(List<Offset> points, List<Offset> others) {
  double worst = 0;
  for (final point in points) {
    double nearest = double.infinity;
    for (int i = 0; i < others.length; i++) {
      final from = others[i], way = others[(i + 1) % others.length] - from;
      final to = point - from;
      final t = way.distanceSquared == 0
          ? 0.0
          : ((to.dx * way.dx + to.dy * way.dy) / way.distanceSquared)
              .clamp(0.0, 1.0);
      nearest = min(nearest, (to - way * t).distanceSquared);
    }
    worst = max(worst, nearest);
  }
  return sqrt(worst);
}

/// Expects that a [path] is nowhere more than a tenth of a pixel away from the
/// [expected] one.
void expectSamePath(Path path, Path expected, {String? reason}) {
  for (final (a, b) in [(path, expected), (expected, path)]) {
    // A line through points on a path cuts off a bit of its corners.
    expect(farthest(pointsOfPath(a, step: 2), pointsOfPath(b, step: 0.25)),
        lessThan(0.1),
        reason: reason);
  }
}

/// The largest distance between two outlines, in pixels.
double distanceBetween(Outline a, Outline b, {int perCurve = 8}) {
  final x = pointsOf(a, perCurve: perCurve);
  final y = pointsOf(b, perCurve: perCurve);
  return max(farthest(x, y), farthest(y, x));
}

double areaOf(List<Offset> points) {
  double area = 0;
  for (int i = 0; i < points.length; i++) {
    final a = points[i], b = points[(i + 1) % points.length];
    area += a.dx * b.dy - b.dx * a.dy;
  }
  return area.abs() / 2;
}

/// Whether the closed line through [points] crosses itself.
bool crossesItself(List<Offset> points, {double tolerance = 0.01}) {
  double side(Offset a, Offset b, Offset c) =>
      (b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx);
  bool areApart(double a, double b) =>
      a > tolerance && b < -tolerance || a < -tolerance && b > tolerance;
  final n = points.length;
  for (int i = 0; i < n; i++) {
    final a = points[i], b = points[(i + 1) % n];
    final box = Rect.fromPoints(a, b);
    for (int k = i + 2; k < n; k++) {
      if (i == 0 && k == n - 1) continue;
      final c = points[k], d = points[(k + 1) % n];
      if (min(c.dx, d.dx) > box.right ||
          max(c.dx, d.dx) < box.left ||
          min(c.dy, d.dy) > box.bottom ||
          max(c.dy, d.dy) < box.top) {
        continue;
      }
      if (areApart(side(a, b, c), side(a, b, d)) &&
          areApart(side(c, d, a), side(c, d, b))) {
        return true;
      }
    }
  }
  return false;
}

extension PlaceOnOutline on Ruler {
  /// The point at a [share] of the way around.
  Offset at(double share) => (Walk(this)..goTo(share)).point;
}

extension OutlineStart on Outline {
  /// The same outline, but it starts at a place in a [segment].
  Outline startingAt(int segment, double position) {
    final n = length, isNode = position == 0;
    return cut([
      for (int i = 0; i < n; i++) (segment + i) % n,
      if (!isNode) segment,
    ], [
      position,
      for (int i = isNode ? 1 : 0; i < n; i++) 0,
    ]);
  }
}
