import 'dart:math' show max;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_class_parser/flutter_class_parser.dart';
import 'package:morphable_shape/src/utils/fractions.dart';
import 'package:morphable_shape/src/utils/lerp_color.dart';
import 'package:morphable_shape/src/utils/lerp_gradient.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';

/// A [BorderSide] that can have a gradient, and go only a part of the way around.
///
/// All shapes of this package take it as their `side`. It also fits wherever
/// Flutter takes a [BorderSide], but the shapes of Flutter only draw its color.
///
/// ```dart
/// // Half of a ring, with round ends.
/// const CircleShapeBorder(
///   side: DynamicBorderSide(
///     width: 8,
///     gradient: SweepGradient(colors: [Colors.blue, Colors.purple]),
///     endFraction: 0.5,
///     strokeCap: StrokeCap.round,
///   ),
/// )
/// ```
@immutable
class DynamicBorderSide extends BorderSide {
  /// Creates a side. Without any arguments it is a black line inside of the
  /// shape, one pixel wide.
  const DynamicBorderSide({
    super.color,
    super.width,
    super.style,
    super.strokeAlign,
    this.gradient,
    this.beginFraction = 0,
    this.endFraction = 1,
    this.shiftFraction = 0,
    this.strokeJoin = StrokeJoin.miter,
    this.strokeCap = StrokeCap.butt,
  })  : assert(beginFraction >= 0 && beginFraction <= 1, notAFraction),
        assert(endFraction >= 0 && endFraction <= 1, notAFraction),
        assert(shiftFraction >= 0 && shiftFraction <= 1, notAFraction);

  /// A [DynamicBorderSide] that looks like [side].
  factory DynamicBorderSide.fromBorderSide(BorderSide side) =>
      side is DynamicBorderSide
          ? side
          : DynamicBorderSide(
              color: side.color,
              width: side.width,
              style: side.style,
              strokeAlign: side.strokeAlign,
            );

  /// Reads what [toJson] has saved.
  ///
  /// A file of version 2 has no `strokeAlign`. Its border is drawn the way it was
  /// then, with one half outside of the shape.
  factory DynamicBorderSide.fromJson(Map<dynamic, dynamic> map) =>
      DynamicBorderSide.fromBorderSide(SavedShape({'side': map})
          .side('side', strokeAlign: BorderSide.strokeAlignCenter)!);

  /// The side as a map that can be encoded as JSON.
  Map<String, dynamic> toJson() => {
        ...plainSideToJson(this),
        if (gradient case final gradient?) 'gradient': gradient.toJson(),
        if (beginFraction != 0) 'begin': fractionToJson(beginFraction),
        if (endFraction != 1) 'end': fractionToJson(endFraction),
        if (shiftFraction != 0) 'shift': fractionToJson(shiftFraction),
        'strokeCap': strokeCap.name,
        'strokeJoin': strokeJoin.name,
      };

  /// Replaces the [color]. Only the opacity of the color is still used.
  final Gradient? gradient;

  /// Where the border begins on its way around the shape, from 0 to 1.
  ///
  /// It doesn't matter whether this or the [endFraction] is larger.
  final double beginFraction;

  /// Where the border ends on its way around the shape, from 0 to 1.
  final double endFraction;

  /// How far the border is moved along the shape, from 0 to 1.
  ///
  /// This only makes a difference if not all of it is drawn. Animate it to let a
  /// piece of a border run around the shape.
  final double shiftFraction;

  /// What the corners of the border look like.
  ///
  /// This can only be seen at corners of the shape that the border goes around on
  /// the outside.
  final StrokeJoin strokeJoin;

  /// What both ends of the border look like, if not all of it is drawn.
  final StrokeCap strokeCap;

  /// A side that isn't drawn.
  static const DynamicBorderSide none =
      DynamicBorderSide(width: 0, style: BorderStyle.none);

  /// Whether the border goes all the way around the shape.
  bool get isWhole =>
      beginFraction <= 0 && endFraction >= 1 ||
      beginFraction >= 1 && endFraction <= 0;

