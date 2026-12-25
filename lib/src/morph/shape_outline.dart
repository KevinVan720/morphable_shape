import 'dart:math';

import 'package:flutter/foundation.dart' show kDebugMode, listEquals;
import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morph/frozen_shape.dart';
import 'package:morphable_shape/src/morph/known_shapes.dart';
import 'package:morphable_shape/src/morph/morph_outlines.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/ruler.dart';
import 'package:morphable_shape/src/morph/side_mover.dart';
import 'package:morphable_shape/src/morph/simplify.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/morph.dart';
import 'package:morphable_shape/src/shape_borders/rectangle.dart';
import 'package:morphable_shape/src/shape_borders/rounded_rectangle.dart';
import 'package:morphable_shape/src/ui_data_classes/corner_style.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_border_side.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_rectangle_styles.dart';

/// What a part of a border is filled with.
typedef BorderFill = (Color, Gradient?);

/// How a shape looks in one size, with its top left corner at the origin.
///
/// All shapes are drawn with this, also while they turn into each other.
class ShapeOutline {
  ShapeOutline(
    this.outer, {
    this.others = const [],
    this.side = DynamicBorderSide.none,
    this.start = (0, 0),
    this.outerEdge,
    this.innerEdge,
    this.fills,
    this.ownBorders = const [],
  });

  /// The outline of any [shape], also of those that are not from this package.
  ///
  /// A frame needs it several times: to clip, for the border and for shadows. So
  /// it is kept for as long as there is a [shape] that has it.
  factory ShapeOutline.of(
      ShapeBorder shape, Size size, TextDirection? textDirection) {
    // A hot reload can change shapes that are not known.
    if (kDebugMode && !isKnownShape(shape)) {
      return _measure(shape, size, textDirection);
    }
    final recent = _recent[shape] ??= [];
    for (final (knownSize, knownDirection, outline) in recent) {
      if (knownSize == size && knownDirection == textDirection) return outline;
    }
    final outline = _measure(shape, size, textDirection);
    // Shadows are drawn in other sizes than their shape.
    if (recent.length == 4) recent.removeAt(0);
    recent.add((size, textDirection, outline));
    return outline;
  }

  static final Expando<List<(Size, TextDirection?, ShapeOutline)>> _recent =
      Expando();

  static ShapeOutline _measure(
      ShapeBorder shape, Size size, TextDirection? textDirection) {
    // Some shapes can't be measured without a size, so use one and scale it.
    if (size.width < 1 || size.height < 1) {
      final larger = Size(max(1, size.width), max(1, size.height));
      return ShapeOutline.of(shape, larger, textDirection).scale(
          max(0, size.width) / larger.width,
          max(0, size.height) / larger.height);
    }
    final rect = Offset.zero & size;
    switch (shape) {
      case MorphShapeBorder():
        return MorphOutlines.of(shape, size, textDirection);
      case FrozenShape():
        return shape.outlineOf(size, textDirection);
      case MorphableShapeBorder(:final side):
        final outer = _follow(
            shape.generateOuterDynamicPath(rect, textDirection: textDirection));
        if (shape case RoundedRectangleShapeBorder(:final borderSides?)) {
          return ShapeOutline(
            outer,
            innerEdge: _follow(
                insideOfBorderSides(shape, borderSides, rect, textDirection)),
            fills: _fillsOf(borderSides),
          );
        }
        return ShapeOutline(outer,
            side: DynamicBorderSide.fromBorderSide(side));
      case _ when !isKnownShape(shape):
        final path = shape.getOuterPath(rect, textDirection: textDirection);
        final outlines = Outline.allFromPath(path);
        return ShapeOutline(
          (outlines.firstOrNull ?? OutlineBuilder().build())
              .orPoint(rect.center),
          others: [
            for (final outline in outlines.skip(1))
              (outline, !path.contains(outline.innerPoint)),
          ],
          ownBorders: [(shape, 1)],
        );
      case BoxBorder(isUniform: true, :final top):
        return ShapeOutline(
          _box(rect, BorderRadius.zero),
          side: DynamicBorderSide.fromBorderSide(top),
        );
      case Border():
        final sides = _sides(shape.top, shape.right, shape.bottom, shape.left);
        return ShapeOutline.of(sides, size, textDirection);
      case BorderDirectional(:final start, :final end):
        final isRtl = textDirection == TextDirection.rtl;
        final sides = _sides(
            shape.top, isRtl ? start : end, shape.bottom, isRtl ? end : start);
        return ShapeOutline.of(sides, size, textDirection);
      case BeveledRectangleBorder(:final side)
          when side.style != BorderStyle.none && side.width > 0:
        // Flutter draws a line along both edges of this border, and each of them
        // is as wide as the whole border.
        final box = shape.borderRadius.resolve(textDirection).toRRect(rect);
        final hole = box.deflate(side.strokeInset);
        final outer = _beveledBox(box);
        return ShapeOutline(
          outer,
          outerEdge: _beveledBox(box.inflate(side.strokeOutset))
              .moveSides(side.width / 2),
          innerEdge: min(hole.width, hole.height) > side.width
              ? _beveledBox(hole).moveSides(-side.width / 2)
              : outer.shrink(0),
          fills: List.filled(outer.length, (side.color, null)),
        );
      case OutlinedBorder(:final side) when shape is! LinearBorder:
        return ShapeOutline(
          _flutterOutline(shape, rect, textDirection),
          side: DynamicBorderSide.fromBorderSide(
              // This one doesn't use the alignment.
              shape is ContinuousRectangleBorder
                  ? side.copyWith(strokeAlign: BorderSide.strokeAlignCenter)
                  : side),
        );
      default:
        return ShapeOutline(
          _flutterOutline(shape, rect, textDirection),
          ownBorders: [(shape, 1)],
        );
    }
  }

