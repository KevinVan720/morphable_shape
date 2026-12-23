import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/ui_data_classes/shape_side.dart';
import 'package:morphable_shape/src/utils/fractions.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';

/// An arrow that points at one edge of its box.
class ArrowShapeBorder extends MorphableShapeBorder {
  /// Creates an arrow that points at an [edge].
  const ArrowShapeBorder({
    BorderSide side = BorderSide.none,
    this.edge = ShapeSide.right,
    this.arrowHeightFraction = 0.25,
    this.tailWidthFraction = 0.4,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  })  : assert(
            arrowHeightFraction >= 0 && arrowHeightFraction <= 1, notAFraction),
        assert(tailWidthFraction >= 0 && tailWidthFraction <= 1, notAFraction),
        super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a size in
  /// pixels.
  factory ArrowShapeBorder.fromJson(Map<dynamic, dynamic> map, {Size? size}) {
    final saved = SavedShape(map, size);
    final box = const ArrowShapeBorder().copyWith(edge: saved.edge('side'));
    final shape = box.copyWith(
      arrowHeightFraction: saved.fraction('arrowHeight', box.edge.depthIn),
      tailWidthFraction: saved.fraction('tailWidth', box.edge.lengthIn),
    );
    return shape.copyWith(side: saved.borderOf(shape));
  }

  /// The edge that the arrow points at.
  final ShapeSide edge;

  /// How long the head of the arrow is, from 0 to 1. At 1, there is no tail.
  final double arrowHeightFraction;

  /// How wide the tail of the arrow is, from 0 to 1. At 1, it is as wide as the
  /// head.
  final double tailWidthFraction;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'Arrow',
        'border': sideToJson(side),
        'side': edge.name,
        'arrowHeight': fractionToJson(arrowHeightFraction),
        'tailWidth': fractionToJson(tailWidthFraction),
      };

  @override
  ArrowShapeBorder copyWith({
    BorderSide? side,
    ShapeSide? edge,
    double? arrowHeightFraction,
    double? tailWidthFraction,
  }) {
    return ArrowShapeBorder(
      side: side ?? this.side,
      edge: edge ?? this.edge,
      arrowHeightFraction: arrowHeightFraction ?? this.arrowHeightFraction,
      tailWidthFraction: tailWidthFraction ?? this.tailWidthFraction,
    );
  }

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is ArrowShapeBorder && shape.edge == edge;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    final width = edge.lengthIn(rect.size), length = edge.depthIn(rect.size);
    final head = length * arrowHeightFraction.clamp(0.0, 1.0);
    final left = width * (1 - tailWidthFraction.clamp(0.0, 1.0)) / 2;
    final right = width - left;
    return DynamicPath(size: rect.size, nodes: [
      for (final (along, inside) in [
        (width / 2, 0.0),
        (width, head),
        (right, head),
        (right, length),
        (left, length),
        (left, head),
        (0.0, head),
      ])
        DynamicNode(position: edge.pointIn(rect.size, along, inside)),
    ]);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArrowShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side &&
          other.edge == edge &&
          other.arrowHeightFraction == arrowHeightFraction &&
          other.tailWidthFraction == tailWidthFraction;

  @override
  int get hashCode =>
      Object.hash(side, edge, arrowHeightFraction, tailWidthFraction);
}