  @override
  DynamicBorderSide copyWith({
    Color? color,
    double? width,
    BorderStyle? style,
    double? strokeAlign,
    Gradient? gradient,
    double? beginFraction,
    double? endFraction,
    double? shiftFraction,
    StrokeJoin? strokeJoin,
    StrokeCap? strokeCap,
  }) {
    return DynamicBorderSide(
      color: color ?? this.color,
      width: width ?? this.width,
      style: style ?? this.style,
      strokeAlign: strokeAlign ?? this.strokeAlign,
      gradient: gradient ?? this.gradient,
      beginFraction: beginFraction ?? this.beginFraction,
      endFraction: endFraction ?? this.endFraction,
      shiftFraction: shiftFraction ?? this.shiftFraction,
      strokeJoin: strokeJoin ?? this.strokeJoin,
      strokeCap: strokeCap ?? this.strokeCap,
    );
  }

  /// The same side, [t] times as wide.
  @override
  DynamicBorderSide scale(double t) => copyWith(
      width: max(0, width * t), style: t <= 0 ? BorderStyle.none : style);

  /// The side on the way from [a] to [b].
  ///
  /// If only one of them is drawn, it fades in or out where it is.
  static DynamicBorderSide lerp(BorderSide a, BorderSide b, double t) {
    DynamicBorderSide begin = DynamicBorderSide.fromBorderSide(a);
    DynamicBorderSide end = DynamicBorderSide.fromBorderSide(b);
    if (t == 0) return begin;
    if (t == 1) return end;
    if (begin.style != end.style) {
      DynamicBorderSide hide(DynamicBorderSide side, double width) =>
          side.copyWith(
              color: side.color.withAlpha(0),
              width: width,
              style: BorderStyle.solid);
      if (begin.style == BorderStyle.none) {
        begin = hide(end, begin.width);
      } else {
        end = hide(begin, end.width);
      }
    }
    final width = lerpDouble(begin.width, end.width, t)!;
    // Curves can overshoot.
    if (width < 0) return none;
    double lerp(double a, double b) => lerpDouble(a, b, t)!.clamp(0, 1);
    return DynamicBorderSide(
      color: lerpColor(begin.color, end.color, t),
      width: width,
      style: begin.style,
      strokeAlign:
          lerpDouble(begin.strokeAlign, end.strokeAlign, clampDouble(t, 0, 1))!,
      gradient:
          lerpGradient(begin.gradient, end.gradient, begin.color, end.color, t),
      beginFraction: lerp(begin.beginFraction, end.beginFraction),
      endFraction: lerp(begin.endFraction, end.endFraction),
      shiftFraction: lerp(begin.shiftFraction, end.shiftFraction),
      strokeJoin: t < 0.5 ? begin.strokeJoin : end.strokeJoin,
      strokeCap: t < 0.5 ? begin.strokeCap : end.strokeCap,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      super == other &&
          other is DynamicBorderSide &&
          other.gradient == gradient &&
          other.beginFraction == beginFraction &&
          other.endFraction == endFraction &&
          other.shiftFraction == shiftFraction &&
          other.strokeJoin == strokeJoin &&
          other.strokeCap == strokeCap;

  @override
  int get hashCode => Object.hash(super.hashCode, gradient, beginFraction,
      endFraction, shiftFraction, strokeJoin, strokeCap);

  @override
  String toStringShort() => 'DynamicBorderSide';

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty('gradient', gradient, defaultValue: null))
      ..add(DoubleProperty('beginFraction', beginFraction, defaultValue: 0.0))
      ..add(DoubleProperty('endFraction', endFraction, defaultValue: 1.0))
      ..add(DoubleProperty('shiftFraction', shiftFraction, defaultValue: 0.0))
      ..add(EnumProperty('strokeJoin', strokeJoin,
          defaultValue: StrokeJoin.miter))
      ..add(EnumProperty('strokeCap', strokeCap, defaultValue: StrokeCap.butt));
  }
}