  static Outline _follow(DynamicPath path) =>
      Outline.fromDynamicPath(path).orPoint(path.size.center(Offset.zero));

  /// The outline of one of Flutter's shapes.
  ///
  /// Those that are boxes get the same nodes as a [RectangleShapeBorder], so
  /// that each corner stays in its place.
  static Outline _flutterOutline(
      ShapeBorder shape, Rect rect, TextDirection? textDirection) {
    final size = rect.size;
    switch (shape) {
      case LinearBorder():
        return _box(rect, BorderRadius.zero);
      case RoundedRectangleBorder():
        return _box(rect, shape.borderRadius.resolve(textDirection));
      case StadiumBorder():
        return _box(rect, BorderRadius.circular(size.shortestSide / 2));
      case BeveledRectangleBorder():
        return _beveledBox(
            shape.borderRadius.resolve(textDirection).toRRect(rect));
      case ContinuousRectangleBorder():
        return _continuousBox(size, shape.borderRadius.resolve(textDirection));
      case CircleBorder(:final eccentricity):
        final inset =
            (size.longestSide - size.shortestSide) / 2 * (1 - eccentricity);
        final isWide = size.width > size.height;
        final box = Rect.fromLTRB(
            isWide ? inset : 0,
            isWide ? 0 : inset,
            size.width - (isWide ? inset : 0),
            size.height - (isWide ? 0 : inset));
        return _box(box,
            BorderRadius.all(Radius.elliptical(box.width / 2, box.height / 2)));
      case StarBorder():
        return _star(shape, size);
      default:
        final path = shape.getOuterPath(rect, textDirection: textDirection);
        return Outline.allFromPath(path).first;
    }
  }

  /// The outline of a [StarBorder].
  ///
  /// It takes long to read one from a path. But it is the same in every size, only
  /// stretched, and it doesn't depend on the border. So each star is only read
  /// once, no matter how it moves or how many of them there are.
  static Outline _star(StarBorder shape, Size size) {
    const side = 512.0;
    final star = shape.copyWith(side: BorderSide.none);
    final outline = _stars.remove(star) ??
        Outline.allFromPath(
                star.getOuterPath(Offset.zero & const Size.square(side)))
            .first;
    _stars[star] = outline;
    if (_stars.length > _maxStars) _stars.remove(_stars.keys.first);
    double stretched(double length) =>
        star.squash * length + (1 - star.squash) * size.shortestSide;
    final width = stretched(size.width), height = stretched(size.height);
    return outline.transform(width / side, height / side,
        (size.width - width) / 2, (size.height - height) / 2);
  }

  /// The one that was not used for the longest time is the first one.
  static final Map<StarBorder, Outline> _stars = {};
  static const int _maxStars = 32;

  /// The outline of a [BeveledRectangleBorder].
  static Outline _beveledBox(RRect box) {
    Radius fit(Radius radius) => Radius.elliptical(
        min(radius.x, box.width / 2), min(radius.y, box.height / 2));
    return _box(
      box.outerRect,
      BorderRadius.only(
        topLeft: fit(box.tlRadius),
        topRight: fit(box.trRadius),
        bottomLeft: fit(box.blRadius),
        bottomRight: fit(box.brRadius),
      ),
      CornerStyle.straight,
    );
  }

