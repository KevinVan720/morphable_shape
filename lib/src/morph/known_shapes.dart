import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/morph/frozen_shape.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/arc.dart';
import 'package:morphable_shape/src/shape_borders/arrow.dart';
import 'package:morphable_shape/src/shape_borders/bubble.dart';
import 'package:morphable_shape/src/shape_borders/circle.dart';
import 'package:morphable_shape/src/shape_borders/morph.dart';
import 'package:morphable_shape/src/shape_borders/path.dart';
import 'package:morphable_shape/src/shape_borders/polygon.dart';
import 'package:morphable_shape/src/shape_borders/rectangle.dart';
import 'package:morphable_shape/src/shape_borders/rounded_rectangle.dart';
import 'package:morphable_shape/src/shape_borders/star.dart';
import 'package:morphable_shape/src/shape_borders/trapezoid.dart';
import 'package:morphable_shape/src/shape_borders/triangle.dart';

/// Whether a shape is one of this package, or one of Flutter's that it handles.
///
/// Nobody knows what the outlines and borders of other classes look like, even
/// if they extend one of these. While an app is developed, a hot reload can also
/// change them.
bool isKnownShape(ShapeBorder shape) =>
    _knownTypes.contains(shape.runtimeType) ||
    // The oldest Flutter that is supported doesn't have this class yet.
    shape is! MorphableShapeBorder &&
        '$shape'.startsWith('RoundedSuperellipseBorder(');

const _knownTypes = {
  ArcShapeBorder,
  ArrowShapeBorder,
  BubbleShapeBorder,
  CircleShapeBorder,
  PathShapeBorder,
  PolygonShapeBorder,
  RectangleShapeBorder,
  RoundedRectangleShapeBorder,
  StarShapeBorder,
  TrapezoidShapeBorder,
  TriangleShapeBorder,
  MorphShapeBorder,
  FrozenShape,
  // Those of Flutter.
  Border,
  BorderDirectional,
  LinearBorder,
  RoundedRectangleBorder,
  StadiumBorder,
  BeveledRectangleBorder,
  CircleBorder,
  OvalBorder,
  ContinuousRectangleBorder,
  StarBorder,
};
