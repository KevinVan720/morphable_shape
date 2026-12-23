import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/rectangle.dart';
import 'package:morphable_shape/src/shape_borders/rounded_rectangle.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';

/// A circle, or an ellipse if the box is not a square.
class CircleShapeBorder extends MorphableShapeBorder {
  /// Creates a circle that fills its box.
  const CircleShapeBorder({
    BorderSide side = BorderSide.none,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  }) : super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a border
  /// that begins or ends after a number of pixels.
  factory CircleShapeBorder.fromJson(Map<dynamic, dynamic> map, {Size? size}) =>
      const CircleShapeBorder().copyWith(
          side: SavedShape(map, size).borderOf(const CircleShapeBorder()));

  @override
  Map<String, dynamic> toJson() =>
      {'type': 'Circle', 'border': sideToJson(side)};

  @override
  CircleShapeBorder copyWith({BorderSide? side}) =>
      CircleShapeBorder(side: side ?? this.side);

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is CircleShapeBorder ||
      shape is RectangleShapeBorder ||
      shape is RoundedRectangleShapeBorder;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    final nodes = <DynamicNode>[];
    // The same nodes as the corners of a box.
    for (final startAngle in [-pi / 2, 0.0, pi / 2, pi]) {
      nodes.addArc(rect, startAngle, pi / 2, splitTimes: 1);
    }
    return DynamicPath(size: rect.size, nodes: nodes);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CircleShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side;

  @override
  int get hashCode => Object.hash(CircleShapeBorder, side);
}