  /// The outline of a [ContinuousRectangleBorder].
  ///
  /// If its corners are rounder than half of a side, Flutter lets them overlap
  /// and goes back along the side in between. That can hardly be seen, but it
  /// would unfold in a morph. So here each corner ends where the next one starts.
  static Outline _continuousBox(Size size, BorderRadius radius) {
    final Size(:width, :height) = size;
    double fit(double radius) => radius.clamp(0, size.shortestSide);
    // Where each corner is, and how to get to the start and the end of its curve.
    // Flutter swaps both radii of it.
    final corners = [
      for (final (place, Radius(:x, :y), back) in [
        (Offset.zero, radius.topLeft, const Offset(0, 1)),
        (Offset(width, 0), radius.topRight, const Offset(-1, 0)),
        (Offset(width, height), radius.bottomRight, const Offset(0, -1)),
        (Offset(0, height), radius.bottomLeft, const Offset(1, 0)),
      ])
        (place, back * fit(x), Offset(back.dy, -back.dx) * fit(y)),
    ];
    final starts = [0.0, 0.0, 0.0, 0.0], ends = [1.0, 1.0, 1.0, 1.0];
    for (int i = 0; i < 4; i++) {
      final next = (i + 1) % 4;
      final (place, a, b) = corners[i];
      final (nextPlace, c, d) = corners[next];
      final side = (nextPlace - place).distance;
      if (b.distance + c.distance <= side) continue;
      double root(double value) => pow(value, 1 / 3).toDouble();
      // Where the next curve is as far along the side as the end of this one.
      double startOf(double end) =>
          (1 - root((side - b.distance * end * end * end) / c.distance))
              .clamp(0.0, 1.0);
      double low = root((side - c.distance) / b.distance), high = 1;
      for (int k = 0; k < 30; k++) {
        final end = (low + high) / 2;
        // How far both curves are away from the side.
        final own = a.distance * pow(1 - end, 3);
        final other = d.distance * pow(startOf(end), 3);
        own > other ? low = end : high = end;
      }
      ends[i] = high;
      starts[next] = startOf(high);
    }
    final builder = OutlineBuilder();
    for (int i = 0; i < 4; i++) {
      Offset control(int corner, double t1, double t2, double t3) {
        final (place, a, b) = corners[corner];
        return place +
            a * ((1 - t1) * (1 - t2) * (1 - t3)) +
            b * (t1 * t2 * t3);
      }

      final s = starts[i], e = ends[i], next = (i + 1) % 4;
      final end = control(i, e, e, e);
      builder
        ..add(
            control(i, s, s, s), control(i, s, s, e), control(i, s, e, e), end)
        ..add(end, null, null,
            control(next, starts[next], starts[next], starts[next]));
    }
    return builder.build();
  }

  static Outline _box(Rect rect, BorderRadius radius,
      [CornerStyle style = CornerStyle.rounded]) {
    final shape = RectangleShapeBorder(
        borderRadius: radius, cornerStyles: RectangleCornerStyles.all(style));
    return _follow(shape.generateOuterDynamicPath(Offset.zero & rect.size))
        .transform(1, 1, rect.left, rect.top);
  }

  static RoundedRectangleShapeBorder _sides(BorderSide top, BorderSide right,
          BorderSide bottom, BorderSide left) =>
      RoundedRectangleShapeBorder(
        borderSides: RectangleBorderSides.only(
            top: top, right: right, bottom: bottom, left: left),
      );

  /// What each segment of a [RoundedRectangleShapeBorder] is filled with.
  static List<BorderFill?> _fillsOf(RectangleBorderSides sides) {
    BorderFill? fill(BorderSide side) =>
        side.style == BorderStyle.none || side.width <= 0
            ? null
            : (side.color, side is DynamicBorderSide ? side.gradient : null);
    final top = fill(sides.top), right = fill(sides.right);
    final bottom = fill(sides.bottom), left = fill(sides.left);
    return [
      // Two sides share the corner between them, unless one of them isn't drawn.
      for (final (side, next) in [
        (top, right),
        (right, bottom),
        (bottom, left),
        (left, top),
      ]) ...[side ?? next, next ?? side, next],
    ];
  }

  final Outline outer;

  /// The other contours of the shape, and whether they are holes in it.
  final List<(Outline, bool)> others;

  /// The border that is drawn along [outer].
  final DynamicBorderSide side;

