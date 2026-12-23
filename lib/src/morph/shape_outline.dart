import 'dart:math';

import 'package:dimension/dimension.dart';
import 'package:flutter/foundation.dart' show kDebugMode, listEquals;
import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morph/frozen_shape.dart';
import 'package:morphable_shape/src/morph/known_shapes.dart';
import 'package:morphable_shape/src/morph/morph_outlines.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/ruler.dart';
import 'package:morphable_shape/src/morph/simplify.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/shape_borders/morph.dart';
import 'package:morphable_shape/src/shape_borders/path.dart';
import 'package:morphable_shape/src/shape_borders/rectangle.dart';
import 'package:morphable_shape/src/shape_borders/rounded_rectangle.dart';
import 'package:morphable_shape/src/ui_data_classes/corner_style.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_border_radius.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_border_side.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_rectangle_styles.dart';

/// What a part of a border is filled with.
typedef BorderFill = (Color, Gradient?);

/// How a shape looks in one size, with its top left corner at the origin.
///
/// All shapes are drawn with this, also while they turn into each other.
class ShapeOutline {
  const ShapeOutline(
    this.outer, {
    this.others = const [],
    this.side = DynamicBorderSide.none,
    this.strokeAlign = BorderSide.strokeAlignCenter,
    this.start,
    this.edge,
    this.inner,
    this.fills,
    this.ownBorders = const [],
  });

