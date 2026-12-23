import 'package:flutter/painting.dart';

/// Interpolates between two gradients, or between a color and a gradient.
///
/// The colors are used on a side that has no gradient. Their opacity is left out,
/// because a [Paint] applies the one of its color to its gradient as well.
Gradient? lerpGradient(Gradient? begin, Gradient? end, Color beginColor,
    Color endColor, double t) {
  if (begin == null && end == null) return null;
  return Gradient.lerp(
      begin ?? _solid(end!, beginColor), end ?? _solid(begin!, endColor), t);
}

/// A gradient of the same type as [like] that looks like a single color.
Gradient? _solid(Gradient like, Color color) {
  final opaque = color.withAlpha(0xFF);
  final colors = [opaque, opaque];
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
