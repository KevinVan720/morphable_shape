import 'package:morphable_shape/src/common_includes.dart';
import 'package:morphable_shape/src/morph/frozen_shape.dart';
import 'package:morphable_shape/src/morph/shape_outline.dart';

/// A shape on the way from [begin] to [end].
///
/// There is usually no need to create one: [MorphableShapeBorderTween] and
/// [ShapeBorder.lerp] do, and with it all of Flutter's widgets that animate their
/// shape.
///
/// If a shape has several outlines, for example because it has a hole, the
/// longest one turns into the other shape. The rest shrinks into its middle.
class MorphShapeBorder extends MorphableShapeBorder {
  const MorphShapeBorder({
    required this.begin,
    required this.end,
    required this.t,
  });

  /// The shape at a [t] of 0. This can also be one of Flutter's shapes.
  final ShapeBorder begin;

  /// The shape at a [t] of 1. This can also be one of Flutter's shapes.
  final ShapeBorder end;

  /// How far it is on the way. This can be less than 0 or more than 1, for curves
  /// that overshoot.
  final double t;

  /// Like [ShapeBorder.lerp], but it can also morph between two shapes that are
  /// not from this package.
  ///
  /// If one of them is a [MorphShapeBorder], because an animation was
  /// interrupted, it goes on from there.
  static ShapeBorder lerp(ShapeBorder begin, ShapeBorder end, double t) {
    if (t == 0 || begin == end) return begin;
    if (t == 1) return end;
    if (begin is MorphShapeBorder) {
      final to = begin._shareOf(end);
      if (to != null) return begin._at(begin.t + (to - begin.t) * t);
    }
    if (end is MorphShapeBorder) {
      final from = end._shareOf(begin);
      if (from != null) return end._at(from + (end.t - from) * t);
    }
    return MorphShapeBorder(begin: _limit(begin), end: _limit(end), t: t);
  }

  /// Where on the way of this morph a [shape] is, or null if it isn't.
  double? _shareOf(ShapeBorder shape) {
    if (shape == begin) return 0;
    if (shape == end) return 1;
    if (shape is! MorphShapeBorder) return null;
    if (shape.begin == begin && shape.end == end) return shape.t;
    if (shape.begin == end && shape.end == begin) return 1 - shape.t;
    return null;
  }

  MorphShapeBorder _at(double t) =>
      MorphShapeBorder(begin: begin, end: end, t: t);

  /// How many times a morph can be interrupted by another one before it is
  /// replaced by what it looks like.
  static const int _maxDepth = 4;

  static ShapeBorder _limit(ShapeBorder shape) =>
      shape is MorphShapeBorder && _depthOf(shape) >= _maxDepth
          ? FrozenShape.of(shape)
          : shape;

  static int _depthOf(ShapeBorder shape) => shape is MorphShapeBorder
      ? 1 + max(_depthOf(shape.begin), _depthOf(shape.end))
      : 0;

  /// A morph can't be saved, only the shapes it is made of.
  @override
  Map<String, dynamic> toJson() => {};

  @override
  MorphableShapeBorder copyWith() => this;

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) => false;

  @override
  EdgeInsetsGeometry get dimensions =>
      EdgeInsetsGeometry.lerp(begin.dimensions, end.dimensions, t)!
          .clamp(EdgeInsets.zero, EdgeInsetsGeometry.infinity);

  @override
  DynamicPath generateOuterDynamicPath(Rect rect) =>
      ShapeOutline.of(this, rect.size, TextDirection.ltr)
          .outer
          .toDynamicPath(rect.size);

  @override
  DynamicPath generateInnerDynamicPath(Rect rect) {
    final outline = ShapeOutline.of(this, rect.size, TextDirection.ltr);
    return (outline.inner ?? outline.outer).toDynamicPath(rect.size);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    final outline = ShapeOutline.of(this, rect.size, textDirection);
    return outline.inner?.toPath(rect.topLeft) ?? outline.toPath(rect.topLeft);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection)
          .paintBorder(canvas, rect, textDirection: textDirection);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MorphShapeBorder &&
          other.begin == begin &&
          other.end == end &&
          other.t == t;

  @override
  int get hashCode => Object.hash(begin, end, t);

  @override
  String toString() => 'MorphShapeBorder($begin, $end, $t)';
}
