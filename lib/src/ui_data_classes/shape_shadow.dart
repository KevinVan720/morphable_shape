import 'dart:math' show max, min;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_class_parser/flutter_class_parser.dart';
import 'package:morphable_shape/src/utils/lerp_color.dart';
import 'package:morphable_shape/src/utils/lerp_gradient.dart';

/// A [BoxShadow] that can have a gradient.
///
/// Only the widgets of this package draw the gradient. Everywhere else, for
/// example in a [ShapeDecoration], the shadow has its [color].
@immutable
class ShapeShadow extends BoxShadow {
  /// Creates a shadow. It is black and right behind the shape unless something
  /// else is given.
  const ShapeShadow({
    super.color,
    super.offset,
    super.blurRadius,
    super.spreadRadius,
    super.blurStyle,
    this.gradient,
  });

  /// A [ShapeShadow] that looks like [source].
  factory ShapeShadow.fromBoxShadow(BoxShadow source) => source is ShapeShadow
      ? source
      : ShapeShadow(
          color: source.color,
          offset: source.offset,
          blurRadius: source.blurRadius,
          spreadRadius: source.spreadRadius,
          blurStyle: source.blurStyle,
        );

  /// The shadow as a map that can be encoded as JSON. To read it, use
  /// `parseShapeShadow`.
  Map<String, dynamic> toJson() => {
        'color': color.toJson(),
        'offset': offset.toJson(),
        'blurRadius': blurRadius,
        if (gradient case final gradient?) 'gradient': gradient.toJson(),
        'spreadRadius': spreadRadius,
        if (blurStyle != BlurStyle.normal) 'blurStyle': blurStyle.name,
      };

  /// Replaces the [color]. Only the opacity of the color is still used.
  final Gradient? gradient;

  @override
  ShapeShadow copyWith({
    Color? color,
    Offset? offset,
    double? blurRadius,
    double? spreadRadius,
    BlurStyle? blurStyle,
    Gradient? gradient,
  }) {
    return ShapeShadow(
      color: color ?? this.color,
      offset: offset ?? this.offset,
      blurRadius: blurRadius ?? this.blurRadius,
      spreadRadius: spreadRadius ?? this.spreadRadius,
      blurStyle: blurStyle ?? this.blurStyle,
      gradient: gradient ?? this.gradient,
    );
  }

  /// The same shadow, [factor] times as large and as far away.
  @override
  ShapeShadow scale(double factor) => copyWith(
        offset: offset * factor,
        // Curves can overshoot.
        blurRadius: max(0, blurRadius * factor),
        spreadRadius: spreadRadius * factor,
      );

  /// The shadow on the way from [a] to [b].
  ///
  /// If one of them is null, the other one grows out of the shape, or shrinks
  /// back behind it.
  static ShapeShadow? lerp(BoxShadow? a, BoxShadow? b, double t) {
    final begin = a == null ? null : ShapeShadow.fromBoxShadow(a);
    final end = b == null ? null : ShapeShadow.fromBoxShadow(b);
    if (begin == null) return end?.scale(t);
    if (end == null) return begin.scale(1 - t);
    return ShapeShadow(
      color: lerpColor(begin.color, end.color, t),
      offset: Offset.lerp(begin.offset, end.offset, t)!,
      blurRadius: max(0, lerpDouble(begin.blurRadius, end.blurRadius, t)!),
      spreadRadius: lerpDouble(begin.spreadRadius, end.spreadRadius, t)!,
      blurStyle: t < 0.5 ? begin.blurStyle : end.blurStyle,
      gradient:
          lerpGradient(begin.gradient, end.gradient, begin.color, end.color, t),
    );
  }

  /// The shadows on the way from [a] to [b], one by one. If one list is longer,
  /// the rest of it grows or shrinks as in [lerp].
  static List<ShapeShadow>? lerpList(
      List<BoxShadow>? a, List<BoxShadow>? b, double t) {
    if (a == null && b == null) return null;
    a ??= const [];
    b ??= const [];
    final common = min(a.length, b.length);
    return [
      for (int i = 0; i < common; i++) lerp(a[i], b[i], t)!,
      for (final shadow in a.skip(common)) lerp(shadow, null, t)!,
      for (final shadow in b.skip(common)) lerp(null, shadow, t)!,
    ];
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      super == other && other is ShapeShadow && other.gradient == gradient;

  @override
  int get hashCode => Object.hash(super.hashCode, gradient);

  @override
  String toString() => 'ShapeShadow($color, $offset, '
      '${debugFormatDouble(blurRadius)}, ${debugFormatDouble(spreadRadius)}, '
      '$blurStyle, $gradient)';
}
