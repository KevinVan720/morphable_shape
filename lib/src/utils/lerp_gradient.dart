import 'package:flutter/painting.dart';

/// Interpolates between two gradients, or between a color and a gradient.
///
/// The colors are used on a side that has no gradient. Their opacity is left out,
/// because a [Paint] applies the one of its color to its gradient as well.
Gradient? lerpGradient(Gradient? begin, Gradient? end, Color beginColor,
    Color endColor, double t) {
  if (begin == null && end == null) return null;
  final from = begin ?? _solid(end!, beginColor.withAlpha(0xFF));
  final to = end ?? _solid(begin!, endColor.withAlpha(0xFF));
  if (from == null || to == null || from.runtimeType == to.runtimeType) {
    return Gradient.lerp(from, to, t);
  }
  // Flutter fades the first one out before the second one fades in. With a single
  // color between them, there is never nothing.
  final color = Color.lerp(_averageOf(from), _averageOf(to), 0.5)!;
  return t < 0.5
      ? Gradient.lerp(from, _solid(from, color), t * 2)
      : Gradient.lerp(_solid(to, color), to, t * 2 - 1);
}

Color _averageOf(Gradient gradient) {
  Color average = const Color(0x00000000);
  for (final (i, color) in gradient.colors.indexed) {
    average = Color.lerp(average, color, 1 / (i + 1))!;
  }
  return average;
}

/// A gradient of the same type as [like] that looks like a single color.
Gradient? _solid(Gradient like, Color color) {
  final colors = [color, color];
  return switch (like) {
    LinearGradient() => LinearGradient(
        begin: like.begin,
        end: like.end,
        colors: colors,
        tileMode: like.tileMode,
        transform: like.transform),
    RadialGradient() => RadialGradient(
        center: like.center,
        radius: like.radius,
        colors: colors,
        tileMode: like.tileMode,
        focal: like.focal,
        focalRadius: like.focalRadius,
        transform: like.transform),
    SweepGradient() => SweepGradient(
        center: like.center,
        startAngle: like.startAngle,
        endAngle: like.endAngle,
        colors: colors,
        tileMode: like.tileMode,
        transform: like.transform),
    // Other gradients can't be built from a color, so they fade in and out.
    _ => null,
  };
}
