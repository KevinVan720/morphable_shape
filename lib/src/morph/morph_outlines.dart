import 'dart:collection';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show kDebugMode, listEquals, visibleForTesting;
import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/morph/known_shapes.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/outline_match.dart';
import 'package:morphable_shape/src/morph/ruler.dart';
import 'package:morphable_shape/src/morph/shape_outline.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/morph.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_border_side.dart';
import 'package:morphable_shape/src/utils/lerp_color.dart';
import 'package:morphable_shape/src/utils/lerp_gradient.dart';

/// The outlines of two shapes in one size, cut into the same number of pieces.
class MorphOutlines {
  factory MorphOutlines._(
      Size size, OutlineMatch match, ShapeOutline begin, ShapeOutline end) {
    final hasEdges = begin.innerEdge != null || end.innerEdge != null;
    return MorphOutlines._withEdges(size, match,
        hasEdges ? begin.withEdges() : begin, hasEdges ? end.withEdges() : end);
  }

  MorphOutlines._withEdges(
      this.size, OutlineMatch match, this._begin, this._end)
      : _outer =
            _Morphing(match.begin.cut(_begin.outer), match.end.cut(_end.outer)),
        _outerEdge = _between(match, _begin, _end, (shape) => shape.outerEdge),
        _innerEdge = _between(match, _begin, _end, (shape) => shape.innerEdge),
        _beginStart = match.begin.pieceAt(_begin.start.$1, _begin.start.$2),
        _endStart = match.end.pieceAt(_end.start.$1, _end.start.$2),
        _beginFills = _begin.fills == null
            ? null
            : [
                for (int i = 0; i < match.length; i++)
                  _begin.fills![match.begin.segmentOf(i)],
              ],
        _endFills = _end.fills == null
            ? null
            : [
                for (int i = 0; i < match.length; i++)
                  _end.fills![match.end.segmentOf(i)],
              ];

  /// The edge of a border. A shape that doesn't have it uses its outline.
  static _Morphing? _between(OutlineMatch match, ShapeOutline begin,
      ShapeOutline end, Outline? Function(ShapeOutline shape) edgeOf) {
    final a = edgeOf(begin), b = edgeOf(end);
    if (a == null && b == null) return null;
    return _Morphing(
        match.begin.cut(a ?? begin.outer), match.end.cut(b ?? end.outer));
  }

  final Size size;
  final ShapeOutline _begin, _end;
  final _Morphing _outer;
  final _Morphing? _outerEdge, _innerEdge;
  final (int, double) _beginStart, _endStart;
  final List<BorderFill?>? _beginFills, _endFills;

  /// The shape at [t]. If it has its [ownSide], that takes the place of all other
  /// borders.
  ShapeOutline _at(double t, BorderSide? ownSide) {
    final outer = _outer.at(t);
    final side = ownSide == null
        ? DynamicBorderSide.lerp(_begin.side, _end.side, t)
        : DynamicBorderSide.fromBorderSide(ownSide);
    final start = side.isWhole ? (0, 0.0) : _startAt(t, outer);
    if (ownSide != null) {
      return ShapeOutline(outer,
          others: _othersAt(t), side: side, start: start);
    }
    return ShapeOutline(
      outer,
      others: _othersAt(t),
      side: side,
      start: start,
      outerEdge: _outerEdge?.at(t),
      innerEdge: _innerEdge?.at(t),
      fills: _fillsAt(t),
      ownBorders: [
        for (final (shape, opacity) in _begin.ownBorders)
          if (t < 1) (shape, opacity * min(1, 1 - t)),
        for (final (shape, opacity) in _end.ownBorders)
          if (t > 0) (shape, opacity * min(1, t)),
      ],
    );
  }

  /// The other contours turn into each other if both shapes have the same ones.
  /// Otherwise they shrink into their middle, or grow out of it.
  List<(Outline, bool)> _othersAt(double t) {
    if (_others case final others?) {
      return [
        for (int i = 0; i < others.length; i++)
          (others[i].at(t), _begin.others[i].$2),
      ];
    }
    return [
      for (final (outline, isHole) in _begin.others)
        if (t < 1) (outline.shrink(min(1, 1 - t)), isHole),
      for (final (outline, isHole) in _end.others)
        if (t > 0) (outline.shrink(min(1, t)), isHole),
    ];
  }

  late final List<_Morphing>? _others = () {
    List<Object> kinds(ShapeOutline shape) => [
          for (final (outline, isHole) in shape.others)
            (outline.length, outline.signedArea > 0, isHole),
        ];
    if (!listEquals(kinds(_begin), kinds(_end))) return null;
    return [
      for (int i = 0; i < _begin.others.length; i++)
        _Morphing(_begin.others[i].$1, _end.others[i].$1),
    ];
  }();

