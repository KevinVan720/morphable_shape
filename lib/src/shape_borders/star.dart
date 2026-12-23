import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/ui_data_classes/corner_style.dart';
import 'package:morphable_shape/src/utils/fractions.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';
import 'package:morphable_shape/src/utils/scaled_side.dart';

/// A star. The first corner is at the top.
///
/// If the box is not a square, the star is stretched.
class StarShapeBorder extends MorphableShapeBorder {
  /// Creates a star with a number of [corners], which has to be at least 3.
  const StarShapeBorder({
    BorderSide side = BorderSide.none,
    this.corners = 4,
    this.insetFraction = 0.5,
    this.cornerRadius = 0,
    this.insetRadius = 0,
    this.cornerStyle = CornerStyle.rounded,
    this.insetStyle = CornerStyle.rounded,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  })  : assert(corners >= 3),
        assert(insetFraction >= 0 && insetFraction <= 1, notAFraction),
        super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a radius
  /// in percent, or with an inset in pixels.
  factory StarShapeBorder.fromJson(Map<dynamic, dynamic> map, {Size? size}) {
    final saved = SavedShape(map, size);
    double quarter(Size box) => box.shortestSide / 4;
    final shape = const StarShapeBorder().copyWith(
      corners: saved.count('corners'),
      insetFraction: saved.fraction('inset', (box) => box.shortestSide / 2),
      cornerRadius: saved.pixels('cornerRadius', quarter),
      insetRadius: saved.pixels('insetRadius', quarter),
      cornerStyle: saved.cornerStyle('cornerStyle'),
      insetStyle: saved.cornerStyle('insetStyle'),
    );
    return shape.copyWith(side: saved.borderOf(shape));
  }

  /// The number of corners that point to the outside.
  final int corners;

  /// How far the star is cut in between its [corners], from 0 for not at all to 1
  /// for all the way to the middle.
  final double insetFraction;

  /// The radius of the corners that point to the outside, in pixels.
  final double cornerRadius;

  /// The radius of the corners in between, in pixels.
  final double insetRadius;

  /// What the corners that point to the outside look like, if they have a
  /// [cornerRadius].
  final CornerStyle cornerStyle;

  /// What the corners in between look like, if they have an [insetRadius].
  final CornerStyle insetStyle;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'Star',
        'border': sideToJson(side),
        'corners': corners,
        'inset': fractionToJson(insetFraction),
        'cornerRadius': pixelsToJson(cornerRadius),
        'insetRadius': pixelsToJson(insetRadius),
        'cornerStyle': cornerStyle.name,
        'insetStyle': insetStyle.name,
      };

  @override
  StarShapeBorder copyWith({
    BorderSide? side,
    int? corners,
    double? insetFraction,
    double? cornerRadius,
    double? insetRadius,
    CornerStyle? cornerStyle,
    CornerStyle? insetStyle,
  }) {
    return StarShapeBorder(
      side: side ?? this.side,
      corners: corners ?? this.corners,
      insetFraction: insetFraction ?? this.insetFraction,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      insetRadius: insetRadius ?? this.insetRadius,
      cornerStyle: cornerStyle ?? this.cornerStyle,
      insetStyle: insetStyle ?? this.insetStyle,
    );
  }

  @override
  StarShapeBorder scale(double t) => copyWith(
        side: side.scaled(t),
        cornerRadius: cornerRadius * t,
        insetRadius: insetRadius * t,
      );

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is StarShapeBorder && shape.corners == corners;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    // In a square, before it is stretched. Without a size, the angles would be
    // unknown.
    final radius = rect.isEmpty ? 1.0 : rect.shortestSide / 2;
    final middle = Offset(radius, radius);
    final innerRadius = radius * (1 - insetFraction.clamp(0, 0.999));
    // Half of a corner is a triangle with the middle of the star.
    final step = pi / corners;
    final edge = thirdSide(radius, innerRadius, step);
    final cornerAngle = angleAcross(innerRadius, edge, radius);
    final insetAngle = step + cornerAngle;
    final isInsetConcave = insetAngle <= pi / 2;

    final rounding = cornerRadius.clamp(0.0, edge * tan(cornerAngle));
    final edgeLeft = max(0.0, edge - rounding / tan(cornerAngle));
    final insetRounding = insetRadius.clamp(
        0.0, edgeLeft * tan(isInsetConcave ? insetAngle : pi - insetAngle));

    final nodes = <DynamicNode>[];
    for (int i = 0; i < corners; i++) {
      final angle = -pi / 2 + 2 * step * i;
      final sweep = pi - 2 * cornerAngle;
      nodes.addCorner(
        cornerStyle,
        middle +
            Offset.fromDirection(angle, radius - rounding / sin(cornerAngle)),
        rounding,
        angle - sweep / 2,
        sweep,
      );
      // It is on the other side of the outline, unless the star is almost a
      // polygon.
      final insetSweep = 2 * insetAngle - pi;
      final distance = insetRounding / sin(insetAngle);
      nodes.addCorner(
        insetStyle,
        middle +
            Offset.fromDirection(angle + step,
                innerRadius + (isInsetConcave ? distance : -distance)),
        insetRounding,
        angle + step + (isInsetConcave ? pi : 0) - insetSweep / 2,
        insetSweep,
      );
    }
    return DynamicPath(size: Size.square(2 * radius), nodes: nodes)
      ..resize(rect.size);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StarShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side &&
          other.corners == corners &&
          other.insetFraction == insetFraction &&
          other.cornerRadius == cornerRadius &&
          other.insetRadius == insetRadius &&
          other.cornerStyle == cornerStyle &&
          other.insetStyle == insetStyle;

  @override
  int get hashCode => Object.hash(side, corners, insetFraction, cornerRadius,
      insetRadius, cornerStyle, insetStyle);
}
