import 'package:flutter/animation.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/morph.dart';
import 'package:morphable_shape/src/shape_borders/rectangle.dart';

/// How to morph between two shapes.
@Deprecated('There is only one way to morph now, so this can be left out.')
enum MorphMethod {
  /// This is what happens now, whatever the method is.
  auto,

  /// The same as [auto].
  weighted,

  /// The same as [auto].
  unweighted,
}

/// Morphs between two shapes, for your own animations. If one of them is null, it
/// is a rectangle.
///
/// If one of them can be a shape of Flutter, use the `ShapeBorderTween` of its
/// Material library instead, which does the same.
class MorphableShapeBorderTween extends Tween<MorphableShapeBorder?> {
  /// Creates a tween from the shape [begin] to the shape [end].
  MorphableShapeBorderTween({
    super.begin,
    super.end,
    @Deprecated('There is only one way to morph now, so this can be left out.')
    // ignore: deprecated_member_use_from_same_package
    this.method = MorphMethod.auto,
  });

  /// This has no effect.
  @Deprecated('There is only one way to morph now, so this can be left out.')
  MorphMethod method;

  @override
  MorphableShapeBorder? transform(double t) => lerp(t);

  @override
  MorphableShapeBorder? lerp(double t) {
    if (begin == null && end == null) return null;
    const rectangle = RectangleShapeBorder();
    return MorphShapeBorder.lerp(begin ?? rectangle, end ?? rectangle, t)
        as MorphableShapeBorder;
  }
}
