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
///
/// The arrow is inside of the box of the shape. So what is in the bubble needs a
/// padding of at least [arrowHeight] at that [edge].
///
/// ```dart
/// // The arrow of a chat bubble, 24 pixels from the left.
/// const BubbleShapeBorder(arrowCenterFraction: 0, arrowOffset: 24)
/// ```
class BubbleShapeBorder extends MorphableShapeBorder {
  /// Creates a bubble with an arrow at an [edge].
  const BubbleShapeBorder({
    BorderSide side = BorderSide.none,
    this.edge = ShapeSide.bottom,
    double cornerRadius = 6,
    this.arrowHeight = 12,
    this.arrowWidth = 20,
    this.arrowCenterFraction = 0.5,
    this.arrowHeadFraction,
    this.arrowOffset = 0,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
    @Deprecated('Use cornerRadius. This will be removed in 4.0.0.')
    double? borderRadius,
  })  : assert(
            arrowCenterFraction >= 0 && arrowCenterFraction <= 1, notAFraction),
        assert(
            arrowHeadFraction == null ||
                arrowHeadFraction >= 0 && arrowHeadFraction <= 1,
            notAFraction),
        cornerRadius = borderRadius ?? cornerRadius,
        super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a
  /// percentage.
  factory BubbleShapeBorder.fromJson(Map<dynamic, dynamic> map, {Size? size}) {
    final saved = SavedShape(map, size);
    final box = const BubbleShapeBorder().copyWith(edge: saved.edge('side'));
    const centerKey = 'arrowCenterPosition', headKey = 'arrowHeadPosition';
    final center = saved.position(centerKey), head = saved.position(headKey);
    bool isFraction(double value) => value >= 0 && value <= 1;
    // The arrow can only be moved as a whole.
    final hasOffset = center != null &&
        head != null &&
        center.$2 == head.$2 &&
        isFraction(center.$1) &&
        isFraction(head.$1);
    final centerFraction = hasOffset
        ? center.$1
        : saved.fraction(centerKey, box.edge.lengthIn) ?? 0.5;
    final headFraction =
        hasOffset ? head.$1 : saved.fraction(headKey, box.edge.lengthIn) ?? 0.5;
    final shape = box.copyWith(
      cornerRadius: saved.pixels('borderRadius', (box) => box.shortestSide),
      arrowHeight: saved.pixels('arrowHeight', box.edge.depthIn),
      arrowWidth: saved.pixels('arrowWidth', box.edge.lengthIn),
      arrowCenterFraction: centerFraction,
      arrowHeadFraction: headFraction == centerFraction ? null : headFraction,
      arrowOffset: hasOffset ? center.$2 : 0,
    );
    return shape.copyWith(side: saved.borderOf(shape));
  }

  /// The edge with the arrow.
  final ShapeSide edge;

  /// The radius of all four corners, in pixels. It gets smaller if there is no
  /// room between a corner and the arrow.
  final double cornerRadius;

  /// How long the arrow is, in pixels. The rest of the box is for the bubble.
  final double arrowHeight;

  /// How wide the arrow is at the bubble, in pixels.
  final double arrowWidth;

  /// Where the arrow is, from 0 at the left to 1 at the right. If it is at the
  /// left or the right edge, 0 is the top and 1 the bottom.
  ///
  /// The arrow gets narrower at both ends. To keep it away from them, use an
  /// [arrowOffset].
  final double arrowCenterFraction;

  /// Where the arrow points at, from 0 to 1 like [arrowCenterFraction]. Without
  /// it, the arrow is straight.
  final double? arrowHeadFraction;

  /// How far the arrow is moved to the right or the bottom, in pixels.
  ///
  /// With an [arrowCenterFraction] of 0 or 1, this is how far it is from that end,
  /// no matter how large the bubble is. From the right end, it is negative.
  final double arrowOffset;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'Bubble',
        'border': sideToJson(side),
        'side': edge.name,
        'borderRadius': pixelsToJson(cornerRadius),
        'arrowHeight': pixelsToJson(arrowHeight),
        'arrowWidth': pixelsToJson(arrowWidth),
        'arrowCenterPosition': positionToJson(arrowCenterFraction, arrowOffset),
        'arrowHeadPosition': positionToJson(_head, arrowOffset),
      };

  double get _head => arrowHeadFraction ?? arrowCenterFraction;

  @override
  BubbleShapeBorder copyWith({
    BorderSide? side,
    ShapeSide? edge,
    double? cornerRadius,
    double? arrowHeight,
    double? arrowWidth,
    double? arrowCenterFraction,
    double? arrowHeadFraction,
    double? arrowOffset,
  }) {
    return BubbleShapeBorder(
      side: side ?? this.side,
      edge: edge ?? this.edge,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      arrowHeight: arrowHeight ?? this.arrowHeight,
      arrowWidth: arrowWidth ?? this.arrowWidth,
      arrowCenterFraction: arrowCenterFraction ?? this.arrowCenterFraction,
      arrowHeadFraction: arrowHeadFraction ?? this.arrowHeadFraction,
      arrowOffset: arrowOffset ?? this.arrowOffset,
    );
  }

  @override
  BubbleShapeBorder scale(double t) => copyWith(
        side: side.scaled(t),
        cornerRadius: cornerRadius * t,
        arrowHeight: arrowHeight * t,
        arrowWidth: arrowWidth * t,
        arrowOffset: arrowOffset * t,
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
      final way =
          (length * fraction.clamp(0.0, 1.0) + arrowOffset).clamp(0.0, length);
      final isForward = edge == ShapeSide.top || edge == ShapeSide.right;
      return isForward ? way : length - way;
    }

    final center = along(arrowCenterFraction);
    final room = min(center, length - center);
    final halfWidth = (arrowWidth / 2).clamp(0.0, room);
    final maxRadius = min(room - halfWidth, (edge.depthIn(size) - height) / 2);
    final radius = cornerRadius.clamp(0.0, maxRadius);

    final nodes = <DynamicNode>[];
    void addArrowAt(ShapeSide side) {
      if (side != edge) return;
      nodes
        ..addPoint(edge.pointIn(size, center - halfWidth, height))
        ..addPoint(edge.pointIn(size, along(_head), 0))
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
          other.runtimeType == runtimeType &&
          other.side == side &&
          other.edge == edge &&
          other.cornerRadius == cornerRadius &&
          other.arrowHeight == arrowHeight &&
          other.arrowWidth == arrowWidth &&
          other.arrowCenterFraction == arrowCenterFraction &&
          other._head == _head &&
          other.arrowOffset == arrowOffset;

  @override
  int get hashCode => Object.hash(side, edge, cornerRadius, arrowHeight,
      arrowWidth, arrowCenterFraction, _head, arrowOffset);
}
