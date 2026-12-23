import 'package:flutter/painting.dart';
import 'package:morphable_shape/morphable_shape.dart';

/// Examples of all shapes of this package by name. Their corners are a part of
/// the [size] of the box, so they look the same on a button and on a poster.
Map<String, MorphableShapeBorder> presets(Size size) {
  double part(double fraction) =>
      (size.shortestSide * fraction).roundToDouble();
  Radius corner(double x, [double? y]) => Radius.elliptical(
      (size.width * x).roundToDouble(),
      (size.height * (y ?? x)).roundToDouble());
  MorphableShapeBorder rounded(BorderRadius radius) =>
      RoundedRectangleShapeBorder(borderRadius: radius);
  MorphableShapeBorder box(CornerStyle style, double fraction) =>
      RectangleShapeBorder(
          borderRadius: BorderRadius.all(corner(fraction)),
          cornerStyles: RectangleCornerStyles.all(style));
  MorphableShapeBorder bubble(ShapeSide edge) => BubbleShapeBorder(
      edge: edge,
      cornerRadius: part(0.2),
      arrowHeight: part(0.2),
      arrowWidth: part(0.3));
  MorphableShapeBorder star(int corners, double inset,
          [double cornerRadius = 0, double insetRadius = 0]) =>
      StarShapeBorder(
          corners: corners,
          insetFraction: inset,
          cornerRadius: part(cornerRadius),
          insetRadius: part(insetRadius));

  return {
    'Rectangle': const RoundedRectangleShapeBorder(),
    'Rounded rectangle': rounded(BorderRadius.circular(part(0.2))),
    'Circle': const CircleShapeBorder(),
    'Arch': rounded(BorderRadius.vertical(top: corner(0.5))),
    'Leaf': rounded(
        BorderRadius.only(topLeft: corner(0.5), bottomRight: corner(0.5))),
    'Drop':
        rounded(BorderRadius.all(corner(0.5)).copyWith(topRight: Radius.zero)),
    'Quarter circle': rounded(BorderRadius.only(topLeft: corner(1))),
    'Cut corners': box(CornerStyle.straight, 0.25),
    'Concave corners': box(CornerStyle.concave, 0.25),
    'Stepped corners': box(CornerStyle.cutout, 0.2),
    'Diamond': box(CornerStyle.straight, 0.5),
    'Tag': RectangleShapeBorder(
        borderRadius:
            BorderRadius.horizontal(left: corner(0.1), right: corner(0.4, 0.5)),
        cornerStyles: const RectangleCornerStyles.only(
            topRight: CornerStyle.straight, bottomRight: CornerStyle.straight)),
    'Rounded triangle': PolygonShapeBorder(sides: 3, cornerRadius: part(0.12)),
    'Pentagon': const PolygonShapeBorder(),
    'Rounded hexagon': PolygonShapeBorder(sides: 6, cornerRadius: part(0.15)),
    'Gear': PolygonShapeBorder(
        sides: 8, cornerRadius: part(0.14), cornerStyle: CornerStyle.cutout),
    'Star': star(5, 0.5, 0.03),
    'Rounded star': star(5, 0.4, 0.08, 0.08),
    'Sparkle': star(4, 0.65, 0, 0.3),
    'Flower': star(6, 0.3, 0.14, 0.03),
    'Cookie': star(10, 0.14, 0.06, 0.06),
    'Badge': star(16, 0.15),
    'Bubble': bubble(ShapeSide.bottom),
    'Bubble to the left': bubble(ShapeSide.left),
    'Arrow': const ArrowShapeBorder(
        arrowHeightFraction: 0.45, tailWidthFraction: 0.45),
    'Arc': ArcShapeBorder(arcHeight: part(0.25)),
    'Arc to the inside': ArcShapeBorder(
        edge: ShapeSide.top, arcHeight: part(0.25), isOutward: false),
    'Trapezoid': const TrapezoidShapeBorder(edge: ShapeSide.top),
    'Triangle': const TriangleShapeBorder(),
    'Heart': heart,
  };
}

/// A free path. It is stretched to the size of its box.
final heart = PathShapeBorder(
  path: DynamicPath(
    size: const Size(100, 100),
    nodes: [
      for (final (position, prev, next) in const [
        (Offset(50, 25), Offset(45, 8), Offset(55, 8)),
        (Offset(75, 5), Offset(62, 5), Offset(90, 5)),
        (Offset(100, 33), Offset(100, 17), Offset(100, 58)),
        (Offset(50, 97), null, null),
        (Offset(0, 33), Offset(0, 58), Offset(0, 17)),
        (Offset(25, 5), Offset(10, 5), Offset(38, 5)),
      ])
        DynamicNode(position: position, prev: prev, next: next),
    ],
  ),
);
