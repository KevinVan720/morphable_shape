import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'fields.dart';

typedef Shape = MorphableShapeBorder;
typedef ShapeFields = List<Field<Shape, Object>>;

/// Everything that can be changed about a [shape] in a box with a [size],
/// except for its border, and for the nodes of a path. The panel, the handles
/// and the Dart code are all made from this.
ShapeFields fieldsOf(Shape shape, Size size) => switch (shape) {
      ArcShapeBorder() => _arc(shape, size),
      ArrowShapeBorder() => _arrow(shape, size),
      BubbleShapeBorder() => _bubble(shape, size),
      PolygonShapeBorder() => _polygon(shape, size),
      RectangleShapeBorder() => _rectangle(shape, size),
      RoundedRectangleShapeBorder() => _corners(shape.borderRadius, size,
          (value) => shape.copyWith(borderRadius: value)),
      StarShapeBorder() => _star(shape, size),
      TrapezoidShapeBorder() => _trapezoid(shape, size),
      TriangleShapeBorder() => _triangle(shape, size),
      _ => const [],
    };

ShapeFields _arc(ArcShapeBorder shape, Size size) {
  final box = _TurnedBox(shape.edge, size);
  final maxHeight = size.shortestSide / 2;
  // The end of the arc, or the middle of one that goes inside.
  final x = shape.isOutward ? box.width : box.width / 2;
  return [
    _edge(shape.edge, (value) => shape.copyWith(edge: value)),
    NumberField('arcHeight', shape.arcHeight,
        (value) => shape.copyWith(arcHeight: value),
        max: maxHeight, track: box.line(x, 0, x, maxHeight)),
    SwitchField('isOutward', shape.isOutward,
        (value) => shape.copyWith(isOutward: value)),
  ];
}

ShapeFields _arrow(ArrowShapeBorder shape, Size size) {
  final box = _TurnedBox(shape.edge, size);
  final _TurnedBox(:width, :height) = box;
  return [
    _edge(shape.edge, (value) => shape.copyWith(edge: value)),
    NumberField('arrowHeightFraction', shape.arrowHeightFraction,
        (value) => shape.copyWith(arrowHeightFraction: value),
        track: box.line(width, 0, width, height)),
    NumberField('tailWidthFraction', shape.tailWidthFraction,
        (value) => shape.copyWith(tailWidthFraction: value),
        track: box.line(width / 2, height, width, height)),
  ];
}

ShapeFields _bubble(BubbleShapeBorder shape, Size size) {
  final box = _TurnedBox(shape.edge, size);
  final _TurnedBox(:width, :height) = box;
  final BubbleShapeBorder(
    :arrowCenterFraction,
    :arrowHeadFraction,
    :arrowOffset
  ) = shape;
  final start = width * arrowCenterFraction;
  // The arrow and the corners are only as large as there is space for them.
  final center = (start + arrowOffset).clamp(0.0, width);
  final maxHalf = min(center, width - center);
  final left = center - min(shape.arrowWidth / 2, maxHalf);
  final arrowHeight = min(shape.arrowHeight, height);
  final maxRadius = min(maxHalf - (center - left), (height - arrowHeight) / 2);
  return [
    _edge(shape.edge, (value) => shape.copyWith(edge: value)),
    NumberField('arrowCenterFraction', arrowCenterFraction,
        (value) => shape.copyWith(arrowCenterFraction: value),
        track: box.line(
            arrowOffset, arrowHeight, width + arrowOffset, arrowHeight)),
    NumberField('arrowHeadFraction', arrowHeadFraction ?? arrowCenterFraction,
        (value) => shape.copyWith(arrowHeadFraction: value),
        track: box.line(arrowOffset, 0, width + arrowOffset, 0),
        isAutomatic: arrowHeadFraction == null,
        // This can't be done with copyWith.
        removed: arrowHeadFraction == null
            ? null
            : BubbleShapeBorder(
                side: shape.side,
                edge: shape.edge,
                cornerRadius: shape.cornerRadius,
                arrowHeight: shape.arrowHeight,
                arrowWidth: shape.arrowWidth,
                arrowCenterFraction: arrowCenterFraction,
                arrowOffset: arrowOffset)),
    NumberField('arrowOffset', arrowOffset,
        (value) => shape.copyWith(arrowOffset: value),
        min: -start, max: width - start),
    NumberField('arrowHeight', shape.arrowHeight,
        (value) => shape.copyWith(arrowHeight: value),
        max: height, track: box.line(left, 0, left, height)),
    NumberField('arrowWidth', shape.arrowWidth,
        (value) => shape.copyWith(arrowWidth: value),
        max: 2 * maxHalf,
        track: box.line(center, arrowHeight, center + maxHalf, arrowHeight)),
    NumberField('cornerRadius', shape.cornerRadius,
        (value) => shape.copyWith(cornerRadius: value),
        max: maxRadius, track: box.line(0, height, maxRadius, height)),
  ];
}