  /// The segment, and the position in it, from which on a border is measured if
  /// only a part of it is drawn.
  final (int, double) start;

  /// The edges of a border that is not as wide everywhere. The outer one is null
  /// if it is the same as [outer]. They have as many segments as that.
  final Outline? outerEdge, innerEdge;

  /// What is between each segment of both edges, if anything.
  final List<BorderFill?>? fills;

  /// Shapes that have to draw their border themselves, because it is not known
  /// what it looks like, and how visible each of these borders is.
  final List<(ShapeBorder, double)> ownBorders;

  ShapeOutline scale(double x, double y) => ShapeOutline(
        outer.transform(x, y, 0, 0),
        others: [
          for (final (outline, isHole) in others)
            (outline.transform(x, y, 0, 0), isHole),
        ],
        side: side,
        start: start,
        outerEdge: outerEdge?.transform(x, y, 0, 0),
        innerEdge: innerEdge?.transform(x, y, 0, 0),
        fills: fills,
        ownBorders: ownBorders,
      );

  /// The same without the nodes that can't be seen, and which segments are left.
  ///
  /// If a shape was already simplified in another size, the same segments are
  /// [left] whenever possible.
  (ShapeOutline, List<int>) simplified([List<int>? left]) {
    final fills = this.fills;
    final (segment, position) = start;
    final outlines = [outer, outerEdge, innerEdge].nonNulls.toList();
    var (joined, segments) = left == null
        ? (outlines, const <int>[])
        : simplify(outlines, (segment) => !left.contains(segment),
            tolerance: 0.5);
    if (left == null || !listEquals(left, segments)) {
      (joined, segments) = simplify(outlines,
          (segment) => fills == null || fills[segment] == fills[segment - 1]);
    }
    final outline = ShapeOutline(
      joined.first,
      others: [
        // Those that have almost vanished would become more and more.
        for (final other in others)
          if (other.$1.nodeBounds.longestSide > 2) other,
      ],
      side: side,
      start:
          Ruler(joined.first).locate(Ruler(outer).shareAt(segment, position)),
      outerEdge: outerEdge == null ? null : joined[1],
      innerEdge: innerEdge == null ? null : joined.last,
      fills: fills == null
          ? null
          : [for (final segment in segments) fills[segment]],
      ownBorders: ownBorders,
    );
    return (outline, segments);
  }

  /// The same with a border that has two edges, to turn into another one that
  /// does. They only differ from what is drawn otherwise by less than a pixel.
  ShapeOutline withEdges() {
    if (innerEdge != null || side.style == BorderStyle.none || !side.isWhole) {
      return this;
    }
    return ShapeOutline(
      outer,
      others: others,
      outerEdge:
          side.strokeOutset != 0 ? outer.moveSides(side.strokeOutset) : null,
      innerEdge: outer.moveSides(-side.strokeInset),
      fills: List.filled(outer.length, (side.color, side.gradient)),
      ownBorders: ownBorders,
    );
  }

  /// The whole shape, moved by an [offset].
  Path toPath(Offset offset) => _pathOf(outer, offset);

  /// What the border leaves free of the shape, moved by an [offset].
  Path toInnerPath(Offset offset) => _pathOf(_inner, offset);

  late final Outline _inner = () {
    if (innerEdge case final edge?) return edge;
    final hasInset =
        side.style != BorderStyle.none && side.isWhole && side.strokeInset != 0;
    return hasInset ? outer.toMove().moveSides(-side.strokeInset) : outer;
  }();

  Path _pathOf(Outline outer, Offset offset) {
    final path = outer.toPath(offset);
    for (final (outline, isHole) in others) {
      // Only what runs the other way around becomes a hole.
      final isAgainst = outline.signedArea * outer.signedArea < 0;
      path.addPath(
          (isAgainst == isHole ? outline : outline.reversed).toPath(offset),
          Offset.zero);
    }
    return path;
  }