  /// The start of a border moves along the outline, the shorter way around.
  (int, double) _startAt(double t, Outline outline) {
    // If only one of both borders has a start, it stays there.
    if (_begin.side.isWhole != _end.side.isWhole) {
      return _begin.side.isWhole ? _endStart : _beginStart;
    }
    final ruler = Ruler(outline);
    final from = ruler.shareAt(_beginStart.$1, _beginStart.$2);
    final way = ruler.shareAt(_endStart.$1, _endStart.$2) - from;
    return ruler.locate((from + (way - way.roundToDouble()) * t) % 1.0);
  }

  List<BorderFill?>? _fillsAt(double t) {
    final begin = _beginFills, end = _endFills;
    if (begin == null && end == null) return null;
    return [
      for (int i = 0; i < _outer.length; i++) _lerpFill(begin?[i], end?[i], t),
    ];
  }

  static BorderFill? _lerpFill(BorderFill? a, BorderFill? b, double t) {
    if (a == b) return a;
    // A side that is not drawn fades in or out with the look of the other one.
    if (a == null) return _fade(b!, t);
    if (b == null) return _fade(a, 1 - t);
    return (
      lerpColor(a.$1, b.$1, t),
      lerpGradient(a.$2, b.$2, a.$1, b.$1, t),
    );
  }

  static BorderFill _fade(BorderFill fill, double opacity) => (
        fill.$1.withValues(alpha: fill.$1.a * opacity.clamp(0, 1)),
        fill.$2,
      );

  /// The outline of a shape that is on the way to another one, in a [size].
  ///
  /// Everything that takes long is kept for the next frames, and for other
  /// widgets with the same shapes.
  static ShapeOutline of(
      MorphShapeBorder shape, Size size, TextDirection? textDirection) {
    final MorphShapeBorder(:begin, :end, :t) = shape;
    final ownSide = ownSideOf(shape);
    if (identical(begin, end) && ownSide != null) {
      final still = _withSide(begin, ownSide, size, textDirection);
      if (still != null) return still;
    }
    final key = _Shapes.of(begin, end, textDirection);
    final morph = _cache.remove(key) ?? _Morph(key);
    _cache[key] = morph..lastUse = ++_uses;
    _forgetOld();
    final first = morph.shapes.begin;
    return morph
        .outlinesIn(size, goal: end)
        ._at(identical(first, begin) || first == begin ? t : 1 - t, ownSide);
  }

  /// A [shape] that only gets another [side], which can change in every frame.
  static ShapeOutline? _withSide(ShapeBorder shape, BorderSide side, Size size,
      TextDirection? textDirection) {
    final ownSide = DynamicBorderSide.fromBorderSide(side);
    if (!ownSide.isWhole) return null;
    // Nobody knows whether its outline depends on the side.
    if (shape is MorphableShapeBorder && !isKnownShape(shape)) {
      return ShapeOutline.of(shape.copyWith(side: side), size, textDirection);
    }
    final ShapeOutline(:outer, :others) =
        ShapeOutline.of(shape, size, textDirection);
    return ShapeOutline(outer, others: others, side: ownSide);
  }

  /// The morph that was not used for the longest time is the first one.
  static final LinkedHashMap<_Shapes, _Morph> _cache = LinkedHashMap();
  static int _uses = 0;

  static const int _usualMorphs = 64, _maxMorphs = 512;

  /// Forgets morphs that are over.
  ///
  /// Those on the screen are used in every frame. They are kept even if there
  /// are many of them, as each frame would have to start all over otherwise.
  static void _forgetOld() {
    while (_cache.length > _usualMorphs) {
      final MapEntry(:key, value: morph) = _cache.entries.first;
      final isOver = _uses - morph.lastUse > 16 * _cache.length;
      if (!isOver && _cache.length <= _maxMorphs) return;
      _cache.remove(key);
    }
  }

  /// The number of morphs that are kept.
  @visibleForTesting
  static int get cacheLength => _cache.length;

  /// Forgets all morphs.
  @visibleForTesting
  static void clearCache() => _cache.clear();
}

/// An outline that turns into another one, piece by piece.
class _Morphing {
  _Morphing(this.begin, this.end);

  final Outline begin, end;
  late final Uint8List _smooth = Outline.smoothNodes(begin, end);

  int get length => begin.length;

  /// The outline at the last place it was needed. Widgets that morph together
  /// share it, and so do a shape and its border if they are drawn on their own.
  Outline? _last;
  double _lastT = 0;

  Outline at(double t) {
    if (_last case final last? when _lastT == t) return last;
    _lastT = t;
    return _last = Outline.lerp(begin, end, t, _smooth);
  }
}

/// Two shapes, no matter which one comes first: the way back is the same.
class _Shapes {
  _Shapes(this.begin, this.end, this.textDirection);

  /// The same object as in the last frame, if a widget still has the same shapes.
  ///
  /// It takes long to compare shapes, and to get their hash codes.
  factory _Shapes.of(
      ShapeBorder begin, ShapeBorder end, TextDirection? textDirection) {
    final last = _last[end];
    return last != null &&
            identical(last.begin, begin) &&
            last.textDirection == textDirection
        ? last
        : _last[end] = _Shapes(begin, end, textDirection);
  }

  static final Expando<_Shapes> _last = Expando();

