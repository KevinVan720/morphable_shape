import 'package:flutter/painting.dart';
import 'package:morphable_shape/morphable_shape.dart';

/// Many different shapes by name, in groups. Their corners are a part of the
/// [size] of the box, so they look alike in all of them.
Map<String, Map<String, MorphableShapeBorder>> presetGroups(Size size) {
  final unit = size.shortestSide;
  Radius part(double x, [double? y]) =>
      Radius.elliptical(size.width * x, size.height * (y ?? x));

  RectangleShapeBorder rectangle(CornerStyle style) => RectangleShapeBorder(
        borderRadius: BorderRadius.all(part(0.25)),
        cornerStyles: RectangleCornerStyles.all(style),
      );
  PolygonShapeBorder polygon(int sides,
          [CornerStyle style = CornerStyle.rounded]) =>
      PolygonShapeBorder(
          sides: sides, cornerRadius: unit / 4, cornerStyle: style);
  StarShapeBorder star(int corners, double radius) => StarShapeBorder(
      corners: corners,
      cornerRadius: unit * radius,
      insetRadius: unit * radius);
  BubbleShapeBorder bubble(ShapeSide edge) {
    final isBeside = edge == ShapeSide.left || edge == ShapeSide.right;
    return BubbleShapeBorder(
      edge: edge,
      cornerRadius: unit * 0.2,
      arrowHeight: (isBeside ? size.width : size.height) * 0.2,
      arrowWidth: (isBeside ? size.height : size.width) * 0.3,
    );
  }

  return {
    'Rounded Rectangles': {
      'RectangleAll0': const RoundedRectangleShapeBorder(),
      'RoundRectangleAll10': RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.all(part(0.1))),
      'RoundRectangleAll25': RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.all(part(0.25))),
      'RoundRectangleTLBR25': RoundedRectangleShapeBorder(
          borderRadius:
              BorderRadius.only(topLeft: part(0.25), bottomRight: part(0.25))),
      'RoundRectangleTRBL25': RoundedRectangleShapeBorder(
          borderRadius:
              BorderRadius.only(topRight: part(0.25), bottomLeft: part(0.25))),
      'RoundRectangleTL50BL50BR50': RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.only(
              topLeft: part(0.5),
              bottomLeft: part(0.5),
              bottomRight: part(0.5))),
      'RoundRectangleTL50BL50TR50': RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.only(
              topLeft: part(0.5), bottomLeft: part(0.5), topRight: part(0.5))),
    },
    'Rectangle Like': {
      'RoundAll25': rectangle(CornerStyle.rounded),
      'CutCornerAll25': rectangle(CornerStyle.straight),
      'CutoutCornerAll25': rectangle(CornerStyle.cutout),
      'ConcaveCornerAll25': rectangle(CornerStyle.concave),
      'DiagonalBottomRight': RectangleShapeBorder(
        borderRadius: BorderRadius.only(bottomRight: part(1, 0.25)),
        cornerStyles:
            const RectangleCornerStyles.only(bottomRight: CornerStyle.straight),
      ),
      'DiagonalBottomLeft': RectangleShapeBorder(
        borderRadius: BorderRadius.only(bottomLeft: part(1, 0.25)),
        cornerStyles:
            const RectangleCornerStyles.only(bottomLeft: CornerStyle.straight),
      ),
      'ChevronLeft': RectangleShapeBorder(
        borderRadius: BorderRadius.horizontal(left: part(0.5)),
        cornerStyles: const RectangleCornerStyles.only(
            topLeft: CornerStyle.straight, bottomLeft: CornerStyle.straight),
      ),
      'ChevronRight': RectangleShapeBorder(
        borderRadius: BorderRadius.horizontal(right: part(0.5)),
        cornerStyles: const RectangleCornerStyles.only(
            topRight: CornerStyle.straight, bottomRight: CornerStyle.straight),
      ),
      'Diamond': RectangleShapeBorder(
        borderRadius: BorderRadius.all(part(0.5)),
        cornerStyles: const RectangleCornerStyles.all(CornerStyle.straight),
      ),
      'ArcTL': RectangleShapeBorder(
          borderRadius: BorderRadius.only(topLeft: part(1))),
      'ArcBR': RectangleShapeBorder(
          borderRadius: BorderRadius.only(bottomRight: part(1))),
      'DonutTL': RectangleShapeBorder(
        borderRadius:
            BorderRadius.only(topLeft: part(1), bottomRight: part(0.5)),
        cornerStyles:
            const RectangleCornerStyles.only(bottomRight: CornerStyle.concave),
      ),
    },
    'Circle': const {'Circle': CircleShapeBorder()},
    'Polygons': {
      for (final sides in const [3, 5, 6, 8, 12])
        'Polygon$sides': PolygonShapeBorder(sides: sides),
      'Polygon5Rounded': polygon(5),
      'Polygon6Rounded': polygon(6),
      'Polygon8Rounded': polygon(8),
      'Polygon6Straight': polygon(6, CornerStyle.straight),
      'Polygon6Cutout': polygon(6, CornerStyle.cutout),
      'Polygon6Concave': polygon(6, CornerStyle.concave),
    },
    'Stars': {
      for (final corners in const [4, 5, 6, 8, 12])
        'Star$corners': StarShapeBorder(corners: corners),
      'Star4Rounded': star(4, 1 / 8),
      'Star6Rounded': star(6, 3 / 40),
      'Star8Rounded': star(8, 1 / 40),
    },
    'Triangles': const {
      'Triangle': TriangleShapeBorder(),
      'TriangleBottom': TriangleShapeBorder(
          point1: Alignment.topCenter,
          point2: Alignment.bottomRight,
          point3: Alignment.bottomLeft),
      'TriangleLeft': TriangleShapeBorder(
          point1: Alignment.topLeft,
          point2: Alignment.topRight,
          point3: Alignment.bottomLeft),
      'TriangleRight': TriangleShapeBorder(
          point1: Alignment.topLeft,
          point2: Alignment.topRight,
          point3: Alignment.bottomRight),
    },
    'Others': {
      'BubbleTop': bubble(ShapeSide.top),
      'BubbleBottom': bubble(ShapeSide.bottom),
      'BubbleLeft': bubble(ShapeSide.left),
      'BubbleRight': bubble(ShapeSide.right),
      'ArcTop':
          ArcShapeBorder(edge: ShapeSide.top, arcHeight: size.height * 0.2),
      'ArcBottom':
          ArcShapeBorder(edge: ShapeSide.bottom, arcHeight: size.height * 0.2),
      'ArrowRight': const ArrowShapeBorder(),
      'ArrowLeft': const ArrowShapeBorder(edge: ShapeSide.left),
      'Trapezoid': const TrapezoidShapeBorder(),
      'TrapezoidBottom': const TrapezoidShapeBorder(edge: ShapeSide.top),
    },
  };
}

/// All shapes of [presetGroups] by name.
Map<String, MorphableShapeBorder> presetShapes(Size size) => {
      for (final group in presetGroups(size).values) ...group,
    };
