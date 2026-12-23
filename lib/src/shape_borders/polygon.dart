import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/ui_data_classes/corner_style.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';
import 'package:morphable_shape/src/utils/scaled_side.dart';

/// A polygon with equal sides. The first corner is at the top.
///
/// If the box is not a square, the polygon is stretched.
class PolygonShapeBorder extends MorphableShapeBorder {
  /// Creates a polygon with a number of [sides], which has to be at least 3.
  const PolygonShapeBorder({
    BorderSide side = BorderSide.none,
    this.sides = 5,
    this.cornerRadius = 0,
    this.cornerStyle = CornerStyle.rounded,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  })  : assert(sides >= 3),
        super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a
  /// percentage.
  factory PolygonShapeBorder.fromJson(Map<dynamic, dynamic> map, {Size? size}) {
    final saved = SavedShape(map, size);
    final shape = const PolygonShapeBorder().copyWith(
      sides: saved.count('sides'),
      cornerRadius: saved.pixels('cornerRadius', (box) => box.shortestSide / 2),
      cornerStyle: saved.cornerStyle('cornerStyle'),
    );
    return shape.copyWith(side: saved.borderOf(shape));
  }

  /// The number of sides, and of corners.
  final int sides;

  /// The radius of the corners, in pixels.
  final double cornerRadius;

  /// What the corners look like, if they have a [cornerRadius].
  final CornerStyle cornerStyle;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'Polygon',
        'border': sideToJson(side),
        'sides': sides,
        'cornerRadius': pixelsToJson(cornerRadius),
        'cornerStyle': cornerStyle.name,
      };

  @override
  PolygonShapeBorder copyWith({
    BorderSide? side,
    int? sides,
    double? cornerRadius,
    CornerStyle? cornerStyle,
  }) {
    return PolygonShapeBorder(
      side: side ?? this.side,
      sides: sides ?? this.sides,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      cornerStyle: cornerStyle ?? this.cornerStyle,
    );
  }

  @override
  PolygonShapeBorder scale(double t) =>
      copyWith(side: side.scaled(t), cornerRadius: cornerRadius * t);

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is PolygonShapeBorder && shape.sides == sides;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    // In a square, before it is stretched.
    final radius = rect.shortestSide / 2;
    final middle = Offset(radius, radius);
    final halfAngle = pi / sides;
    final rounding = cornerRadius.clamp(0.0, radius * cos(halfAngle));
    final nodes = <DynamicNode>[];
    for (int i = 0; i < sides; i++) {
      final angle = -pi / 2 + 2 * halfAngle * i;
      final center = middle +
          Offset.fromDirection(angle, radius - rounding / cos(halfAngle));
      nodes.addCorner(
          cornerStyle, center, rounding, angle - halfAngle, 2 * halfAngle);
    }
    return DynamicPath(size: Size.square(2 * radius), nodes: nodes)
      ..resize(rect.size);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PolygonShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side &&
          other.sides == sides &&
          other.cornerRadius == cornerRadius &&
          other.cornerStyle == cornerStyle;

  @override
  int get hashCode => Object.hash(side, sides, cornerRadius, cornerStyle);
}
