// Code for version 2. `dart fix` has to turn it into version_2.dart.expect.
import 'package:flutter/widgets.dart';
import 'package:morphable_shape/morphable_shape.dart';

const border = DynamicBorderSide(width: 2);
final path = DynamicPath(size: const Size(100, 100), nodes: []);
const direction = ShapeSide.right;

final shapes = [
  ArcShapeBorder(side: ShapeSide.right, border: border, isOutward: true),
  ArrowShapeBorder(border: border, side: ShapeSide.right),
  BubbleShapeBorder(side: direction, border: border, borderRadius: 12),
  TrapezoidShapeBorder(side: ShapeSide.right, border: border),
  CircleShapeBorder(border: border),
  PathShapeBorder(path: path, border: border),
  PolygonShapeBorder(sides: 6, border: border),
  RectangleShapeBorder(border: border),
  StarShapeBorder(corners: 5, border: border),
  TriangleShapeBorder(border: border),
];

final others = [
  // Only one of them.
  ArcShapeBorder(border: border),
  ArrowShapeBorder(border: border),
  BubbleShapeBorder(border: border),
  BubbleShapeBorder(borderRadius: 12),
  TrapezoidShapeBorder(border: border),
  // These are for version 3 already.
  BubbleShapeBorder(side: border, borderRadius: 12),
  BubbleShapeBorder(edge: ShapeSide.right, border: border),
  BubbleShapeBorder(edge: ShapeSide.right, side: border, cornerRadius: 12),
];

final copies = [
  const ArcShapeBorder().copyWith(side: ShapeSide.right, border: border),
  const ArrowShapeBorder().copyWith(border: border),
  const BubbleShapeBorder().copyWith(border: border, borderRadius: 12),
  const TrapezoidShapeBorder().copyWith(border: border),
  const CircleShapeBorder().copyWith(border: border),
  PathShapeBorder(path: path).copyWith(border: border),
  const PolygonShapeBorder().copyWith(border: border),
  const RectangleShapeBorder().copyWith(border: border),
  const StarShapeBorder().copyWith(border: border),
  const TriangleShapeBorder().copyWith(border: border),
];

final widths = [
  const ArcShapeBorder().border.width,
  const ArrowShapeBorder().border.width,
  const BubbleShapeBorder().border.width,
  const TrapezoidShapeBorder().border.width,
  const CircleShapeBorder().border.width,
  PathShapeBorder(path: path).border.width,
  const PolygonShapeBorder().border.width,
  const RectangleShapeBorder().border.width,
  const StarShapeBorder().border.width,
  const TriangleShapeBorder().border.width,
];

final radius = DynamicBorderRadius.all(DynamicRadius.circular(12));

final tween = MorphableShapeBorderTween(
  end: const CircleShapeBorder(),
  method: MorphMethod.weighted,
);

final widget = AnimatedDecoratedShadowedShape(
  duration: const Duration(seconds: 1),
  shape: const CircleShapeBorder(),
  method: MorphMethod.auto,
);