  /// The outline of any [shape], also of those that are not from this package.
  ///
  /// A frame needs it several times: to clip, for the border and for shadows. So
  /// it is kept for as long as there is a [shape] that has it.
  factory ShapeOutline.of(
      ShapeBorder shape, Size size, TextDirection? textDirection) {
    // The nodes of a path can be moved, and a hot reload can change other shapes.
    if (shape is PathShapeBorder || kDebugMode && !isKnownShape(shape)) {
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
      case MorphShapeBorder(:final begin, :final end, :final t):
        return MorphOutlines.of(begin, end, t, size, textDirection);
      case FrozenShape():
        return shape.outlineOf(size, textDirection);
      case FilledBorderShapeBorder():
        final outer = _follow(shape.generateOuterDynamicPath(rect));
        final sides = shape.segmentSides();
        if (sides.nonNulls.isEmpty) return ShapeOutline(outer);
        final inner = _follow(shape.generateInnerDynamicPath(rect));
        assert(outer.length == inner.length && outer.length == sides.length);
        return ShapeOutline(outer, inner: inner, fills: [
          for (final side in sides)
            side == null ? null : (side.color, side.gradient),
        ]);
      case OutlinedShapeBorder():
        final side = shape.border;
        final isWhole = side.begin == null && side.end == null;
        return ShapeOutline(_follow(shape.generateOuterDynamicPath(rect)),
            side: side, start: isWhole ? null : (0, 0));
      case MorphableShapeBorder():
        return ShapeOutline(
          _follow(shape.generateOuterDynamicPath(rect)),
          ownBorders: [(shape, 1)],
        );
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
          side: _dynamicSide(top),
          strokeAlign: top.strokeAlign,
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
          edge: _beveledBox(box.inflate(side.strokeOutset))
              .moveSides(side.width / 2),
          inner: min(hole.width, hole.height) > side.width
              ? _beveledBox(hole).moveSides(-side.width / 2)
              : outer.shrink(0),
          fills: List.filled(outer.length, (side.color, null)),
        );
      case OutlinedBorder(:final side) when shape is! LinearBorder:
        return ShapeOutline(
          _flutterOutline(shape, rect, textDirection),
          side: _dynamicSide(side),
          // This one doesn't use the alignment.
          strokeAlign:
              shape is ContinuousRectangleBorder ? 0 : side.strokeAlign,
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
      default:
        final path = shape.getOuterPath(rect, textDirection: textDirection);
        return Outline.allFromPath(path).first;
    }
  }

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
    DynamicRadius corner(Radius radius) =>
        DynamicRadius.elliptical(Length(radius.x), Length(radius.y));
    final shape = RectangleShapeBorder(
      borderRadius: DynamicBorderRadius.only(
        topLeft: corner(radius.topLeft),
        topRight: corner(radius.topRight),
        bottomLeft: corner(radius.bottomLeft),
        bottomRight: corner(radius.bottomRight),
      ),
      cornerStyles: RectangleCornerStyles.all(style),
    );
    return _follow(shape.generateOuterDynamicPath(Offset.zero & rect.size))
        .transform(1, 1, rect.left, rect.top);
  }

  static RoundedRectangleShapeBorder _sides(BorderSide top, BorderSide right,
          BorderSide bottom, BorderSide left) =>
      RoundedRectangleShapeBorder(
        borderSides: RectangleBorderSides.only(
          top: _dynamicSide(top),
          right: _dynamicSide(right),
          bottom: _dynamicSide(bottom),
          left: _dynamicSide(left),
        ),
      );

  static DynamicBorderSide _dynamicSide(BorderSide side) =>
      side.style == BorderStyle.none
          ? DynamicBorderSide.none
          : DynamicBorderSide(color: side.color, width: side.width);

  final Outline outer;

  /// The other contours of the shape, and whether they are holes in it.
  final List<(Outline, bool)> others;

  /// The border that is drawn along [outer].
  final DynamicBorderSide side;

  /// Where this border is, see [BorderSide.strokeAlign].
  final double strokeAlign;

  /// The segment, and the position in it, at which the border starts if only a
  /// part of it is drawn.
  final (int, double)? start;

  /// The edges of a border that is not as wide everywhere. The outer [edge] is
  /// null if it is the same as [outer]. They have as many segments as that.
  final Outline? edge, inner;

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
        strokeAlign: strokeAlign,
        start: start,
        edge: edge?.transform(x, y, 0, 0),
        inner: inner?.transform(x, y, 0, 0),
        fills: fills,
        ownBorders: ownBorders,
      );

  /// The same without the nodes that can't be seen, and which segments are left.
  ///
  /// If a shape was already simplified in another size, the same segments are
  /// [left] whenever possible.
  (ShapeOutline, List<int>) simplified([List<int>? left]) {
    final fills = this.fills, start = this.start;
    final outlines = [outer, edge, inner].nonNulls.toList();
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
      strokeAlign: strokeAlign,
      start: start == null
          ? null
          : Ruler(joined.first)
              .locate(Ruler(outer).shareAt(start.$1, start.$2)),
      edge: edge == null ? null : joined[1],
      inner: inner == null ? null : joined.last,
      fills: fills == null
          ? null
          : [for (final segment in segments) fills[segment]],
      ownBorders: ownBorders,
    );
    return (outline, segments);
  }

  /// The whole shape, moved by an [offset].
  Path toPath(Offset offset) {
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
    if (inner != null && fills != null) {
      _paintFills(canvas, rect, textDirection, inner!, fills!);
    }
    for (final (shape, opacity) in ownBorders) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
      shape.paint(canvas, rect, textDirection: textDirection);
      canvas.restore();
    }
  }

  void _paintStroke(Canvas canvas, Rect rect, TextDirection? textDirection) {
    final (segment, position) = start ?? (0, 0.0);
    final path = outer.startingAt(segment, position).toPath(rect.topLeft);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = side.color
      ..shader = side.gradient?.createShader(rect, textDirection: textDirection)
      ..strokeCap = side.strokeCap
      ..strokeJoin = side.strokeJoin;
    void draw(double width) => OutlinedShapeBorder.drawBorderPath(
        canvas, rect, paint..strokeWidth = width, path, side);

    // A stroke is as wide on both sides of the path. If it shouldn't be, each
    // side is drawn on its own.
    final inside = side.width * (1 - strokeAlign);
    final outside = side.width * (1 + strokeAlign);
    if (inside == outside) return draw(side.width);
    // The corners of a stroke can be four times as far away as its edge.
    final area = path.getBounds().inflate(outside * 2);
    final hasBoth = inside > 0 && outside > 0;
    if (hasBoth) {
      // The background would shine through where they meet, so a thin stroke
      // covers this. All of them together look like one.
      canvas.saveLayer(area, Paint());
      paint.blendMode = BlendMode.src;
      draw(min(2, min(inside, outside)));
    }
    if (inside > 0) {
      canvas
        ..save()
        ..clipPath(path);
      draw(inside);
      canvas.restore();
    }
    if (outside > 0) {
      canvas
        ..save()
        ..clipPath(Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(area)
          ..addPath(path, Offset.zero));
      draw(outside);
      canvas.restore();
    }
    if (hasBoth) canvas.restore();
  }

  void _paintFills(Canvas canvas, Rect rect, TextDirection? textDirection,
      Outline inner, List<BorderFill?> fills) {
    final outer = edge ?? this.outer;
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
      while (to < first + n && fills[to % n] == fills[from % n]) {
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
