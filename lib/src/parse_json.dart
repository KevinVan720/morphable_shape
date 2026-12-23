import 'package:flutter/painting.dart';
import 'package:flutter_class_parser/flutter_class_parser.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/arc.dart';
import 'package:morphable_shape/src/shape_borders/arrow.dart';
import 'package:morphable_shape/src/shape_borders/bubble.dart';
import 'package:morphable_shape/src/shape_borders/circle.dart';
import 'package:morphable_shape/src/shape_borders/path.dart';
import 'package:morphable_shape/src/shape_borders/polygon.dart';
import 'package:morphable_shape/src/shape_borders/rectangle.dart';
import 'package:morphable_shape/src/shape_borders/rounded_rectangle.dart';
import 'package:morphable_shape/src/shape_borders/star.dart';
import 'package:morphable_shape/src/shape_borders/trapezoid.dart';
import 'package:morphable_shape/src/shape_borders/triangle.dart';
import 'package:morphable_shape/src/ui_data_classes/shape_shadow.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';

/// Reads a shape that was saved with [MorphableShapeBorder.toJson], also with
/// version 2 of this package.
///
/// Version 2 could save sizes in percent. To turn them into pixels, the [size] of
/// the box of the shape is needed. All other files can be read without it.
///
/// The result is null if the type of the shape is not known. Anything else that
/// is missing gets its default value.
MorphableShapeBorder? parseMorphableShapeBorder(Map<dynamic, dynamic>? map,
        {Size? size}) =>
    switch (map) {
      {'type': 'Arc'} => ArcShapeBorder.fromJson(map, size: size),
      {'type': 'Arrow'} => ArrowShapeBorder.fromJson(map, size: size),
      {'type': 'Bubble'} => BubbleShapeBorder.fromJson(map, size: size),
      {'type': 'Circle'} => CircleShapeBorder.fromJson(map, size: size),
      {'type': 'Path'} => PathShapeBorder.fromJson(map, size: size),
      {'type': 'Polygon'} => PolygonShapeBorder.fromJson(map, size: size),
      {'type': 'Rectangle'} => RectangleShapeBorder.fromJson(map, size: size),
      {'type': 'RoundedRectangle'} =>
        RoundedRectangleShapeBorder.fromJson(map, size: size),
      {'type': 'Star'} => StarShapeBorder.fromJson(map, size: size),
      {'type': 'Trapezoid'} => TrapezoidShapeBorder.fromJson(map, size: size),
      {'type': 'Triangle'} => TriangleShapeBorder.fromJson(map, size: size),
      _ => null,
    };

/// Reads a path that was saved with [DynamicPath.toJson].
///
/// The result is null if its size or its nodes are missing.
DynamicPath? parseDynamicPath(Map<dynamic, dynamic>? map) {
  final saved = SavedShape(map ?? const {});
  final size = parseSize(saved.read('size'));
  final nodes = saved.read<List<dynamic>>('nodes');
  if (size == null || nodes == null) return null;
  return DynamicPath(size: size, nodes: [
    for (final node in nodes.whereType<Map<dynamic, dynamic>>())
      DynamicNode.fromJson(node),
  ]);
}

/// Reads a shadow that was saved with [ShapeShadow.toJson].
ShapeShadow? parseShapeShadow(Map<dynamic, dynamic>? map) {
  if (map == null) return null;
  final saved = SavedShape(map);
  return ShapeShadow(
    color: parseColor(saved.read('color')) ?? const Color(0x00000000),
    offset: parseOffset(saved.read('offset')) ?? Offset.zero,
    blurRadius: saved.number('blurRadius') ?? 0,
    spreadRadius: saved.number('spreadRadius') ?? 0,
    gradient: parseGradient(saved.read('gradient')),
    blurStyle: saved.named('blurStyle', BlurStyle.values) ?? BlurStyle.normal,
  );
}
