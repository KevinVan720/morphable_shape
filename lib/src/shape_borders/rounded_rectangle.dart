import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/rectangle.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_rectangle_styles.dart';
import 'package:morphable_shape/src/utils/geometry.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';
import 'package:morphable_shape/src/utils/scaled_side.dart';

/// A box with round corners that can have a different border on each side, like
/// one in CSS.
class RoundedRectangleShapeBorder extends MorphableShapeBorder {
  /// Creates a box. Its corners are sharp unless they have a [borderRadius].
  const RoundedRectangleShapeBorder({
    super.side,
    this.borderRadius = BorderRadius.zero,
    this.borderSides,
  });

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a
  /// percentage.
  factory RoundedRectangleShapeBorder.fromJson(Map<dynamic, dynamic> map,
      {Size? size}) {
    final saved = SavedShape(map, size);
    final shape = const RoundedRectangleShapeBorder()
        .copyWith(borderRadius: saved.corners());
    final side = saved.borderOf(shape);
    if (side != null) return shape.copyWith(side: side);
    final sides = saved.read<Map<dynamic, dynamic>>('borderSides');
    return shape.copyWith(
        borderSides: sides == null
            ? null
            : RectangleBorderSides.fromJson(sides, size: size));
  }

  /// How large each corner is.
  ///
  /// If they don't fit into the box, all of them are scaled down by the same
  /// amount. So a very large radius makes the ends of the box round.
  final BorderRadiusGeometry borderRadius;

  /// The borders of all four sides, instead of a single [side].
  final RectangleBorderSides? borderSides;

  /// The border of all sides. If there are [borderSides], it is the first one of
  /// them that is drawn.
  @override
  BorderSide get side {
    if (borderSides case final sides?) {
      return [sides.top, sides.right, sides.bottom, sides.left].firstWhere(
          (side) => side.style != BorderStyle.none,
          orElse: () => BorderSide.none);
    }
    return super.side;
  }

  @override
  EdgeInsetsGeometry get dimensions {
    if (borderSides case final sides?) {
      return EdgeInsets.fromLTRB(_widthOf(sides.left), _widthOf(sides.top),
          _widthOf(sides.right), _widthOf(sides.bottom));
    }
    return super.dimensions;
  }

  @override
  Map<String, dynamic> toJson() => {
        'type': 'RoundedRectangle',
        if (borderSides == null) 'border': sideToJson(side),
        // Version 2 only knows these.
        'borderSides': (borderSides ?? RectangleBorderSides.all(side)).toJson(),
        'borderRadius': cornersToJson(borderRadius),
      };

  /// The same shape, except for what is given.
  ///
  /// A new [side] replaces the [borderSides].
  @override
  RoundedRectangleShapeBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
    RectangleBorderSides? borderSides,
  }) {
    return RoundedRectangleShapeBorder(
      side: side ?? super.side,
      borderRadius: borderRadius ?? this.borderRadius,
      borderSides: borderSides ?? (side == null ? this.borderSides : null),
    );
  }

  @override
  RoundedRectangleShapeBorder scale(double t) => RoundedRectangleShapeBorder(
        side: super.side.scaled(t),
        borderRadius: borderRadius * t,
        borderSides: borderSides?.scale(t),
      );

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is RectangleShapeBorder || shape is RoundedRectangleShapeBorder;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
          {TextDirection? textDirection}) =>
      _pathOf(fitCorners(rect, borderRadius.resolve(textDirection)), rect.size);

  /// Each corner has a node where one side ends and the next one starts.
  static DynamicPath _pathOf(RRect box, Size size) {
    final nodes = <DynamicNode>[];
    void addCorner(Radius radius, double x, double y, double startAngle) {
      final ellipse = Rect.fromCenter(
          center: Offset(x, y), width: 2 * radius.x, height: 2 * radius.y);
      final sum = radius.x + radius.y;
      final share = sum == 0
          ? 0.5
          : (startAngle.abs() == pi / 2 ? radius.x : radius.y) / sum;
      final middle = share * pi / 2;
      nodes.addArc(ellipse, startAngle, middle, splitTimes: 0);
      final [_, control1, control2, end] = arcToCubics(
          ellipse, startAngle + middle, pi / 2 - middle,
          splitTimes: 0);
      nodes.cubicTo(control1, control2, end);
    }

    addCorner(box.trRadius, box.right - box.trRadiusX, box.top + box.trRadiusY,
        -pi / 2);
    addCorner(
        box.brRadius, box.right - box.brRadiusX, box.bottom - box.brRadiusY, 0);
    addCorner(box.blRadius, box.left + box.blRadiusX,
        box.bottom - box.blRadiusY, pi / 2);
    addCorner(
        box.tlRadius, box.left + box.tlRadiusX, box.top + box.tlRadiusY, pi);
    return DynamicPath(size: size, nodes: nodes);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoundedRectangleShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side &&
          other.borderRadius == borderRadius &&
          other.borderSides == borderSides;

  @override
  int get hashCode => Object.hash(side, borderRadius, borderSides);
}

double _widthOf(BorderSide side) =>
    side.style == BorderStyle.none ? 0 : side.width;

/// What the [sides] of a [shape] leave free. It has as many nodes as the shape.
DynamicPath insideOfBorderSides(RoundedRectangleShapeBorder shape,
    RectangleBorderSides sides, Rect rect, TextDirection? textDirection) {
  final box = fitCorners(rect, shape.borderRadius.resolve(textDirection));
  final left = _widthOf(sides.left), right = _widthOf(sides.right);
  final top = _widthOf(sides.top), bottom = _widthOf(sides.bottom);
  // Borders that are wider than the box meet in between.
  final fit = [
    1.0,
    if (left + right > 0) rect.width / (left + right),
    if (top + bottom > 0) rect.height / (top + bottom),
  ].reduce(min);
  final corner = Offset(left, top) * fit;
  Radius inside(Radius radius, double x, double y) =>
      Radius.elliptical(max(0, radius.x - x * fit), max(0, radius.y - y * fit));
  return RoundedRectangleShapeBorder._pathOf(
    fitCorners(
      Rect.fromLTRB(
          corner.dx,
          corner.dy,
          max(corner.dx, rect.width - right * fit),
          max(corner.dy, rect.height - bottom * fit)),
      BorderRadius.only(
        topLeft: inside(box.tlRadius, left, top),
        topRight: inside(box.trRadius, right, top),
        bottomLeft: inside(box.blRadius, left, bottom),
        bottomRight: inside(box.brRadius, right, bottom),
      ),
    ),
    rect.size,
  );
}