ShapeFields _polygon(PolygonShapeBorder shape, Size size) => [
      NumberField('sides', shape.sides.toDouble(),
          (value) => shape.copyWith(sides: value.toInt()),
          min: 3, max: 16),
      _topRadius(shape.cornerRadius, size,
          (value) => shape.copyWith(cornerRadius: value)),
      _style('cornerStyle', shape.cornerStyle,
          (value) => shape.copyWith(cornerStyle: value)),
    ];

ShapeFields _star(StarShapeBorder shape, Size size) {
  // The way from the middle to one of the insets next to the top.
  final way = Offset.fromDirection(-pi / 2 + pi / shape.corners);
  Offset at(double distance, {bool isLeft = false}) =>
      Alignment(way.dx * (isLeft ? -distance : distance), way.dy * distance)
          .alongSize(size);
  final inset = 1 - shape.insetFraction;
  return [
    NumberField('corners', shape.corners.toDouble(),
        (value) => shape.copyWith(corners: value.toInt()),
        min: 3, max: 16),
    NumberField('insetFraction', shape.insetFraction,
        (value) => shape.copyWith(insetFraction: value),
        track: (at(1), at(0))),
    _topRadius(shape.cornerRadius, size,
        (value) => shape.copyWith(cornerRadius: value)),
    _style('cornerStyle', shape.cornerStyle,
        (value) => shape.copyWith(cornerStyle: value)),
    NumberField('insetRadius', shape.insetRadius,
        (value) => shape.copyWith(insetRadius: value),
        max: size.shortestSide / 2,
        track: (at(inset, isLeft: true), at(inset + 0.5, isLeft: true))),
    _style('insetStyle', shape.insetStyle,
        (value) => shape.copyWith(insetStyle: value)),
  ];
}

ShapeFields _trapezoid(TrapezoidShapeBorder shape, Size size) {
  final box = _TurnedBox(shape.edge, size);
  return [
    _edge(shape.edge, (value) => shape.copyWith(edge: value)),
    NumberField('insetFraction', shape.insetFraction,
        (value) => shape.copyWith(insetFraction: value),
        max: 0.5, track: box.line(box.width, 0, box.width / 2, 0)),
  ];
}

ShapeFields _triangle(TriangleShapeBorder shape, Size size) {
  Field<Shape, Alignment> field(String name, AlignmentGeometry point,
          Shape Function(Alignment value) changeTo) =>
      Field(name, point.resolve(TextDirection.ltr), changeTo,
          min: -1, track: (Offset.zero, size.bottomRight(Offset.zero)));
  return [
    field('point1', shape.point1, (value) => shape.copyWith(point1: value)),
    field('point2', shape.point2, (value) => shape.copyWith(point2: value)),
    field('point3', shape.point3, (value) => shape.copyWith(point3: value)),
  ];
}

