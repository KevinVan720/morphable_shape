import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_class_parser/flutter_class_parser.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/ui_data_classes/corner_style.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_border_side.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_rectangle_styles.dart';
import 'package:morphable_shape/src/ui_data_classes/shape_side.dart';

/// Which length of the box of a shape a percentage was meant of.
typedef LengthOf = double Function(Size box);

/// Reads a shape that was saved as JSON.
///
/// Version 2 saved sizes with a unit, such as "12.0px" or "40.0%", as a sum of
/// them, or as the smaller or the larger one of two. Shapes are still saved with
/// units, so that apps with either version can read all files.
///
/// What is missing, or has the wrong type, is null.
class SavedShape {
  const SavedShape(this._map, [this._size]);

  final Map<dynamic, dynamic> _map;

  /// The size of the box, to turn percentages into pixels and the other way
  /// around.
  final Size? _size;

  T? read<T extends Object>(String key) {
    final value = _map[key];
    return value is T ? value : null;
  }

  double? number(String key) => read<num>(key)?.toDouble();

  /// How many sides or corners a shape has.
  int? count(String key) => switch (read<num>(key)) {
        final number? when number >= 3 && number.isFinite =>
          min(number, 1000).toInt(),
        _ => null,
      };

  CornerStyle? cornerStyle(String key) => named(key, CornerStyle.values);

  ShapeSide? edge(String key) => named(key, ShapeSide.values);

  /// The one of all [values] that has this name.
  T? named<T extends Enum>(String key, List<T> values) =>
      values.asNameMap()[read<String>(key)];

  SavedShape? _object(String key) {
    final map = read<Map<dynamic, dynamic>>(key);
    return map == null ? null : SavedShape(map, _size);
  }

  /// A size in pixels.
  double? pixels(String key, LengthOf whole) {
    final value = _sizeOf(_map[key], whole, inPixels: true);
    return value == null ? null : max(0, value);
  }

  /// A size as a fraction of the [whole].
  double? fraction(String key, LengthOf whole) =>
      _sizeOf(_map[key], whole, inPixels: false)?.clamp(0, 1);

  /// A position as a fraction of the way, and a number of pixels after that. It is
  /// null if it depends on the size of the box in another way.
  (double, double)? position(String key) {
    double fraction = 0, pixels = 0;
    bool add(Object? saved) {
      if (saved is List) return saved.every(add);
      final size = _parseSize(saved);
      if (size == null) return false;
      final (value, isFraction) = size;
      isFraction ? fraction += value : pixels += value;
      return true;
    }

    return add(_map[key]) ? (fraction, pixels) : null;
  }

  double? _sizeOf(Object? saved, LengthOf whole, {required bool inPixels}) {
    double? sizeOf(Object? saved) => _sizeOf(saved, whole, inPixels: inPixels);

    switch (saved) {
      case num() || String():
        final size = _parseSize(saved);
        if (size == null) return null;
        final (value, isFraction) = size;
        if (isFraction != inPixels || value == 0) return value;
        assert(
            _size != null,
            'The size of the box is needed to read this shape, because it was '
            'saved with a percentage. For example: '
            'parseMorphableShapeBorder(json, size: const Size(200, 100))');
        final length = whole(_size ?? const Size.square(100));
        return inPixels ? value * length : value / max(1, length);
      case List():
        return saved
            .map(sizeOf)
            .nonNulls
            .fold<double>(0, (sum, value) => sum + value);
      case {'method': 'min' || 'max'}:
        final a = sizeOf(saved['value1']), b = sizeOf(saved['value2']);
        if (a == null || b == null) return a ?? b;
        return saved['method'] == 'min' ? min(a, b) : max(a, b);
      default:
        return null;
    }
  }

  /// A number, and whether it is a fraction. Otherwise, it is in pixels.
  static (double, bool)? _parseSize(Object? saved) {
    final text = switch (saved) {
      num() => '$saved',
      String() => saved.trim(),
      _ => '',
    };
    final parts = _sizeWithUnit.firstMatch(text)!;
    final value = double.tryParse(parts[1]!);
    if (value == null || !value.isFinite) return null;
    // Units of the screen, such as "vw", were always read as pixels.
    if (parts[2] != '%') return (value, false);
    // This has the same digits, but 7 / 100 can have more of them.
    return (double.tryParse('${parts[1]}e-2') ?? value / 100, true);
  }

  static final RegExp _sizeWithUnit =
      RegExp(r'^(.*?)\s*(px|%|vw|vh|vmin|vmax)?$', dotAll: true);

  /// The corners of a box.
  BorderRadiusGeometry? corners() {
    final corners = _object('borderRadius');
    if (corners == null) return null;
    Radius radius(String key) {
      final radius = corners._object(key);
      return Radius.elliptical(radius?.pixels('x', (box) => box.width) ?? 0,
          radius?.pixels('y', (box) => box.height) ?? 0);
    }

    const directional = ['topStart', 'topEnd', 'bottomStart', 'bottomEnd'];
    if (directional.any(corners._map.containsKey)) {
      return BorderRadiusDirectional.only(
        topStart: radius('topStart'),
        topEnd: radius('topEnd'),
        bottomStart: radius('bottomStart'),
        bottomEnd: radius('bottomEnd'),
      );
    }
    return BorderRadius.only(
      topLeft: radius('topLeft'),
      topRight: radius('topRight'),
      bottomLeft: radius('bottomLeft'),
      bottomRight: radius('bottomRight'),
    );
  }

