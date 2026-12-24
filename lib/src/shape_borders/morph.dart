import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morph/frozen_shape.dart';
import 'package:morphable_shape/src/morph/known_shapes.dart';
import 'package:morphable_shape/src/morph/shape_outline.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/rounded_rectangle.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_border_side.dart';
import 'package:morphable_shape/src/utils/scaled_side.dart';

/// A shape on the way from [begin] to [end].
///
/// There is usually no need to create one: a `MorphableShapeBorderTween` and
/// [ShapeBorder.lerp] do, and with it all of Flutter's widgets that animate their
/// shape.
///
/// If a shape has several outlines, for example because it has a hole, the
/// longest one turns into the other shape. The rest shrinks into its middle.
///
/// If the size of the box changes on the way, the same places of both shapes keep
/// belonging together, so that nothing jumps. That is why a morph can look a
/// little different if the same shapes have just morphed in another size.
class MorphShapeBorder extends MorphableShapeBorder {
  /// Creates the shape at [t].
  const MorphShapeBorder({
    required this.begin,
    required this.end,
    required this.t,
  }) : _ownSide = null;

  const MorphShapeBorder._(this.begin, this.end, this.t, this._ownSide);

  /// The shape at a [t] of 0. This can also be one of Flutter's shapes.
  final ShapeBorder begin;

  /// The shape at a [t] of 1. This can also be one of Flutter's shapes.
  final ShapeBorder end;

  /// How far it is on the way. This can be less than 0 or more than 1, for curves
  /// that overshoot.
  final double t;

  /// What takes the place of the borders of both shapes.
  final BorderSide? _ownSide;

  /// The border on the way from the one of [begin] to the one of [end].
  @override
  BorderSide get side =>
      _ownSide ?? DynamicBorderSide.lerp(_sideOf(begin), _sideOf(end), t);

  static BorderSide _sideOf(ShapeBorder shape) => switch (shape) {
        // This one doesn't use the alignment.
        ContinuousRectangleBorder(:final side) =>
          side.copyWith(strokeAlign: BorderSide.strokeAlignCenter),
        OutlinedBorder(:final side) || FrozenShape(:final side) => side,
        BoxBorder(isUniform: true, :final top) => top,
        _ => BorderSide.none,
      };

  /// Like [ShapeBorder.lerp], but it can also morph between two shapes that are
  /// not from this package.
  ///
  /// If one of them is a [MorphShapeBorder], because an animation was
  /// interrupted, it goes on from there.
  static ShapeBorder lerp(ShapeBorder begin, ShapeBorder end, double t) {
    if (t == 0 || begin == end) return begin;
    if (t == 1) return end;
    // A border that goes all the way around can't turn into the lines that a shape
    // draws on its own. Both fade instead.
    bool hasOwnSide(ShapeBorder shape) =>
        shape is MorphShapeBorder && shape._ownSide != null;
    final canGoOn = hasOwnSide(begin) == hasOwnSide(end) ||
        hasOneSide(begin) && hasOneSide(end);
    if (begin is MorphShapeBorder && canGoOn) {
      final to = begin._shareOf(end);
      if (to != null) return begin._lerpTo(end, to, t);
    }
    if (end is MorphShapeBorder && canGoOn) {
      final from = end._shareOf(begin);
      if (from != null) return end._lerpTo(begin, from, 1 - t);
    }
    return MorphShapeBorder(begin: _limit(begin), end: _limit(end), t: t);
  }

  /// Where on the way of this morph a [shape] is, or null if it isn't. It can
  /// have another border.
  double? _shareOf(ShapeBorder shape) {
    if (shape == begin) return 0;
    if (shape == end) return 1;
    if (shape is! MorphShapeBorder) return null;
    if (shape.begin == begin && shape.end == end) return shape.t;
    if (shape.begin == end && shape.end == begin) return 1 - shape.t;
    return null;
  }

  /// The morph on the way from this one to a [shape] that is at a [share] of the
  /// same morph.
  MorphShapeBorder _lerpTo(ShapeBorder shape, double share, double t) {
    final hasOwnSide =
        _ownSide != null || shape is MorphShapeBorder && shape._ownSide != null;
    return MorphShapeBorder._(
      begin,
      end,
      this.t + (share - this.t) * t,
      hasOwnSide ? DynamicBorderSide.lerp(side, _sideOf(shape), t) : null,
    );
  }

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

  /// The same shape with another border, which stays when the morph goes on.
  @override
  MorphShapeBorder copyWith({BorderSide? side}) =>
      side == null ? this : MorphShapeBorder._(begin, end, t, side);

  @override
  MorphShapeBorder scale(double t) => MorphShapeBorder._(
      begin.scale(t), end.scale(t), this.t, _ownSide?.scaled(t));

  @override
  EdgeInsetsGeometry get dimensions => _ownSide != null
      ? super.dimensions
      : EdgeInsetsGeometry.lerp(begin.dimensions, end.dimensions, t)!
          .clamp(EdgeInsets.zero, EdgeInsetsGeometry.infinity);

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
          {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection)
          .outer
          .toDynamicPath(rect.size);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MorphShapeBorder &&
          other.runtimeType == runtimeType &&
          other.begin == begin &&
          other.end == end &&
          other.t == t &&
          other._ownSide == _ownSide;

  @override
  int get hashCode => Object.hash(begin, end, t, _ownSide);

  @override
  String toString() => 'MorphShapeBorder($begin, $end, $t)';
}

/// What takes the place of the borders of both shapes of a [morph], if anything.
BorderSide? ownSideOf(MorphShapeBorder morph) => morph._ownSide;

/// Whether the side of a [shape] says everything about its border. Some shapes draw
/// their own lines instead, for example only one at the bottom.
bool hasOneSide(ShapeBorder shape) => switch (shape) {
      MorphShapeBorder(:final begin, :final end) =>
        shape._ownSide != null || hasOneSide(begin) && hasOneSide(end),
      FrozenShape(:final hasOnlySide) => hasOnlySide,
      RoundedRectangleShapeBorder(:final borderSides) => borderSides == null,
      BoxBorder(:final isUniform) => isUniform,
      LinearBorder() => false,
      // Flutter draws two lines for this one.
      BeveledRectangleBorder(:final side) => side.style == BorderStyle.none,
      _ => isKnownShape(shape),
    };
