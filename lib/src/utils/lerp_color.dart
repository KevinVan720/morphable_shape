import 'package:flutter/painting.dart';

/// The color between two others, where the more opaque one counts more, as in CSS.
///
/// [Color.lerp] also mixes in a color that nobody can see. So a white border that
/// appears from `Colors.transparent`, which is black, would be gray on the way.
Color lerpColor(Color a, Color b, double t) {
  final color = Color.lerp(a, b, t)!;
  if (a.a == b.a) return color;
  final opacity = a.a * (1 - t) + b.a * t;
  return opacity <= 0
      ? color
      : Color.lerp(a, b, b.a * t / opacity)!.withValues(alpha: color.a);
}