  RectangleCornerStyles? cornerStyles() {
    final map = read<Map<dynamic, dynamic>>('cornerStyles');
    return map == null ? null : RectangleCornerStyles.fromJson(map);
  }

  /// A point in the box.
  AlignmentGeometry? point(String key) {
    final point = _object(key);
    if (point == null) return null;
    double at(String key, LengthOf whole) =>
        _round((point.fraction(key, whole) ?? 0) * 2 - 1);
    final y = at('dy', (box) => box.height);
    return point._map.containsKey('start')
        ? AlignmentDirectional(at('start', (box) => box.width), y)
        : Alignment(at('dx', (box) => box.width), y);
  }

  /// The border of a [shape] that has everything but its border.
  BorderSide? borderOf(MorphableShapeBorder shape) => side(
        'border',
        // Version 2 drew one half of it outside of the shape.
        strokeAlign: BorderSide.strokeAlignCenter,
        outlineLength: (box) => shape
            .getOuterPath(Offset.zero & box, textDirection: TextDirection.ltr)
            .computeMetrics()
            .fold(0, (sum, metric) => sum + metric.length),
      );

  /// One side of a border. If its alignment wasn't saved, it is [strokeAlign].
  ///
  /// It is a [DynamicBorderSide] if it was saved with something only this class
  /// has.
  BorderSide? side(
    String key, {
    required double strokeAlign,
    LengthOf outlineLength = _perimeter,
  }) {
    final side = _object(key);
    if (side == null) return null;
    if (side.read('style') == BorderStyle.none.name) return BorderSide.none;
    final plainSide = BorderSide(
      color: parseColor(side.read('color')) ?? const Color(0xFF000000),
      width: max(0, side.number('width') ?? 1),
      strokeAlign: side.number('strokeAlign') ?? strokeAlign,
    );
    const more = [
      'gradient',
      'begin',
      'end',
      'shift',
      'strokeJoin',
      'strokeCap'
    ];
    if (!more.any(side._map.containsKey)) return plainSide;
    return DynamicBorderSide(
      color: plainSide.color,
      width: plainSide.width,
      strokeAlign: plainSide.strokeAlign,
      gradient: parseGradient(side.read('gradient')),
      beginFraction: side.fraction('begin', outlineLength) ?? 0,
      endFraction: side.fraction('end', outlineLength) ?? 1,
      shiftFraction: side.fraction('shift', outlineLength) ?? 0,
      strokeJoin:
          side.named('strokeJoin', StrokeJoin.values) ?? StrokeJoin.miter,
      strokeCap: side.named('strokeCap', StrokeCap.values) ?? StrokeCap.butt,
    );
  }

  static double _perimeter(Size box) => 2 * (box.width + box.height);
}

/// A number of pixels.
String pixelsToJson(double pixels) => '${pixels}px';

/// A position after a [fraction] of the way and a number of [pixels].
Object positionToJson(double fraction, double pixels) => pixels == 0
    ? fractionToJson(fraction)
    : [fractionToJson(fraction), pixelsToJson(pixels)];

/// A fraction from 0 to 1 as a percentage.
///
/// It has exactly the same digits, but 0.07 * 100 is 7.000000000000001.
String fractionToJson(double fraction) {
  final text = '$fraction';
  if (!text.startsWith('0.')) return fraction < 0.5 ? '0.0%' : '100.0%';
  final digits = text.substring(2).padRight(3, '0');
  return '${int.parse(digits.substring(0, 2))}.${digits.substring(2)}%';
}

Map<String, dynamic> cornersToJson(BorderRadiusGeometry corners) {
  Map<String, dynamic> radius(Radius radius) =>
      {'x': pixelsToJson(radius.x), 'y': pixelsToJson(radius.y)};
  final BorderRadius(:topLeft, :topRight, :bottomLeft, :bottomRight) =
      corners.resolve(TextDirection.ltr);
  return {
    if (corners is BorderRadiusDirectional) ...{
      'topStart': radius(corners.topStart),
      'topEnd': radius(corners.topEnd),
      'bottomStart': radius(corners.bottomStart),
      'bottomEnd': radius(corners.bottomEnd),
    },
    // Version 2 only knows these.
    'topLeft': radius(topLeft),
    'topRight': radius(topRight),
    'bottomLeft': radius(bottomLeft),
    'bottomRight': radius(bottomRight),
  };
}

/// A point in the box, as percentages from its top left or top start corner.
Map<String, dynamic> pointToJson(AlignmentGeometry point) {
  String at(double alignment) =>
      fractionToJson(_round((alignment + 1) / 2).clamp(0, 1));
  final Alignment(:x, :y) = point.resolve(TextDirection.ltr);
  return {
    if (point is AlignmentDirectional) 'start': at(point.start),
    // Version 2 only knows these.
    'dx': at(x),
    'dy': at(y),
  };
}

Map<String, dynamic> sideToJson(BorderSide side) =>
    side is DynamicBorderSide ? side.toJson() : plainSideToJson(side);

/// What every side has, also one of Flutter.
Map<String, dynamic> plainSideToJson(BorderSide side) => {
      'color': side.color.toJson(),
      'width': side.width,
      'style': side.style.name,
      'strokeAlign': side.strokeAlign,
    };

/// Without what an addition has left in the last digits, as in
/// 0.30000000000000004.
double _round(double value) => double.parse(value.toStringAsFixed(15));
