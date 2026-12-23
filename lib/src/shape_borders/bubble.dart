import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/ui_data_classes/shape_side.dart';
import 'package:morphable_shape/src/utils/fractions.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';
import 'package:morphable_shape/src/utils/scaled_side.dart';

/// A speech bubble: a box with round corners, and an arrow at one edge.
class BubbleShapeBorder extends MorphableShapeBorder {
  /// Creates a bubble with an arrow at an [edge].
  const BubbleShapeBorder({
    BorderSide side = BorderSide.none,
    this.edge = ShapeSide.bottom,
    this.borderRadius = 6,
    this.arrowHeight = 12,
    this.arrowWidth = 20,
    this.arrowCenterFraction = 0.5,
    this.arrowHeadFraction = 0.5,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  })  : assert(
            arrowCenterFraction >= 0 && arrowCenterFraction <= 1, notAFraction),
        assert(arrowHeadFraction >= 0 && arrowHeadFraction <= 1, notAFraction),
        super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a
  /// percentage, or with a position in pixels.
  factory BubbleShapeBorder.fromJson(Map<String, dynamic> map, {Size? size}) {
    final saved = SavedShape(map, size);
    final box = const BubbleShapeBorder().copyWith(edge: saved.edge('side'));
    final shape = box.copyWith(
      borderRadius: saved.pixels('borderRadius', (box) => box.shortestSide),
      arrowHeight: saved.pixels('arrowHeight', box.edge.depthIn),
      arrowWidth: saved.pixels('arrowWidth', box.edge.lengthIn),
      arrowCenterFraction:
          saved.fraction('arrowCenterPosition', box.edge.lengthIn),
      arrowHeadFraction: saved.fraction('arrowHeadPosition', box.edge.lengthIn),
    );
    return shape.copyWith(side: saved.borderOf(shape));
  }

  /// The edge with the arrow.
  final ShapeSide edge;

  /// The radius of all four corners, in pixels.
  final double borderRadius;

  /// How long the arrow is, in pixels. The rest of the box is for the bubble.
  final double arrowHeight;

  /// How wide the arrow is at the bubble, in pixels.
  final double arrowWidth;

  /// Where the arrow is, from 0 at the left to 1 at the right. If it is at the
  /// left or the right edge, 0 is the top and 1 the bottom.
  final double arrowCenterFraction;

  /// Where the arrow points at, from 0 to 1 like [arrowCenterFraction].
  final double arrowHeadFraction;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'Bubble',
        'border': sideToJson(side),
        'side': edge.name,
        'borderRadius': pixelsToJson(borderRadius),
        'arrowHeight': pixelsToJson(arrowHeight),
        'arrowWidth': pixelsToJson(arrowWidth),
        'arrowCenterPosition': fractionToJson(arrowCenterFraction),
        'arrowHeadPosition': fractionToJson(arrowHeadFraction),
      };

  @override
  BubbleShapeBorder copyWith({
    BorderSide? side,
    ShapeSide? edge,
    double? borderRadius,
    double? arrowHeight,
    double? arrowWidth,
    double? arrowCenterFraction,
    double? arrowHeadFraction,
  }) {
    return BubbleShapeBorder(
      side: side ?? this.side,
      edge: edge ?? this.edge,
      borderRadius: borderRadius ?? this.borderRadius,
      arrowHeight: arrowHeight ?? this.arrowHeight,
      arrowWidth: arrowWidth ?? this.arrowWidth,
      arrowCenterFraction: arrowCenterFraction ?? this.arrowCenterFraction,
      arrowHeadFraction: arrowHeadFraction ?? this.arrowHeadFraction,
    );
  }

  @override
  BubbleShapeBorder scale(double t) => copyWith(
        side: side.scaled(t),
        borderRadius: borderRadius * t,
        arrowHeight: arrowHeight * t,
        arrowWidth: arrowWidth * t,
      );

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is BubbleShapeBorder && shape.edge == edge;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    final size = rect.size;
    final length = edge.lengthIn(size);
    final height = arrowHeight.clamp(0.0, edge.depthIn(size));
    final Rect(:left, :top, :right, :bottom) = switch (edge) {
      ShapeSide.top => Rect.fromLTRB(0, height, size.width, size.height),
      ShapeSide.right => Rect.fromLTRB(0, 0, size.width - height, size.height),
      ShapeSide.bottom => Rect.fromLTRB(0, 0, size.width, size.height - height),
      ShapeSide.left => Rect.fromLTRB(height, 0, size.width, size.height),
    };

    // At the other two edges, the way along them starts at the end.
    double along(double fraction) {
      final way = length * fraction.clamp(0.0, 1.0);
      final isForward = edge == ShapeSide.top || edge == ShapeSide.right;
      return isForward ? way : length - way;
    }

    final center = along(arrowCenterFraction);
    final room = min(center, length - center);
    final halfWidth = (arrowWidth / 2).clamp(0.0, room);
    final maxRadius = min(room - halfWidth, (edge.depthIn(size) - height) / 2);
    final radius = borderRadius.clamp(0.0, maxRadius);

    final nodes = <DynamicNode>[];
    void addArrowAt(ShapeSide side) {
      if (side != edge) return;
      nodes
        ..addPoint(edge.pointIn(size, center - halfWidth, height))
        ..addPoint(edge.pointIn(size, along(arrowHeadFraction), 0))
        ..addPoint(edge.pointIn(size, center + halfWidth, height));
    }

    void addCorner(double x, double y, double startAngle) => nodes.addArc(
        Rect.fromCircle(center: Offset(x, y), radius: radius),
        startAngle,
        pi / 2,
        splitTimes: 1);

    addArrowAt(ShapeSide.top);
    addCorner(right - radius, top + radius, -pi / 2);
    addArrowAt(ShapeSide.right);
    addCorner(right - radius, bottom - radius, 0);
    addArrowAt(ShapeSide.bottom);
    addCorner(left + radius, bottom - radius, pi / 2);
    addArrowAt(ShapeSide.left);
    addCorner(left + radius, top + radius, pi);
    return DynamicPath(size: size, nodes: nodes);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BubbleShapeBorder &&
          other.side == side &&
          other.edge == edge &&
          other.borderRadius == borderRadius &&
          other.arrowHeight == arrowHeight &&
          other.arrowWidth == arrowWidth &&
          other.arrowCenterFraction == arrowCenterFraction &&
          other.arrowHeadFraction == arrowHeadFraction;

  @override
  int get hashCode => Object.hash(side, edge, borderRadius, arrowHeight,
      arrowWidth, arrowCenterFraction, arrowHeadFraction);
}
