import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';

/// A triangle between any three points of its box.
class TriangleShapeBorder extends MorphableShapeBorder {
  /// Creates a triangle. It points down unless other points are given.
  const TriangleShapeBorder({
    BorderSide side = BorderSide.none,
    this.point1 = Alignment.topLeft,
    this.point2 = Alignment.topRight,
    this.point3 = Alignment.bottomCenter,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  }) : super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a point in
  /// pixels.
  factory TriangleShapeBorder.fromJson(Map<dynamic, dynamic> map,
      {Size? size}) {
    final saved = SavedShape(map, size);
    final shape = const TriangleShapeBorder().copyWith(
      point1: saved.point('point1'),
      point2: saved.point('point2'),
      point3: saved.point('point3'),
    );
    return shape.copyWith(side: saved.borderOf(shape));
  }

  /// One of the corners, in any order. If it is outside of the box, it is moved to
  /// its edge.
  final AlignmentGeometry point1, point2, point3;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'Triangle',
        'border': sideToJson(side),
        'point1': pointToJson(point1),
        'point2': pointToJson(point2),
        'point3': pointToJson(point3),
      };

  @override
  TriangleShapeBorder copyWith({
    BorderSide? side,
    AlignmentGeometry? point1,
    AlignmentGeometry? point2,
    AlignmentGeometry? point3,
  }) {
    return TriangleShapeBorder(
      side: side ?? this.side,
      point1: point1 ?? this.point1,
      point2: point2 ?? this.point2,
      point3: point3 ?? this.point3,
    );
  }

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is TriangleShapeBorder;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    final size = rect.size;
    final points = [
      for (final point in [point1, point2, point3])
        point.resolve(textDirection).alongSize(size).clampTo(size),
    ];
    final center = (points[0] + points[1] + points[2]) / 3;
    // Clockwise, from the left of the center.
    points.sort(
        (a, b) => (a - center).direction.compareTo((b - center).direction));
    return DynamicPath(
        size: size,
        nodes: [for (final point in points) DynamicNode(position: point)]);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TriangleShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side &&
          other.point1 == point1 &&
          other.point2 == point2 &&
          other.point3 == point3;

  @override
  int get hashCode => Object.hash(side, point1, point2, point3);
}
