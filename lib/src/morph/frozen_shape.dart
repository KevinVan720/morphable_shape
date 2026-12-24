import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/morph/shape_outline.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/morph.dart';

/// What a morph looked like when it was interrupted.
///
/// It becomes the start of the next morph. If that goes on, for example because
/// a shape follows a finger, this takes the place of everything it was made of.
class FrozenShape extends ShapeBorder {
  FrozenShape._(MorphShapeBorder morph)
      : _looks = _Looks(morph),
        side = morph.side,
        hasOnlySide = hasOneSide(morph),
        dimensions = morph.dimensions,
        relative = relativeOf(morph);

  /// The shape that takes the place of [morph], always the same one.
  static ShapeBorder of(MorphShapeBorder morph) {
    final known = _frozen[morph];
    if (known != null) return known;
    for (final older in _findIn(morph)) {
      // Nobody has seen this morph, so nobody can see that it is replaced.
      if (older._looks.isEmpty) return morph.end;
      older._looks.forgetMorph();
    }
    return _frozen[morph] = FrozenShape._(morph);
  }

  static final Expando<FrozenShape> _frozen = Expando();

  static Iterable<FrozenShape> _findIn(ShapeBorder shape) => switch (shape) {
        FrozenShape() => [shape],
        MorphShapeBorder(:final begin, :final end) =>
          _findIn(begin).followedBy(_findIn(end)),
        _ => const [],
      };

  final _Looks _looks;

  final BorderSide side;

  /// Whether there is nothing more to the border than this [side].
  final bool hasOnlySide;

  /// A shape of this package that has the same nodes, if there is one.
  final MorphableShapeBorder? relative;

  @override
  final EdgeInsetsGeometry dimensions;

  ShapeOutline outlineOf(Size size, TextDirection? textDirection) =>
      // Nodes that are the same don't get more and more, and have to stay.
      _looks.of(size, textDirection, simplify: relative == null);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection).toPath(rect.topLeft);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection).toInnerPath(rect.topLeft);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection)
          .paintBorder(canvas, rect, textDirection: textDirection);

  @override
  ShapeBorder scale(double t) => this;
}

/// The outlines of a morph in the last sizes it was drawn in.
class _Looks {
  _Looks(this._morph);

  MorphShapeBorder? _morph;
  final List<(Size, ShapeOutline)> _looks = [];

  /// Which segments of the morph were left in the first size. They should be the
  /// same in the others, so that it is known which of them belong together.
  List<int>? _left;

  /// Shadows are drawn in other sizes than their shape.
  static const int _maxSizes = 4;

  bool get isEmpty => _looks.isEmpty;

  /// From now on, the outlines in other sizes are only stretched.
  void forgetMorph() => _morph = null;

  ShapeOutline of(Size size, TextDirection? textDirection,
      {required bool simplify}) {
    for (final (known, outline) in _looks) {
      if (known == size) return outline;
    }
    final morph = _morph;
    if (morph != null) {
      ShapeOutline outline = ShapeOutline.of(morph, size, textDirection);
      if (simplify) {
        final (simple, left) = outline.simplified(_left);
        outline = simple;
        _left ??= left;
      }
      _looks.add((size, outline));
      if (_looks.length > _maxSizes) _looks.removeAt(0);
      return _looks.last.$2;
    }
    double distance(Size known) =>
        (known.width - size.width).abs() + (known.height - size.height).abs();
    final (known, outline) =
        _looks.reduce((a, b) => distance(b.$1) < distance(a.$1) ? b : a);
    return outline.scale(size.width / known.width, size.height / known.height);
  }
}
