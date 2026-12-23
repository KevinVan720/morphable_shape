import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/ui_data_classes/shape_side.dart';
import 'package:morphable_shape/src/utils/fractions.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';

/// A box with one edge that is shorter than the others.
class TrapezoidShapeBorder extends MorphableShapeBorder {
  /// Creates a trapezoid that gets narrower towards an [edge].
  const TrapezoidShapeBorder({
    BorderSide side = BorderSide.none,
    this.edge = ShapeSide.bottom,
    this.insetFraction = 0.2,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  })  : assert(insetFraction >= 0 && insetFraction <= 1, notAFraction),
        super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with an inset
  /// in pixels.
  factory TrapezoidShapeBorder.fromJson(Map<dynamic, dynamic> map,
      {Size? size}) {
    final saved = SavedShape(map, size);
    final box = const TrapezoidShapeBorder().copyWith(edge: saved.edge('side'));
    final shape =
        box.copyWith(insetFraction: saved.fraction('inset', box.edge.lengthIn));
    return shape.copyWith(side: saved.borderOf(shape));
  }

  /// The edge that is shorter.
  final ShapeSide edge;

  /// How much is missing at both ends of the [edge], from 0 to 1. At 0.5 there is
  /// nothing left of it, and the shape is a triangle.
  final double insetFraction;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'Trapezoid',
        'border': sideToJson(side),
        'side': edge.name,
        'inset': fractionToJson(insetFraction),
      };

  @override
  TrapezoidShapeBorder copyWith({
    BorderSide? side,
    ShapeSide? edge,
    double? insetFraction,
  }) {
    return TrapezoidShapeBorder(
      side: side ?? this.side,
      edge: edge ?? this.edge,
      insetFraction: insetFraction ?? this.insetFraction,
    );
  }

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is TrapezoidShapeBorder;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    final Size(:width, :height) = rect.size;
    final inset = edge.lengthIn(rect.size) * insetFraction.clamp(0.0, 0.5);
    // How much is missing at both ends of each edge.
    double cut(ShapeSide side) => side == edge ? inset : 0;
    final top = cut(ShapeSide.top), bottom = cut(ShapeSide.bottom);
    final left = cut(ShapeSide.left), right = cut(ShapeSide.right);
    return DynamicPath(size: rect.size, nodes: [
      DynamicNode(position: Offset(top, left)),
      DynamicNode(position: Offset(width - top, right)),
      DynamicNode(position: Offset(width - bottom, height - right)),
      DynamicNode(position: Offset(bottom, height - left)),
    ]);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrapezoidShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side &&
          other.edge == edge &&
          other.insetFraction == insetFraction;

  @override
  int get hashCode => Object.hash(side, edge, insetFraction);
}
