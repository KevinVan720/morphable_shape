import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/ui_data_classes/shape_side.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';
import 'package:morphable_shape/src/utils/scaled_side.dart';

/// A box with an arc instead of one of its edges.
class ArcShapeBorder extends MorphableShapeBorder {
  /// Creates a box with an arc at one [edge].
  const ArcShapeBorder({
    BorderSide side = BorderSide.none,
    this.edge = ShapeSide.bottom,
    this.arcHeight = 20,
    this.isOutward = true,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  }) : super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a
  /// percentage.
  factory ArcShapeBorder.fromJson(Map<dynamic, dynamic> map, {Size? size}) {
    final saved = SavedShape(map, size);
    final box = const ArcShapeBorder().copyWith(
      edge: saved.edge('side'),
      isOutward: saved.read('isOutward'),
    );
    final shape =
        box.copyWith(arcHeight: saved.pixels('arcHeight', box.edge.depthIn));
    return shape.copyWith(side: saved.borderOf(shape));
  }

  /// The edge that is an arc.
  final ShapeSide edge;

  /// How far the arc goes into the box, in pixels.
  ///
  /// At most it is half a circle, or goes to the middle of the box.
  final double arcHeight;

  /// Whether the arc is curved to the outside. In both cases it is inside of the
  /// box.
  final bool isOutward;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'Arc',
        'border': sideToJson(side),
        'side': edge.name,
        'arcHeight': pixelsToJson(arcHeight),
        'isOutward': isOutward,
      };

  @override
  ArcShapeBorder copyWith({
    BorderSide? side,
    ShapeSide? edge,
    double? arcHeight,
    bool? isOutward,
  }) {
    return ArcShapeBorder(
      side: side ?? this.side,
      edge: edge ?? this.edge,
      arcHeight: arcHeight ?? this.arcHeight,
      isOutward: isOutward ?? this.isOutward,
    );
  }

  @override
  ArcShapeBorder scale(double t) =>
      copyWith(side: side.scaled(t), arcHeight: arcHeight * t);

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is ArcShapeBorder && shape.edge == edge;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    final size = rect.size;
    final length = edge.lengthIn(size);
    // An arc without a height would have no middle.
    final height = arcHeight.clamp(1e-3, max(1e-3, size.shortestSide / 2));
    final halfAngle = 2 * atan(2 * height / length);
    final radius = length / 2 / sin(halfAngle);
    final middle =
        edge.pointIn(size, length / 2, isOutward ? radius : height - radius);
    final outside = switch (edge) {
      ShapeSide.top => -pi / 2,
      ShapeSide.right => 0.0,
      ShapeSide.bottom => pi / 2,
      ShapeSide.left => pi,
    };
    final arc = <DynamicNode>[]..addArc(
        Rect.fromCircle(center: middle, radius: radius),
        isOutward ? outside - halfAngle : outside + pi + halfAngle,
        isOutward ? 2 * halfAngle : -2 * halfAngle,
        splitTimes: 2);
    final [topLeft, topRight, bottomRight, bottomLeft] = [
      for (final corner in [
        rect.topLeft,
        rect.topRight,
        rect.bottomRight,
        rect.bottomLeft,
      ])
        DynamicNode(position: corner),
    ];
    return DynamicPath(
      size: size,
      nodes: switch (edge) {
        ShapeSide.top => [...arc, bottomRight, bottomLeft],
        ShapeSide.right => [...arc, bottomLeft, topLeft],
        ShapeSide.bottom => [topLeft, topRight, ...arc],
        // The end of the arc is at the top left.
        ShapeSide.left => [
            arc.removeLast(),
            topRight,
            bottomRight,
            ...arc,
          ],
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArcShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side &&
          other.edge == edge &&
          other.arcHeight == arcHeight &&
          other.isOutward == isOutward;

  @override
  int get hashCode => Object.hash(side, edge, arcHeight, isOutward);
}
