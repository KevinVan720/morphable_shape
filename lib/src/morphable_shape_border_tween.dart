import 'package:morphable_shape/src/common_includes.dart';

/// How to morph between two shapes.
@Deprecated('There is only one way to morph now, so this can be left out.')
enum MorphMethod { auto, weighted, unweighted }

/// Morphs between two shapes. If one of them is null, it is a rectangle.
class MorphableShapeBorderTween extends Tween<MorphableShapeBorder?> {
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
  MorphableShapeBorder? lerp(double t) {
    if (begin == null && end == null) return null;
    const rectangle = RectangleShapeBorder();
    return MorphShapeBorder.lerp(begin ?? rectangle, end ?? rectangle, t)
        as MorphableShapeBorder;
  }
}
