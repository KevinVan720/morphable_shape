import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/rounded_rectangle.dart';
import 'package:morphable_shape/src/ui_data_classes/corner_style.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_rectangle_styles.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';
import 'package:morphable_shape/src/utils/scaled_side.dart';

/// A box with corners that can be round, straight, or cut out.
class RectangleShapeBorder extends MorphableShapeBorder {
  /// Creates a box. Its corners are sharp unless they have a [borderRadius].
  const RectangleShapeBorder({
    BorderSide side = BorderSide.none,
    this.borderRadius = BorderRadius.zero,
    this.cornerStyles = const RectangleCornerStyles.all(CornerStyle.rounded),
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  }) : super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a
  /// percentage.
  factory RectangleShapeBorder.fromJson(Map<dynamic, dynamic> map,
      {Size? size}) {
    final saved = SavedShape(map, size);
    final shape = const RectangleShapeBorder().copyWith(
      borderRadius: saved.corners(),
      cornerStyles: saved.cornerStyles(),
    );
    return shape.copyWith(side: saved.borderOf(shape));
  }

  /// How large each corner is.
  ///
  /// If they don't fit into the box, all of them are scaled down by the same
  /// amount. So a very large radius makes the ends of the box round.
  final BorderRadiusGeometry borderRadius;

  /// What each corner looks like, if it has a radius.
  ///
  /// These don't follow the text direction, also if the [borderRadius] does.
  final RectangleCornerStyles cornerStyles;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'Rectangle',
        'border': sideToJson(side),
        'borderRadius': cornersToJson(borderRadius),
        'cornerStyles': cornerStyles.toJson(),
      };

  @override
  RectangleShapeBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
    RectangleCornerStyles? cornerStyles,
  }) {
    return RectangleShapeBorder(
      side: side ?? this.side,
      borderRadius: borderRadius ?? this.borderRadius,
      cornerStyles: cornerStyles ?? this.cornerStyles,
    );
  }

  @override
  RectangleShapeBorder scale(double t) =>
      copyWith(side: side.scaled(t), borderRadius: borderRadius * t);

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is RectangleShapeBorder || shape is RoundedRectangleShapeBorder;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    final box = fitCorners(rect, borderRadius.resolve(textDirection));
    final nodes = <DynamicNode>[];
    for (final (corner, radius, inside, startAngle, style) in [
      (
        rect.topRight,
        box.trRadius,
        const Offset(-1, 1),
        -pi / 2,
        cornerStyles.topRight
      ),
      (
        rect.bottomRight,
        box.brRadius,
        const Offset(-1, -1),
        0.0,
        cornerStyles.bottomRight
      ),
      (
        rect.bottomLeft,
        box.blRadius,
        const Offset(1, -1),
        pi / 2,
        cornerStyles.bottomLeft
      ),
      (
        rect.topLeft,
        box.tlRadius,
        const Offset(1, 1),
        pi,
        cornerStyles.topLeft
      ),
    ]) {
      final Radius(:x, :y) = radius;
      final center = corner + inside.scale(x, y);
      final start = center + Offset(x * cos(startAngle), y * sin(startAngle));
      final end = center + Offset(-x * sin(startAngle), y * cos(startAngle));
      Rect ellipse(Offset center) =>
          Rect.fromCenter(center: center, width: 2 * x, height: 2 * y);
      switch (style) {
        case CornerStyle.rounded:
          nodes.addArc(ellipse(center), startAngle, pi / 2, splitTimes: 1);
        case CornerStyle.concave:
          nodes.addArc(ellipse(corner), startAngle - pi / 2, -pi / 2,
              splitTimes: 1);
        case CornerStyle.straight:
          nodes.addCut(start, end);
        case CornerStyle.cutout:
          nodes
            ..addPoint(start)
            ..addPoint(center)
            ..addPoint(end);
      }
    }
    return DynamicPath(size: rect.size, nodes: nodes);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RectangleShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side &&
          other.borderRadius == borderRadius &&
          other.cornerStyles == cornerStyles;

  @override
  int get hashCode => Object.hash(side, borderRadius, cornerStyles);
}
