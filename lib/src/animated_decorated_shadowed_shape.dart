import 'package:animated_box_decoration/animated_box_decoration.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:morphable_shape/src/decorated_shadowed_shape.dart';
import 'package:morphable_shape/src/morphable_shape_border_tween.dart';
import 'package:morphable_shape/src/shape_borders/morph.dart';
import 'package:morphable_shape/src/shape_borders/rectangle.dart';
import 'package:morphable_shape/src/ui_data_classes/shape_shadow.dart';

class _ShadowsTween extends Tween<List<BoxShadow>> {
  _ShadowsTween({super.begin});

  /// Where the animation goes to: the list from before if [shadows] are the same,
  /// because another list would start it again.
  static List<BoxShadow> target(
      _ShadowsTween? tween, List<BoxShadow>? shadows) {
    final last = tween?.end ?? tween?.begin, next = shadows ?? const [];
    return last != null && listEquals(last, next) ? last : next;
  }

  @override
  List<BoxShadow> lerp(double t) => ShapeShadow.lerpList(begin, end, t)!;
}

/// Morphs between any two shapes, also between those of Flutter.
class _ShapeTween extends Tween<ShapeBorder> {
  _ShapeTween({super.begin});

  @override
  ShapeBorder lerp(double t) {
    final begin = this.begin!, end = this.end!;
    final shape = ShapeBorder.lerp(begin, end, t)!;
    // Flutter returns one of the shapes if it can't morph them.
    return identical(shape, begin) || identical(shape, end)
        ? MorphShapeBorder.lerp(begin, end, t)
        : shape;
  }
}

/// A [DecoratedShadowedShape] that animates whenever something about it changes.
class AnimatedDecoratedShadowedShape extends ImplicitlyAnimatedWidget {
  /// Creates a box with a shape. Without a [shape], it is a rectangle.
  const AnimatedDecoratedShadowedShape({
    super.key,
    this.child,
    this.shadows,
    this.insetShadows,
    this.decoration,
    this.shape,
    @Deprecated('There is only one way to morph now, so this can be left out.')
    // ignore: deprecated_member_use_from_same_package
    this.method,
    super.curve,
    required super.duration,
    super.onEnd,
  });

  /// See [DecoratedShadowedShape.child].
  final Widget? child;

  /// See [DecoratedShadowedShape.shadows].
  final List<BoxShadow>? shadows;

  /// See [DecoratedShadowedShape.insetShadows].
  final List<BoxShadow>? insetShadows;

  /// See [DecoratedShadowedShape.decoration].
  final Decoration? decoration;

  /// See [DecoratedShadowedShape.shape].
  final ShapeBorder? shape;

  /// This has no effect.
  @Deprecated('There is only one way to morph now, so this can be left out.')
  final MorphMethod? method;

  @override
  AnimatedWidgetBaseState<AnimatedDecoratedShadowedShape> createState() =>
      _AnimatedDecoratedShadowedShapeState();
}

class _AnimatedDecoratedShadowedShapeState
    extends AnimatedWidgetBaseState<AnimatedDecoratedShadowedShape> {
  _ShapeTween? _shape;
  _ShadowsTween? _shadows;
  _ShadowsTween? _insetShadows;
  DecorationTween? _decoration;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    // Without a value there is no animation, so what is missing gets the one that
    // looks the same.
    _shape = visitor(_shape, widget.shape ?? const RectangleShapeBorder(),
        (value) => _ShapeTween(begin: value as ShapeBorder)) as _ShapeTween?;
    _shadows = visitor(_shadows, _ShadowsTween.target(_shadows, widget.shadows),
            (value) => _ShadowsTween(begin: value as List<BoxShadow>))
        as _ShadowsTween?;
    _insetShadows = visitor(
            _insetShadows,
            _ShadowsTween.target(_insetShadows, widget.insetShadows),
            (value) => _ShadowsTween(begin: value as List<BoxShadow>))
        as _ShadowsTween?;
    _decoration = visitor(
            _decoration,
            widget.decoration ?? const BoxDecoration(),
            (value) => SmoothDecorationTween(begin: value as Decoration))
        as DecorationTween?;
  }

  @override
  Widget build(BuildContext context) => DecoratedShadowedShape(
        shape: _shape?.evaluate(animation),
        shadows: _shadows?.evaluate(animation),
        insetShadows: _insetShadows?.evaluate(animation),
        // Taps go through a shape without a decoration.
        decoration: widget.decoration == null && !controller.isAnimating
            ? null
            : _decoration?.evaluate(animation),
        child: widget.child,
      );
}