ShapeFields _rectangle(RectangleShapeBorder shape, Size size) {
  final styles = shape.cornerStyles;
  Shape change(RectangleCornerStyles styles) =>
      shape.copyWith(cornerStyles: styles);
  return [
    ..._corners(shape.borderRadius, size,
        (value) => shape.copyWith(borderRadius: value)),
    _style('topLeftStyle', styles.topLeft,
        (value) => change(styles.copyWith(topLeft: value))),
    _style('topRightStyle', styles.topRight,
        (value) => change(styles.copyWith(topRight: value))),
    _style('bottomLeftStyle', styles.bottomLeft,
        (value) => change(styles.copyWith(bottomLeft: value))),
    _style('bottomRightStyle', styles.bottomRight,
        (value) => change(styles.copyWith(bottomRight: value))),
  ];
}

/// One field for all corners, followed by one for each of them.
ShapeFields _corners(BorderRadiusGeometry borderRadius, Size size,
    Shape Function(BorderRadius value) changeTo) {
  // Corners that don't fit into the box are drawn smaller.
  final RRect(:tlRadius, :trRadius, :blRadius, :brRadius) = borderRadius
      .resolve(TextDirection.ltr)
      .toRRect(Offset.zero & size)
      .scaleRadii();
  final radius = BorderRadius.only(
      topLeft: tlRadius,
      topRight: trRadius,
      bottomLeft: blRadius,
      bottomRight: brRadius);
  // A corner ends where the next ones begin, [besideX] and [besideY] it.
  Field<Shape, Radius> field(String name, Alignment corner, Radius value,
      Radius besideX, Radius besideY, BorderRadius Function(Radius) change) {
    final limit =
        Radius.elliptical(size.width - besideX.x, size.height - besideY.y);
    final tip = corner.alongSize(size), max = size.longestSide;
    return Field(
        name, value, (value) => changeTo(change(value.clamp(maximum: limit))),
        max: max, track: (tip, tip - Offset(corner.x, corner.y) * max));
  }

  return [
    NumberField('allCorners', tlRadius.x,
        (value) => changeTo(BorderRadius.circular(value)),
        max: size.shortestSide / 2),
    field('topLeft', Alignment.topLeft, tlRadius, trRadius, blRadius,
        (value) => radius.copyWith(topLeft: value)),
    field('topRight', Alignment.topRight, trRadius, tlRadius, brRadius,
        (value) => radius.copyWith(topRight: value)),
    field('bottomLeft', Alignment.bottomLeft, blRadius, brRadius, tlRadius,
        (value) => radius.copyWith(bottomLeft: value)),
    field('bottomRight', Alignment.bottomRight, brRadius, blRadius, trRadius,
        (value) => radius.copyWith(bottomRight: value)),
  ];
}

Field<Shape, ShapeSide> _edge(
        ShapeSide edge, Shape Function(ShapeSide value) changeTo) =>
    Field('edge', edge, changeTo, choices: ShapeSide.values);

Field<Shape, CornerStyle> _style(String name, CornerStyle style,
        Shape Function(CornerStyle value) changeTo) =>
    Field(name, style, changeTo, choices: CornerStyle.values);

/// The radius of all corners of a polygon or a star, with a handle at the top.
NumberField<Shape> _topRadius(
        double radius, Size size, Shape Function(double value) changeTo) =>
    Field('cornerRadius', radius, changeTo, max: size.shortestSide / 2, track: (
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.shortestSide / 2)
    ));

/// A box that is turned until one of its edges is at the top.
class _TurnedBox {
  const _TurnedBox(this.edge, this.size);

  final ShapeSide edge;
  final Size size;

  bool get _isTurned => edge == ShapeSide.left || edge == ShapeSide.right;
  double get width => _isTurned ? size.height : size.width;
  double get height => _isTurned ? size.width : size.height;

  /// Where a line in the turned box is in the real one.
  (Offset, Offset) line(double x1, double y1, double x2, double y2) =>
      (_turn(x1, y1), _turn(x2, y2));

  Offset _turn(double x, double y) => switch (edge) {
        ShapeSide.top => Offset(x, y),
        ShapeSide.bottom => Offset(x, height - y),
        ShapeSide.left => Offset(y, x),
        ShapeSide.right => Offset(height - y, x),
      };
}