  /// Draws the border, if there is one.
  void paintBorder(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style != BorderStyle.none && side.color.a > 0) {
      _paintStroke(canvas, rect, textDirection);
    }
    if (innerEdge case final innerEdge?) {
      _paintFills(canvas, rect, textDirection, innerEdge, fills!);
    }
    for (final (shape, opacity) in ownBorders) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
      shape.paint(canvas, rect, textDirection: textDirection);
      canvas.restore();
    }
  }

  void _paintStroke(Canvas canvas, Rect rect, TextDirection? textDirection) {
    final paint = Paint()
      ..color = side.color
      ..shader = side.gradient?.createShader(rect, textDirection: textDirection)
      ..strokeWidth = side.width
      ..strokeCap = side.strokeCap
      ..strokeJoin = side.strokeJoin;
    if (_ring case (final outer, final inner)?) {
      return inner.isEmpty
          ? canvas.drawRRect(outer.shift(rect.topLeft), paint)
          : canvas.drawDRRect(
              outer.shift(rect.topLeft), inner.shift(rect.topLeft), paint);
    }
    paint.style = PaintingStyle.stroke;
    if (_middle case final middle?) {
      // Next to a tip or a notch, an end can get to the other side of it.
      final hasClip = !side.isWhole && side.strokeAlign.abs() >= 1;
      if (hasClip) {
        final whole = outer.toPath(rect.topLeft);
        canvas
          ..save()
          ..clipPath(side.strokeAlign > 0 ? _outsideOf(whole) : whole);
      }
      canvas.drawPath(_pathAlong(middle, rect.topLeft), paint);
      if (hasClip) canvas.restore();
    } else if (_line case final line?) {
      _paintHalves(canvas, rect, line, paint);
    }
  }

  /// The part of the outline that the border is drawn along, if there is any.
  late final Outline? _line = () {
    if (side.isWhole) return outer;
    final begin = side.beginFraction.clamp(0.0, 1.0);
    final end = side.endFraction.clamp(0.0, 1.0);
    if (begin == end) return null;
    final ruler = Ruler(outer);
    final (segment, position) = start;
    final from =
        ruler.shareAt(segment, position) + side.shiftFraction + min(begin, end);
    final to = from + (end - begin).abs();
    return outer.part(ruler.locate(from % 1), ruler.locate(to % 1));
  }();

  Path _pathAlong(Outline line, Offset offset) =>
      side.isWhole ? line.toPath(offset) : line.toOpenPath(offset);

  /// What the middle of the border follows, or null if a stroke along it would
  /// not have the right edges.
  late final Outline? _middle = () {
    final line = _line, align = side.strokeAlign;
    // Without a width, this is a line that is as thin as possible.
    if (line == null || align == 0 || side.width == 0) return line;
    final isFarAway = align.abs() > 1;
    if (!isFarAway && align.abs() == 1 && side.isWhole) return null;
    final mover = SideMover(line.toMove(), side.width * align / 2,
        whole: side.isWhole ? null : outer);
    final middle = mover.move();
    // If the inside of such a part was cut off, some of it would still show up on
    // the other side of a tip.
    if (isFarAway || align > 0 && !side.isWhole) return middle;
    final isExact = mover.isExact && side.strokeJoin == StrokeJoin.miter;
    return isExact ? middle : null;
  }();

  /// Draws what is inside and what is outside of the outline on its own, each of
  /// them by cutting off the other half of a stroke.
  ///
  /// That way, a border ends exactly at the outline if it is on one side of it,
  /// even where that has small corners or sharp tips.
  void _paintHalves(Canvas canvas, Rect rect, Outline outline, Paint paint) {
    final whole = outer.toPath(rect.topLeft);
    final line = _pathAlong(outline, rect.topLeft);
    final inside = 2 * side.strokeInset, outside = 2 * side.strokeOutset;
    // Such a stroke is too wide for its ends, so they are drawn on their own.
    final ends = side.isWhole || side.strokeCap == StrokeCap.butt
        ? null
        : _endsOf(outline, rect.topLeft);
    paint.strokeCap = StrokeCap.butt;
    void draw(double width) =>
        canvas.drawPath(line, paint..strokeWidth = width);
    void drawEnds() {
      if (ends == null) return;
      canvas.drawPath(ends, paint..style = PaintingStyle.fill);
      paint.style = PaintingStyle.stroke;
    }

    final hasBoth = inside > 0 && outside > 0;
    final hasLayer = hasBoth || ends != null;
    if (hasLayer) {
      // Nothing of a border must be seen twice where its parts overlap.
      canvas.saveLayer(_areaAround(whole), Paint());
      paint.blendMode = BlendMode.src;
    }
    // The background would shine through where both sides meet.
    if (hasBoth) draw(min(2, min(inside, outside)));
    void drawIn(Path clip, double width) {
      canvas
        ..save()
        ..clipPath(clip);
      draw(width);
      if (!hasBoth) drawEnds();
      canvas.restore();
    }

    if (inside > 0) drawIn(whole, inside);
    if (outside > 0) drawIn(_outsideOf(whole), outside);
    if (hasBoth) drawEnds();
    if (hasLayer) canvas.restore();
  }

  /// Where the border can be. The corners of a stroke can be four times as far
  /// away as its edge.
  Rect _areaAround(Path whole) =>
      whole.getBounds().inflate(4 * max(0, side.strokeOutset) + side.width);

  Path _outsideOf(Path whole) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(_areaAround(whole))
    ..addPath(whole, Offset.zero);

  /// Both edges of the border if they are rounded boxes, which are the fastest to
  /// draw.
  (RRect, RRect)? get _ring {
    final rrect = outer.rrect;
    if (rrect == null || !side.isWhole || side.width == 0) return null;
    for (final Radius(:x, :y) in [
      rrect.tlRadius, rrect.trRadius, rrect.brRadius, rrect.blRadius, //
    ]) {
      // Otherwise, the corners of the edges would not be round.
      if ((x - y).abs() > 0.01) return null;
      // The outside of a sharp corner depends on the join of the lines.
      if (x < 0.01 && side.strokeOutset > 0) return null;
    }
    return (rrect.inflate(side.strokeOutset), rrect.deflate(side.strokeInset));
  }

  /// What the border has at both ends of a [line].
  Path _endsOf(Outline line, Offset offset) {
    final ends = Path();
    final radius = side.width / 2;
    for (final (node, step) in [(0, 1), (line.length - 1, -1)]) {
      final way = line.directionAround(node, step);
      final outside = Offset(way.dy, -way.dx) * (outer.signedArea < 0 ? -1 : 1);
      final center = offset +
          line.pointAt(node, 0) +
          outside * (radius * side.strokeAlign);
      if (side.strokeCap == StrokeCap.round) {
        ends.addOval(Rect.fromCircle(center: center, radius: radius));
      } else {
        final a = (way + outside) * radius, b = (way - outside) * radius;
        ends.addPolygon([center + a, center + b, center - a, center - b], true);
      }
    }
    return ends;
  }

  void _paintFills(Canvas canvas, Rect rect, TextDirection? textDirection,
      Outline inner, List<BorderFill?> fills) {
    final outer = outerEdge ?? this.outer;
    void draw(Path path, BorderFill fill) {
      final (color, gradient) = fill;
      if (color.a == 0) return;
      canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..shader =
                gradient?.createShader(rect, textDirection: textDirection));
    }

    final n = outer.length;
    int first = 0;
    while (first < n && fills[first] == fills[(first - 1) % n]) {
      first++;
    }
    if (first == n) {
      final fill = fills.firstOrNull;
      if (fill == null) return;
      final ring = outer.toPath(rect.topLeft)
        ..addPath(inner.toPath(rect.topLeft), Offset.zero)
        ..fillType = PathFillType.evenOdd;
      return draw(ring, fill);
    }
    // One piece for all segments next to each other that look the same.
    for (int from = first; from < first + n;) {
      int to = from + 1;
      while (fills[to % n] == fills[from % n]) {
        to++;
      }
      final fill = fills[from % n];
      if (fill != null) {
        final path = Path();
        final pen = OutlinePen(path, rect.topLeft)..moveTo(outer, from % n);
        for (int i = from; i < to; i++) {
          pen.follow(outer, i % n);
        }
        pen.lineToEndOf(inner, (to - 1) % n);
        for (int i = to - 1; i >= from; i--) {
          pen.followBack(inner, i % n);
        }
        draw(path..close(), fill);
      }
      from = to;
    }
  }
}

/// Whether two shapes have the same nodes, so that each of them can become the
/// one with the same number.
bool haveSameNodes(ShapeBorder a, ShapeBorder b) {
  final x = relativeOf(a), y = relativeOf(b);
  return x != null &&
      y != null &&
      (x.isSameMorphGeometry(y) || y.isSameMorphGeometry(x));
}

/// A shape of this package that has the same nodes as [shape], if there is one.
MorphableShapeBorder? relativeOf(ShapeBorder shape) => switch (shape) {
      FrozenShape(:final relative) => relative,
      MorphShapeBorder(:final begin, :final end) =>
        haveSameNodes(begin, end) ? relativeOf(begin) : null,
      MorphableShapeBorder() => shape,
      BoxBorder() ||
      LinearBorder() ||
      RoundedRectangleBorder() ||
      StadiumBorder() ||
      BeveledRectangleBorder() ||
      CircleBorder() when isKnownShape(shape) =>
        const RectangleShapeBorder(),
      _ => null,
    };
