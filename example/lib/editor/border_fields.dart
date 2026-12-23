import 'package:flutter/material.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'fields.dart';
import 'shape_fields.dart';

/// Everything that can be changed about the border of a [shape]. A rounded
/// rectangle can also have four different ones.
ShapeFields fieldsOfBorder(Shape shape) {
  final border = _side('', shape.side, (side) => shape.copyWith(side: side));
  if (shape is! RoundedRectangleShapeBorder) return border;
  final sides = shape.borderSides;
  Shape change(RectangleBorderSides sides) =>
      shape.copyWith(borderSides: sides);
  return [
    SwitchField(
        'fourSides',
        sides != null,
        (value) => value
            ? change(RectangleBorderSides.all(shape.side))
            : shape.copyWith(side: shape.side)),
    if (sides == null)
      ...border
    else ...[
      ..._side('top', sides.top, (side) => change(sides.copyWith(top: side))),
      ..._side(
          'right', sides.right, (side) => change(sides.copyWith(right: side))),
      ..._side('bottom', sides.bottom,
          (side) => change(sides.copyWith(bottom: side))),
      ..._side(
          'left', sides.left, (side) => change(sides.copyWith(left: side))),
    ],
  ];
}

enum _Fill { color, linear, radial, sweep }

final _palette = [
  for (final color in [...Colors.primaries, Colors.black, Colors.white])
    color.withAlpha(255),
];

/// The fields of one border. If it is only drawn on the edge with this [name],
/// it goes all the way along it, and is always inside.
ShapeFields _side(
    String name, BorderSide borderSide, Shape Function(BorderSide) change) {
  final side = DynamicBorderSide.fromBorderSide(borderSide);
  final isDrawn = side.style != BorderStyle.none;
  final border = SwitchField<Shape>(
      '${name}Border',
      isDrawn,
      (value) => change(value
          ? const DynamicBorderSide(color: Color(0xFF3F51B5), width: 8)
          : BorderSide.none));
  if (!isDrawn) return [border];

  final fill = switch (side.gradient) {
    null => _Fill.color,
    RadialGradient() => _Fill.radial,
    SweepGradient() => _Fill.sweep,
    _ => _Fill.linear,
  };
  final colors = side.gradient?.colors ?? [side.color.withValues(alpha: 1)];
  // This can't be done with copyWith, which doesn't remove a gradient.
  Shape fillWith(_Fill fill, List<Color> colors) => change(DynamicBorderSide(
        // Of the color, only the opacity is used if there is a gradient.
        color: (fill == _Fill.color ? colors.first : const Color(0xFF000000))
            .withValues(alpha: side.color.a),
        gradient: switch (fill) {
          _Fill.color => null,
          _Fill.linear => LinearGradient(colors: colors),
          _Fill.radial => RadialGradient(colors: colors),
          _Fill.sweep => SweepGradient(colors: colors),
        },
        width: side.width,
        strokeAlign: side.strokeAlign,
        beginFraction: side.beginFraction,
        endFraction: side.endFraction,
        shiftFraction: side.shiftFraction,
        strokeJoin: side.strokeJoin,
        strokeCap: side.strokeCap,
      ));
  const newColors = [Color(0xFF3F51B5), Color(0xFFFFC107)];
  List<Color> resized(int count) => [
        ...colors.take(count),
        for (int i = colors.length; i < count; i++) newColors[i % 2],
      ];
  return [
    border,
    NumberField('${name}Width', side.width,
        (value) => change(side.copyWith(width: value)),
        max: 40),
    NumberField(
        '${name}Opacity',
        (side.color.a * 100).round() / 100,
        (value) => change(
            side.copyWith(color: side.color.withAlpha((value * 255).round())))),
    Field<Shape, _Fill>('${name}Fill', fill,
        (value) => fillWith(value, colors.length > 1 ? colors : resized(2)),
        choices: _Fill.values),
    if (fill != _Fill.color)
      NumberField('${name}Colors', colors.length.toDouble(),
          (value) => fillWith(fill, resized(value.toInt())),
          min: 2, max: 6),
    for (final (index, color) in colors.indexed)
      Field<Shape, Color>('${name}Color${fill == _Fill.color ? '' : index + 1}',
          color, (value) => fillWith(fill, [...colors]..[index] = value),
          choices: _palette),
    if (name.isEmpty) ...[
      NumberField('strokeAlign', side.strokeAlign,
          (value) => change(side.copyWith(strokeAlign: value)),
          min: -1),
      NumberField('beginFraction', side.beginFraction,
          (value) => change(side.copyWith(beginFraction: value))),
      NumberField('endFraction', side.endFraction,
          (value) => change(side.copyWith(endFraction: value))),
      NumberField('shiftFraction', side.shiftFraction,
          (value) => change(side.copyWith(shiftFraction: value))),
      Field<Shape, StrokeCap>('strokeCap', side.strokeCap,
          (value) => change(side.copyWith(strokeCap: value)),
          choices: StrokeCap.values),
      Field<Shape, StrokeJoin>('strokeJoin', side.strokeJoin,
          (value) => change(side.copyWith(strokeJoin: value)),
          choices: StrokeJoin.values),
    ],
  ];
}
