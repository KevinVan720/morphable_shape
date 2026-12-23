import 'package:flutter/painting.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'fields.dart';
import 'shape_fields.dart';

/// The Dart code of a [shape], without the values that are the default.
String dartCodeOf(Shape shape) {
  final type = shape.toJson()['type'];
  // A shape that is read from a file without any values has the default ones.
  final defaults = parseMorphableShapeBorder({'type': type})!;
  return _call(
      '${type}ShapeBorder', _argumentsOf(shape), _argumentsOf(defaults));
}

Map<String, Object?> _argumentsOf(Shape shape) => {
      if (shape is PathShapeBorder)
        'path': shape.path
      else if (shape is RectangleShapeBorder) ...{
        'borderRadius': shape.borderRadius,
        'cornerStyles': shape.cornerStyles,
      } else if (shape is RoundedRectangleShapeBorder) ...{
        'borderRadius': shape.borderRadius,
        'borderSides': shape.borderSides,
      } else
        for (final Field(:name, :value, :isAutomatic)
            in fieldsOf(shape, const Size(100, 100)))
          if (!isAutomatic) name: value,
      if (shape is! RoundedRectangleShapeBorder || shape.borderSides == null)
        'side': shape.side,
    };

String _codeOf(Object? value) => switch (value) {
      double() => numberText(value),
      List() => _wrap('[', value.map(_codeOf), ']'),
      Offset(:final dx, :final dy) => 'Offset(${_codeOf(dx)}, ${_codeOf(dy)})',
      Size(:final width, :final height) =>
        'Size(${_codeOf(width)}, ${_codeOf(height)})',
      Color(:final a, :final r, :final g, :final b) =>
        'Color(0x${[a, r, g, b].map(_hex).join()})',
      // The most important ones have a name, such as Alignment.topLeft.
      Alignment(:final x, :final y) => '$value'.contains('(')
          ? 'Alignment(${_codeOf(x)}, ${_codeOf(y)})'
          : '$value',
      Radius(:final x, :final y) => x == y
          ? 'Radius.circular(${_codeOf(x)})'
          : 'Radius.elliptical(${_codeOf(x)}, ${_codeOf(y)})',
      BorderRadius() => _allOrOnly('BorderRadius', Radius.zero, {
          'topLeft': value.topLeft,
          'topRight': value.topRight,
          'bottomLeft': value.bottomLeft,
          'bottomRight': value.bottomRight,
        }),
      RectangleCornerStyles() =>
        _allOrOnly('RectangleCornerStyles', CornerStyle.rounded, {
          'topLeft': value.topLeft,
          'topRight': value.topRight,
          'bottomLeft': value.bottomLeft,
          'bottomRight': value.bottomRight,
        }),
      RectangleBorderSides() =>
        _allOrOnly('RectangleBorderSides', BorderSide.none, {
          'top': value.top,
          'right': value.right,
          'bottom': value.bottom,
          'left': value.left,
        }),
      BorderSide(style: BorderStyle.none) => 'BorderSide.none',
      BorderSide() => _codeOfSide(DynamicBorderSide.fromBorderSide(value)),
      LinearGradient() => _call('LinearGradient', {'colors': value.colors}),
      RadialGradient() => _call('RadialGradient', {'colors': value.colors}),
      SweepGradient() => _call('SweepGradient', {'colors': value.colors}),
      DynamicPath() =>
        _call('DynamicPath', {'size': value.size, 'nodes': value.nodes}),
      DynamicNode() => _call('DynamicNode', {
          'position': value.position,
          'prev': value.prev,
          'next': value.next,
        }),
      _ => '$value',
    };

String _codeOfSide(DynamicBorderSide side) {
  Map<String, Object?> argumentsOf(DynamicBorderSide side) => {
        'color': side.color,
        'width': side.width,
        'strokeAlign': side.strokeAlign,
        'gradient': side.gradient,
        'beginFraction': side.beginFraction,
        'endFraction': side.endFraction,
        'shiftFraction': side.shiftFraction,
        'strokeCap': side.strokeCap,
        'strokeJoin': side.strokeJoin,
      };
  // A side that Flutter can describe on its own.
  final plain = DynamicBorderSide(
      color: side.color, width: side.width, strokeAlign: side.strokeAlign);
  return _call(side == plain ? 'BorderSide' : 'DynamicBorderSide',
      argumentsOf(side), argumentsOf(const DynamicBorderSide()));
}

String _hex(double value) =>
    (value * 255).round().toRadixString(16).padLeft(2, '0').toUpperCase();

/// Something that has a value for each corner, or for each side.
String _allOrOnly(
    String name, Object defaultValue, Map<String, Object> values) {
  final first = values.values.first;
  return values.values.every((value) => value == first)
      ? '$name.all(${_codeOf(first)})'
      : _call('$name.only', values,
          values.map((key, _) => MapEntry(key, defaultValue)));
}

/// A constructor with all [arguments] that are not the same as the [defaults].
String _call(String name, Map<String, Object?> arguments,
        [Map<String, Object?> defaults = const {}]) =>
    _wrap(
      '$name(',
      [
        for (final MapEntry(:key, :value) in arguments.entries)
          if (value != null && value != defaults[key])
            '$key: ${_codeOf(value)}',
      ],
      ')',
    );

/// Puts all [items] on one line, unless it gets too long.
String _wrap(String start, Iterable<String> items, String end) {
  final line = '$start${items.join(', ')}$end';
  if (line.length <= 44 && !line.contains('\n')) return line;
  final lines = items.map((item) => '  ${item.replaceAll('\n', '\n  ')},\n');
  return '$start\n${lines.join()}$end';
}
