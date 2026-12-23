import 'package:animated_box_decoration/animated_box_decoration.dart';
import 'package:flutter/widgets.dart';
import 'package:morphable_shape/morphable_shape.dart';

class ListShapeShadowTween extends Tween<List<ShapeShadow>?> {
  ListShapeShadowTween({
    super.begin,
    super.end,
  });

  @override
  List<ShapeShadow>? lerp(double t) {
    return ShapeShadow.lerpList(begin, end, t);
  }
}

/// Morphs between any two shapes, also between those of Flutter.
class _ShapeTween extends Tween<ShapeBorder?> {
  _ShapeTween({super.begin});

  @override
  ShapeBorder? lerp(double t) {
    final begin = this.begin, end = this.end;
    if (begin == null || end == null) return end;
    final shape = ShapeBorder.lerp(begin, end, t);
    // Flutter returns one of the shapes if it can't morph them.
    return identical(shape, begin) || identical(shape, end)
        ? MorphShapeBorder.lerp(begin, end, t)
        : shape;
  }
}

///An implicitly animated version of the DecoratedShadowedShape widget
class AnimatedDecoratedShadowedShape extends ImplicitlyAnimatedWidget {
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

  final Widget? child;
  final List<ShapeShadow>? shadows;
  final List<ShapeShadow>? insetShadows;
  final Decoration? decoration;
  final ShapeBorder? shape;

  /// This has no effect.
  @Deprecated('There is only one way to morph now, so this can be left out.')
  final MorphMethod? method;

  @override
  AnimatedWidgetBaseState<AnimatedDecoratedShadowedShape> createState() =>
      _AnimatedShadowedShapeState();
}

class _AnimatedShadowedShapeState
    extends AnimatedWidgetBaseState<AnimatedDecoratedShadowedShape> {
  _ShapeTween? _shapeTween;
  ListShapeShadowTween? _listShadowTween;
  ListShapeShadowTween? _listInsetShadowTween;
  DecorationTween? _decorationTween;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _shapeTween = visitor(_shapeTween, widget.shape,
            (dynamic value) => _ShapeTween(begin: value as ShapeBorder))
        as _ShapeTween?;
    _listShadowTween = visitor(
            _listShadowTween,
            widget.shadows,
            (dynamic value) =>
                ListShapeShadowTween(begin: value as List<ShapeShadow>))
        as ListShapeShadowTween?;
    _listInsetShadowTween = visitor(
            _listInsetShadowTween,
            widget.insetShadows,
            (dynamic value) =>
                ListShapeShadowTween(begin: value as List<ShapeShadow>))
        as ListShapeShadowTween?;
    _decorationTween = visitor(
            _decorationTween,
            widget.decoration,
            (dynamic value) =>
                SmoothDecorationTween(begin: value as Decoration))
        as DecorationTween?;
  }

  @override
  Widget build(BuildContext context) {
    final Animation<double> animation = this.animation;
    return DecoratedShadowedShape(
      decoration: _decorationTween?.evaluate(animation),
      shape: _shapeTween?.evaluate(animation),
      shadows: _listShadowTween?.evaluate(animation),
      insetShadows: _listInsetShadowTween?.evaluate(animation),
      child: widget.child,
    );
  }
}
