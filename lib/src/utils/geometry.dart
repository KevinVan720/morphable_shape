import 'dart:math';

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/ui_data_classes/corner_style.dart';
import 'package:morphable_shape/src/ui_data_classes/shape_side.dart';

extension EdgeOfBox on ShapeSide {
  bool get isHorizontal => this == ShapeSide.top || this == ShapeSide.bottom;

  /// How long this edge is.
  double lengthIn(Size box) => isHorizontal ? box.width : box.height;

  /// How far away the opposite edge is.
  double depthIn(Size box) => isHorizontal ? box.height : box.width;

  /// The point that is [along] this edge, clockwise, and [inside] of it.
  Offset pointIn(Size box, double along, double inside) => switch (this) {
        ShapeSide.top => Offset(along, inside),
        ShapeSide.right => Offset(box.width - inside, along),
        ShapeSide.bottom => Offset(box.width - along, box.height - inside),
        ShapeSide.left => Offset(inside, box.height - along),
      };
}

/// The [box] with corners that are scaled down until they fit into it.
RRect fitCorners(Rect box, BorderRadius radius) {
  Radius finite(Radius radius) =>
      radius.clamp(minimum: Radius.zero, maximum: const Radius.circular(1e6));
  return RRect.fromRectAndCorners(
    box,
    topLeft: finite(radius.topLeft),
    topRight: finite(radius.topRight),
    bottomLeft: finite(radius.bottomLeft),
    bottomRight: finite(radius.bottomRight),
  ).scaleRadii();
}

extension OffsetInBox on Offset {
  /// The point of a box from [Offset.zero] to [size] that is closest to this one.
  Offset clampTo(Size size) => Offset(clampDouble(dx, 0, max(0, size.width)),
      clampDouble(dy, 0, max(0, size.height)));

  Offset round(int digits) {
    final factor = pow(10.0, digits).toDouble();
    double rounded(double value) {
      final result = (value * factor).roundToDouble() / factor;
      // What is too large to be rounded, and -0.0.
      return result.isFinite ? result + 0.0 : value;
    }

    return Offset(rounded(dx), rounded(dy));
  }
}

/// The length of the third side of a triangle, across from an [angle] between two
/// sides with the lengths [a] and [b].
double thirdSide(double a, double b, double angle) =>
    sqrt(a * a + b * b - 2 * a * b * cos(angle));

/// The angle across from the side [c] of a triangle.
double angleAcross(double c, double a, double b) =>
    acos((a * a + b * b - c * c) / (2 * a * b));

/// The start, the control points and the end of each curve that a part of an
/// ellipse consists of.
///
/// It is cut in half [splitTimes] times, or until no curve turns by more than 45
/// degrees. An angle of 0 is cut as well, so that a shape always has as many
/// nodes.
List<Offset> arcToCubics(Rect ellipse, double startAngle, double sweepAngle,
    {int? splitTimes}) {
  if (splitTimes == null ? sweepAngle.abs() > pi / 4 : splitTimes > 0) {
    final half = sweepAngle / 2;
    final times = splitTimes == null ? null : splitTimes - 1;
    return arcToCubics(ellipse, startAngle, half, splitTimes: times)
      ..addAll(
          arcToCubics(ellipse, startAngle + half, half, splitTimes: times));
  }
  final center = ellipse.center;
  final width = ellipse.width / 2, height = ellipse.height / 2;
  final tangent = tan(sweepAngle / 2);
  final reach = sin(sweepAngle) * (sqrt(4 + 3 * tangent * tangent) - 1) / 3;
  final endAngle = startAngle + sweepAngle;
  // Each of them is needed for a point and for its direction.
  final cos1 = cos(startAngle), sin1 = sin(startAngle);
  final cos2 = cos(endAngle), sin2 = sin(endAngle);
  final start = center + Offset(width * cos1, height * sin1);
  final end = center + Offset(width * cos2, height * sin2);
  return [
    start,
    start + Offset(-width * sin1, height * cos1) * reach,
    end - Offset(-width * sin2, height * cos2) * reach,
    end,
  ];
}

extension NodeBuilder on List<DynamicNode> {
  void addPoint(Offset position) => add(DynamicNode(position: position));

  /// Adds a curve from the last node to [end].
  void cubicTo(Offset control1, Offset control2, Offset end) {
    last.next = control1;
    add(DynamicNode(position: end, prev: control2));
  }

  /// Adds a part of an ellipse, see [arcToCubics].
  void addArc(Rect ellipse, double startAngle, double sweepAngle,
      {int? splitTimes}) {
    final points =
        arcToCubics(ellipse, startAngle, sweepAngle, splitTimes: splitTimes);
    addPoint(points.first);
    for (int i = 0; i < points.length; i += 4) {
      cubicTo(points[i + 1], points[i + 2], points[i + 3]);
    }
  }

  /// Adds the corner that a circle with a [radius] around a [center] would round
  /// off, from one of its angles to another one.
  void addCorner(CornerStyle style, Offset center, double radius,
      double startAngle, double sweepAngle) {
    final start = center + Offset.fromDirection(startAngle, radius);
    final end = center + Offset.fromDirection(startAngle + sweepAngle, radius);
    switch (style) {
      case CornerStyle.rounded:
        addArc(Rect.fromCircle(center: center, radius: radius), startAngle,
            sweepAngle,
            splitTimes: 1);
      case CornerStyle.concave:
        // The circle around the tip of the corner through the same two points.
        final half = sweepAngle / 2;
        final tip = center +
            Offset.fromDirection(startAngle + half, radius / cos(half));
        addArc(
            Rect.fromCircle(center: tip, radius: (radius * tan(half)).abs()),
            startAngle - (pi / 2) * sweepAngle.sign,
            sweepAngle - pi * sweepAngle.sign,
            splitTimes: 1);
      case CornerStyle.straight:
        addCut(start, end);
      case CornerStyle.cutout:
        addPoint(start);
        addPoint(center);
        addPoint(end);
    }
  }

  /// Adds a straight line with as many nodes as every other corner.
  void addCut(Offset start, Offset end) {
    addPoint(start);
    addPoint((start + end) / 2);
    addPoint(end);
  }
}