  final ShapeBorder begin, end;
  final TextDirection? textDirection;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _Shapes &&
          other.textDirection == textDirection &&
          (other.begin == begin && other.end == end ||
              other.begin == end && other.end == begin);

  @override
  late final int hashCode =
      Object.hash(Object.hashAllUnordered([begin, end]), textDirection);
}

/// What is known about the way from one shape to another.
class _Morph {
  _Morph(this.shapes);

  final _Shapes shapes;
  final List<_SizedMatch> _matches = [];

  /// How many times any morph was used before this one was used last.
  int lastUse = 0;

  static const int _maxMatches = 8;

  /// A hot reload can change shapes that are not known.
  bool get _canKeep =>
      !kDebugMode || isKnownShape(shapes.begin) && isKnownShape(shapes.end);

  /// The outlines in a [size], for a widget whose shape turns into [goal].
  ///
  /// The object of its [goal] says which widget it is. So it keeps its match, even
  /// while another one with the same two shapes is just as large. Only widgets
  /// that share this object, such as a constant, are told apart by their size.
  MorphOutlines outlinesIn(Size size, {required ShapeBorder goal}) {
    // In most frames, only the place on the way is new.
    bool isNew = true;
    for (final match in _matches) {
      if (match.goals[goal] == null) continue;
      isNew = false;
      final outlines = _canKeep ? match.find(size) : null;
      if (outlines != null) return outlines;
    }
    if (isNew && _canKeep) {
      for (final match in _matches) {
        final outlines = match.find(size);
        if (outlines == null) continue;
        match.goals[goal] = true;
        return outlines;
      }
    }
    final own = [
      for (final match in _matches)
        if (match.goals[goal] != null) match,
    ];
    final begin = ShapeOutline.of(shapes.begin, size, shapes.textDirection);
    final end = ShapeOutline.of(shapes.end, size, shapes.textDirection);
    final match = _nearest(own, size, begin, end) ??
        _nearest(_matches, size, begin, end) ??
        _create(size, begin, end);
    match.goals[goal] = true;
    return match.add(size, begin, end);
  }

  /// The match that was used in the most similar size, if it can be used again.
  ///
  /// If only the size has changed, the same places still belong together.
  /// Otherwise a shape that is resized while it morphs could jump.
  static _SizedMatch? _nearest(List<_SizedMatch> matches, Size size,
      ShapeOutline begin, ShapeOutline end) {
    _SizedMatch? nearest;
    for (final match in matches) {
      if (match.fits(begin.outer, end.outer, size) &&
          (nearest == null || match.stepTo(size) < nearest.stepTo(size))) {
        nearest = match;
      }
    }
    return nearest;
  }

  _SizedMatch _create(Size size, ShapeOutline begin, ShapeOutline end) {
    final isDirect = begin.outer.length == end.outer.length &&
        haveSameNodes(shapes.begin, shapes.end);
    final match = _SizedMatch(isDirect
        ? OutlineMatch.nodeByNode(begin.outer.length)
        : OutlineMatch.find(begin.outer, end.outer, size));
    _matches.add(match);
    if (_matches.length > _maxMatches) _matches.removeAt(0);
    return match;
  }
}

/// A match, and the outlines of the last sizes it was used in.
class _SizedMatch {
  _SizedMatch(this._match);

  final OutlineMatch _match;
  final List<MorphOutlines> _recent = [];

  /// What the shapes of the widgets that use this match turn into.
  final Expando<bool> goals = Expando();

  /// Widgets with the same shapes can have different sizes, and shadows are
  /// drawn in other sizes than their shape.
  static const int _maxSizes = 12;

  MorphOutlines? find(Size size) {
    if (_recent.last case final last when last.size == size) return last;
    for (int i = 0; i < _recent.length; i++) {
      if (_recent[i].size != size) continue;
      final outlines = _recent.removeAt(i);
      _recent.add(outlines);
      return outlines;
    }
    return null;
  }

  MorphOutlines add(Size size, ShapeOutline begin, ShapeOutline end) {
    final outlines = MorphOutlines._(size, _match, begin, end);
    _recent.add(outlines);
    if (_recent.length > _maxSizes) _recent.removeAt(0);
    return outlines;
  }

  /// Whether this match can be used for two outlines in a new [size].
  bool fits(Outline begin, Outline end, Size size) =>
      _match.begin.outlineLength == begin.length &&
      _match.end.outlineLength == end.length &&
      distanceTo(size) < 0.5;

  /// How many pixels it is to a [size] from the nearest one of the last sizes.
  double stepTo(Size size) => [
        for (final MorphOutlines(size: last) in _recent)
          (last.width - size.width).abs() + (last.height - size.height).abs(),
      ].reduce(min);

  /// How much a [size] differs from the ones this match was used in.
  double distanceTo(Size size) {
    double change(double a, double b) =>
        (a - b).abs() < 8 ? 0 : max(a, b) / max(1, min(a, b)) - 1;
    return [
      for (final outlines in _recent)
        max(change(outlines.size.width, size.width),
            change(outlines.size.height, size.height)),
    ].reduce(min);
  }
}
