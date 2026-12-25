import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';
import 'package:morphable_shape/src/morph/frozen_shape.dart';
import 'package:morphable_shape/src/morph/morph_outlines.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/shape_outline.dart';

import 'outline_utils.dart';
import 'preset_shapes.dart';
import 'test_utils.dart';

/// Shapes that are not from this package.
Map<String, ShapeBorder> flutterShapes() => {
      'RoundedRectangleBorder': RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: red, width: 3)),
      'RoundedRectangleBorder.directional': const RoundedRectangleBorder(
          borderRadius:
              BorderRadiusDirectional.only(topStart: Radius.circular(40))),
      'StadiumBorder': const StadiumBorder(side: BorderSide(width: 2)),
      'CircleBorder': const CircleBorder(),
      'OvalBorder': const OvalBorder(),
      'BeveledRectangleBorder': BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: blue, width: 2)),
      'ContinuousRectangleBorder':
          ContinuousRectangleBorder(borderRadius: BorderRadius.circular(40)),
      'StarBorder': const StarBorder(points: 6),
      'LinearBorder': LinearBorder.bottom(side: const BorderSide(width: 2)),
      'Border': Border.all(color: green, width: 4),
      'Border.different': const Border(
          top: BorderSide(color: red, width: 6),
          left: BorderSide(color: blue, width: 2)),
      'BorderDirectional':
          const BorderDirectional(start: BorderSide(color: red, width: 6)),
      'two borders': const CircleBorder(side: BorderSide(width: 2)) +
          const CircleBorder(side: BorderSide(color: red, width: 2)),
      'unknown': UnknownShape(_hexagon,
          paint: (canvas, rect) => canvas.drawPath(
              _hexagon(rect), Paint()..style = PaintingStyle.stroke)),
    };

Path _hexagon(Rect rect) => Path()
  ..addPolygon([
    for (final (x, y) in const [
      (0.25, 0.0), (0.75, 0.0), (1.0, 0.5), //
      (0.75, 1.0), (0.25, 1.0), (0.0, 0.5),
    ])
      Offset(rect.left + x * rect.width, rect.top + y * rect.height),
  ], true);

/// A shape that is smaller if it has a border.
class _InsetShape extends MorphableShapeBorder {
  const _InsetShape({super.side});

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    final box = rect.deflate(side.width);
    return DynamicPath(size: rect.size, nodes: [
      for (final corner in [
        box.topLeft,
        box.topRight,
        box.bottomRight,
        box.bottomLeft
      ])
        DynamicNode(position: corner),
    ]);
  }

  @override
  _InsetShape copyWith({BorderSide? side}) =>
      _InsetShape(side: side ?? this.side);

  @override
  Map<String, dynamic> toJson() => {};

  @override
  bool operator ==(Object other) => other is _InsetShape && other.side == side;

  @override
  int get hashCode => side.hashCode;
}

/// Not from this package either, and it can be changed after it was drawn.
// ignore: must_be_immutable
class _ChangingShape extends UnknownShape {
  _ChangingShape(this.id) : super(_hexagon);

  int id;

  @override
  bool operator ==(Object other) => other is _ChangingShape && other.id == id;

  @override
  int get hashCode => id;
}

void main() {
  const size = Size(200, 120);
  const star = StarShapeBorder(corners: 5);
  const circle = CircleShapeBorder(side: solidBorder);
  const box = RectangleShapeBorder(side: gradientBorder);
  const bubble = BubbleShapeBorder();

  /// How far two shapes are from each other, in pixels.
  double difference(ShapeBorder a, ShapeBorder b, [Size size = size]) =>
      distanceBetween(outlineOf(a, size), outlineOf(b, size), perCurve: 16);

  group('MorphShapeBorder.lerp', () {
    test('returns the shapes themselves at the ends', () {
      expect(MorphShapeBorder.lerp(star, circle, 0), same(star));
      expect(MorphShapeBorder.lerp(star, circle, 1), same(circle));
      expect(MorphShapeBorder.lerp(star, star, 0.4), same(star));
      expect(MorphShapeBorder.lerp(star, circle, 0.4),
          const MorphShapeBorder(begin: star, end: circle, t: 0.4));
    });

    test('has a value', () {
      const morph = MorphShapeBorder(begin: star, end: circle, t: 0.4);
      expect(morph, MorphShapeBorder.lerp(star, circle, 0.4));
      expect(morph.hashCode, MorphShapeBorder.lerp(star, circle, 0.4).hashCode);
      expect(morph,
          isNot(const MorphShapeBorder(begin: star, end: circle, t: 0.5)));
      expect(
          morph, isNot(const MorphShapeBorder(begin: star, end: box, t: 0.4)));
      expect('$morph', contains('0.4'));
    });

    test('can turn around', () {
      final halfway = MorphShapeBorder.lerp(star, circle, 0.6);
      expect(MorphShapeBorder.lerp(halfway, star, 0), same(halfway));
      expect(MorphShapeBorder.lerp(halfway, star, 1), star);
      final back = MorphShapeBorder.lerp(halfway, star, 0.5);
      expect(back, isA<MorphShapeBorder>());
      expect((back as MorphShapeBorder).begin, star);
      expect(back.end, circle);
      expect(back.t, closeTo(0.3, 1e-9));
      final on = MorphShapeBorder.lerp(halfway, circle, 0.5);
      expect((on as MorphShapeBorder).t, closeTo(0.8, 1e-9));
      // Widgets that animate the other way around do this.
      final to = MorphShapeBorder.lerp(circle, halfway, 0.5);
      expect((to as MorphShapeBorder).t, closeTo(0.8, 1e-9));
      // Between two moments of the same morph.
      final between = MorphShapeBorder.lerp(
          halfway, MorphShapeBorder.lerp(circle, star, 0.8), 0.5);
      expect((between as MorphShapeBorder).t, closeTo(0.4, 1e-9));
      final forth = MorphShapeBorder.lerp(
          halfway, MorphShapeBorder.lerp(star, circle, 0.2), 0.5);
      expect((forth as MorphShapeBorder).t, closeTo(0.4, 1e-9));
      expect(forth.begin, star);
    });

    test('does not mix up morphs that share only one shape', () {
      const first = MorphShapeBorder(begin: star, end: circle, t: 0.4);
      for (final second in const [
        MorphShapeBorder(begin: circle, end: box, t: 0.3),
        MorphShapeBorder(begin: box, end: star, t: 0.3),
        MorphShapeBorder(begin: star, end: box, t: 0.3),
        MorphShapeBorder(begin: box, end: circle, t: 0.3),
      ]) {
        final between = MorphShapeBorder.lerp(first, second, 0.5);
        expect((between as MorphShapeBorder).begin, first);
        expect(between.end, second);
        expect(between.t, 0.5);
        for (final (t, shape) in [(1e-4, first), (1 - 1e-4, second)]) {
          expect(
              difference(MorphShapeBorder.lerp(first, second, t), shape, size),
              lessThan(0.1));
        }
      }
    });

    test('goes on from where another morph was interrupted', () {
      for (final next in [box, bubble, ...flutterShapes().values]) {
        final halfway = MorphShapeBorder.lerp(star, circle, 0.4);
        expect(difference(MorphShapeBorder.lerp(halfway, next, 1e-6), halfway),
            lessThan(0.3),
            reason: '$next');
        expect(difference(MorphShapeBorder.lerp(halfway, next, 1 - 1e-6), next),
            lessThan(0.3),
            reason: '$next');
      }
    });

    int depthOf(ShapeBorder shape) => shape is MorphShapeBorder
        ? 1 + max(depthOf(shape.begin), depthOf(shape.end))
        : 0;

    test('keeps going when it is interrupted all the time', () {
      final targets = [box, circle, bubble, ...sampleShapes().values];
      ShapeBorder shape = star;
      int nodes = 0;
      for (int i = 0; i < 300; i++) {
        final target = targets[i % targets.length];
        final next = MorphShapeBorder.lerp(shape, target, 0.3);
        // A widget draws a shape before it is interrupted again.
        paintShape(shape, Offset.zero & size);
        if (i % 10 == 0) {
          final start = MorphShapeBorder.lerp(shape, target, 1e-6);
          expect(difference(start, shape), lessThan(0.5), reason: '$i');
        }
        expect(depthOf(next), lessThanOrEqualTo(5));
        nodes = max(nodes, outlineOf(next, size).length);
        shape = next;
      }
      // It doesn't get more and more nodes, and still arrives.
      expect(nodes, lessThan(500));
      expect(MorphShapeBorder.lerp(shape, circle, 1), circle);
    });

    test('forgets shapes that nobody has seen', () {
      ShapeBorder shape = star;
      final all = <ShapeBorder>{};
      for (int i = 0; i < 100; i++) {
        shape =
            MorphShapeBorder.lerp(shape, PolygonShapeBorder(sides: 3 + i), 0.3);
      }
      void visit(ShapeBorder shape) {
        all.add(shape);
        if (shape is MorphShapeBorder) {
          visit(shape.begin);
          visit(shape.end);
        }
      }

      visit(shape);
      expect(all.length, lessThan(14));
      expect(depthOf(shape), lessThanOrEqualTo(5));
      paintShape(shape, Offset.zero & size);
    });

    test('can have another border', () {
      const own = BorderSide(width: 9, color: green, strokeAlign: 1);
      final halfway = MorphShapeBorder.lerp(star, circle, 0.4);
      final shape = (halfway as MorphShapeBorder).copyWith(side: own);
      expect(shape.side, own);
      expect(shape, isNot(halfway));
      expect(shape, halfway.copyWith(side: own));
      expect(shape.hashCode, halfway.copyWith(side: own).hashCode);
      expect(halfway.copyWith(), same(halfway));
      expect(shape.dimensions, EdgeInsets.zero);
      expect(difference(shape, halfway), 0);
      expect(shapeOutlineOf(shape, size).side,
          DynamicBorderSide.fromBorderSide(own));

      // It stays when the morph goes on, and becomes the one of the end.
      final on = MorphShapeBorder.lerp(shape, circle, 0.25) as MorphShapeBorder;
      expect(on.t, closeTo(0.55, 1e-9));
      expect(on.side, DynamicBorderSide.lerp(own, solidBorder, 0.25));
      final back = MorphShapeBorder.lerp(star, shape, 0.25) as MorphShapeBorder;
      expect(back.t, closeTo(0.1, 1e-9));
      expect(back.side, DynamicBorderSide.lerp(BorderSide.none, own, 0.25));
      expect(MorphShapeBorder.lerp(shape, circle, 1), circle);
      // The same with a morph that doesn't have one.
      final both = MorphShapeBorder.lerp(
          shape, MorphShapeBorder.lerp(star, circle, 0.8), 0.5);
      expect((both as MorphShapeBorder).t, closeTo(0.6, 1e-9));
      expect(
          both.side,
          DynamicBorderSide.lerp(own,
              DynamicBorderSide.lerp(BorderSide.none, solidBorder, 0.8), 0.5));

      // It is also there if it is interrupted by another shape.
      final next = MorphShapeBorder.lerp(shape, box, 0.5) as MorphShapeBorder;
      expect(next.side, DynamicBorderSide.lerp(own, gradientBorder, 0.5));
      expect(shapeOutlineOf(next, size).side, next.side);
      expect(FrozenShape.of(shape), isNot(FrozenShape.of(halfway)));
      expect((FrozenShape.of(shape) as FrozenShape).side, own);
    });

    test('replaces four borders and those that nobody else can draw', () {
      const own = BorderSide(width: 9, color: green);
      final shapes = {...sampleShapes(), ...flutterShapes()};
      for (final name in [
        'RoundedRectangle.borders', 'Border.different', //
        'two borders', 'unknown',
      ]) {
        final halfway =
            MorphShapeBorder.lerp(shapes[name]!, star, 0.4) as MorphShapeBorder;
        final before = shapeOutlineOf(halfway, size);
        expect(before.innerEdge != null || before.ownBorders.isNotEmpty, isTrue,
            reason: name);
        final after = shapeOutlineOf(halfway.copyWith(side: own), size);
        expect(after.innerEdge, isNull);
        expect(after.outerEdge, isNull);
        expect(after.fills, isNull);
        expect(after.ownBorders, isEmpty);
        expect(after.side, DynamicBorderSide.fromBorderSide(own));
      }
    });

    test('does not turn a border into lines that a shape draws on its own', () {
      const own = BorderSide(width: 9, color: green);
      double tOf(ShapeBorder shape) => (shape as MorphShapeBorder).t;
      final halfway = MorphShapeBorder.lerp(star, circle, 0.4);
      final frozen = FrozenShape.of(halfway as MorphShapeBorder);
      final morph = MorphShapeBorder.lerp(frozen, box, 0.5) as MorphShapeBorder;
      // This border can turn into the one of the box.
      expect(tOf(MorphShapeBorder.lerp(morph.copyWith(side: own), box, 0.5)),
          0.75);
      for (final lines in [
        const LinearBorder(),
        FrozenShape.of(MorphShapeBorder.lerp(const LinearBorder(), circle, 0.4)
            as MorphShapeBorder),
      ]) {
        final other = MorphShapeBorder.lerp(lines, box, 0.5);
        expect(tOf(MorphShapeBorder.lerp(other, box, 0.5)), 0.75);
        final around = (other as MorphShapeBorder).copyWith(side: own);
        final next = MorphShapeBorder.lerp(around, lines, 0.5);
        expect((next as MorphShapeBorder).begin, around);
        // Both have one.
        final on = (MorphShapeBorder.lerp(lines, box, 0.7) as MorphShapeBorder)
            .copyWith(side: solidBorder);
        expect(tOf(MorphShapeBorder.lerp(around, on, 0.5)), closeTo(0.6, 1e-9));
      }
    });

    test('has a side between the two borders', () {
      BorderSide sideOf(ShapeBorder shape) =>
          MorphShapeBorder(begin: shape, end: box, t: 0).side;
      const side = BorderSide(width: 4, color: red);
      final expected = DynamicBorderSide.fromBorderSide(side);
      expect(sideOf(const CircleShapeBorder(side: side)), expected);
      expect(sideOf(const StadiumBorder(side: side)), expected);
      expect(sideOf(Border.fromBorderSide(side)), expected);
      // There is no single side that looks like these.
      expect(sideOf(const Border(top: side)).style, BorderStyle.none);
      expect(sideOf(const LinearBorder(side: side)).style, BorderStyle.solid);
    });

    test('has the size of the border on the way as its dimensions', () {
      const thin = CircleShapeBorder(side: BorderSide(width: 2));
      const thick = StarShapeBorder(side: BorderSide(width: 10));
      final shape = MorphShapeBorder.lerp(thin, thick, 0.25);
      expect(shape.dimensions, const EdgeInsets.all(4));
      expect(MorphShapeBorder.lerp(thick, box, 0.5).dimensions,
          const EdgeInsets.all(6.5));
      // In a curve that overshoots.
      expect(
          MorphShapeBorder.lerp(thick, const CircleShapeBorder(), 1.2)
              .dimensions,
          EdgeInsets.zero);
    });

    test('has an inner path without the border', () {
      const rect = Rect.fromLTWH(0, 0, 200, 120);
      const plain = RectangleShapeBorder(side: BorderSide(width: 10));
      const sides = RoundedRectangleShapeBorder(
          borderSides: RectangleBorderSides.all(BorderSide(width: 20)));
      for (final (a, b, width) in const [
        (plain, RectangleShapeBorder(side: BorderSide(width: 20)), 15.0),
        (plain, sides, 15.0),
        (sides, RectangleShapeBorder(), 10.0),
      ]) {
        final morph = MorphShapeBorder.lerp(a, b, 0.5);
        expect(morph.getInnerPath(rect).getBounds(),
            rectCloseTo(rect.deflate(width), epsilon: 0.1),
            reason: '$morph');
      }
    });

    test('can overshoot', () {
      for (final (a, b) in [(star, circle), (box, bubble)]) {
        final outline = outlineOf(b, size);
        for (final t in const [-0.1, 1.1]) {
          final shape = MorphShapeBorder.lerp(a, b, t);
          expect(shape, isA<MorphShapeBorder>());
          paintShape(shape, Offset.zero & size);
          expect(shape.dimensions.isNonNegative, isTrue);
          for (final point in pointsOf(outlineOf(shape, size))) {
            expect((Offset.zero & size).inflate(30).contains(point), isTrue);
          }
        }
        expect(
            distanceBetween(
                outlineOf(MorphShapeBorder.lerp(a, b, 1.1), size), outline),
            greaterThan(1));
      }
    });
  });

  group('FrozenShape', () {
    test('looks like the morph it was made of', () {
      final morph =
          MorphShapeBorder.lerp(star, circle, 0.4) as MorphShapeBorder;
      final frozen = FrozenShape.of(morph);
      expect(FrozenShape.of(morph), same(frozen));
      expect(frozen.dimensions, morph.dimensions);
      expect(frozen.scale(2), same(frozen));
      const rect = Rect.fromLTWH(5, 6, 200, 120);
      expect(frozen.getOuterPath(rect).getBounds(),
          rectCloseTo(morph.getOuterPath(rect).getBounds(), epsilon: 0.1));
      expect(frozen.getInnerPath(rect).getBounds(),
          rectCloseTo(morph.getInnerPath(rect).getBounds(), epsilon: 0.1));
      paintShape(frozen, rect);
      for (int i = 0; i < 10; i++) {
        expect(difference(frozen, morph, Size(200.0 + i, 120)), lessThan(0.1));
      }
    });

    test('is stretched when the morph was replaced as well', () {
      final morph =
          MorphShapeBorder.lerp(star, circle, 0.4) as MorphShapeBorder;
      final frozen = FrozenShape.of(morph);
      outlineOf(frozen, size);
      outlineOf(frozen, const Size(220, 140));
      final next = MorphShapeBorder.lerp(frozen, box, 0.5) as MorphShapeBorder;
      expect(FrozenShape.of(next), isA<FrozenShape>());
      // The last one is stretched from the size that is most like it.
      for (final size in const [size, Size(220, 140), Size(222, 144)]) {
        expect(difference(frozen, morph, size), lessThan(0.2));
      }
      final tall = MorphShapeBorder.lerp(bubble, circle, 0.4);
      final frozenTall = FrozenShape.of(tall as MorphShapeBorder);
      for (final size in const [Size(300, 40), Size(40, 300), Size(200, 200)]) {
        outlineOf(frozenTall, size);
      }
      FrozenShape.of(
          MorphShapeBorder.lerp(frozenTall, box, 0.5) as MorphShapeBorder);
      expect(difference(frozenTall, tall, const Size(42, 298)), lessThan(1));
      expect(difference(frozenTall, tall, const Size(298, 42)), lessThan(1));
      final bounds = morph.getOuterPath(Offset.zero & size).getBounds();
      expect(
          frozen.getOuterPath(const Rect.fromLTWH(0, 0, 20, 12)).getBounds(),
          rectCloseTo(
              Rect.fromLTRB(bounds.left / 10, bounds.top / 10,
                  bounds.right / 10, bounds.bottom / 10),
              epsilon: 0.1));
    });

    test('is not noticed, no matter how often a shape is tapped', () {
      final random = Random(5);
      final shapes = {...sampleShapes(), ...flutterShapes()}.values.toList();
      for (int story = 0; story < 60; story++) {
        const size = Size(160, 100);
        ShapeBorder shape = shapes[random.nextInt(shapes.length)];
        for (int tap = 0; tap < 7; tap++) {
          final target = shapes[random.nextInt(shapes.length)];
          final next = MorphShapeBorder.lerp(shape, target, 1e-6);
          expect(difference(next, shape, size), lessThan(0.3),
              reason: 'tap $tap of $story: $next');
          shape = MorphShapeBorder.lerp(
              shape, target, 0.1 + 0.8 * random.nextDouble());
        }
      }
    });

    test('has the same nodes in every size', () {
      final random = Random(6);
      final shapes = sampleShapes().values.toList();
      for (int story = 0; story < 40; story++) {
        ShapeBorder shape = shapes[random.nextInt(shapes.length)];
        for (int i = 0; i < 4; i++) {
          final target = shapes[random.nextInt(shapes.length)];
          shape = MorphShapeBorder.lerp(shape, target, 0.5);
        }
        final frozen = FrozenShape.of(shape as MorphShapeBorder);
        final length = outlineOf(frozen, size).length;
        for (int i = 1; i <= 12; i++) {
          final larger = Size(size.width + 4 * i, size.height - 2 * i);
          final morph = outlineOf(shape, larger).length;
          // Unless this has other nodes itself.
          if (morph != outlineOf(shape, size).length) break;
          expect(outlineOf(frozen, larger).length, length,
              reason: '$shape in $larger');
        }
      }
    });

    test('has fewer nodes, but the same border', () {
      final shapes = sampleShapes();
      for (final (a, b) in [
        ('RoundedRectangle.borders', 'Star.rounded'),
        ('Triangle.custom', 'Polygon.cutout'),
        ('Bubble.left', 'RoundedRectangle.circular100'),
      ]) {
        ShapeBorder shape = shapes[a]!;
        for (final target in [shapes[b]!, circle, shapes[a]!, box]) {
          shape = MorphShapeBorder.lerp(shape, target, 0.4);
        }
        final outline = ShapeOutline.of(shape, size, null);
        final (simple, _) = outline.simplified();
        expect(simple.outer.length, lessThan(outline.outer.length));
        expect(distanceBetween(simple.outer, outline.outer), lessThan(0.1));
        expect(simple.side, outline.side);
        final inner = simple.innerEdge;
        expect(inner == null, outline.innerEdge == null);
        if (inner != null) {
          expect(inner.length, simple.outer.length);
          expect(simple.fills, hasLength(inner.length));
          expect(simple.fills!.toSet(), outline.fills!.toSet());
          expect(distanceBetween(inner, outline.innerEdge!), lessThan(0.1));
        }
        Offset startOf(ShapeOutline shape) =>
            shape.outer.pointAt(shape.start.$1, shape.start.$2);
        expect((startOf(simple) - startOf(outline)).distance, lessThan(0.5));
      }
    });
  });

  group('resizing', () {
    /// How far a [morph] moves at most from one frame to the next, while its box
    /// changes from 100 x 100 to 300 x 60. As a share of the box in percent, to
    /// see only how the shape itself changes.
    double largestStep(ShapeBorder morph) {
      double worst = 0;
      Outline? last;
      for (int k = 0; k <= 50; k++) {
        final size = Size(100 + 4.0 * k, 100 - 0.8 * k);
        final outline = outlineOf(morph, size)
            .transform(100 / size.width, 100 / size.height, 0, 0);
        if (last != null) {
          worst = max(worst, distanceBetween(outline, last, perCurve: 4));
        }
        last = outline;
      }
      return worst;
    }

    test('does not make a morph jump', () {
      final presets = presetShapes(const Size(100, 100)).values.toList();
      for (int i = 0; i < presets.length; i++) {
        final morph = MorphShapeBorder.lerp(
            presets[i], presets[(i * 7 + 11) % presets.length], 0.5);
        expect(largestStep(morph), lessThan(4), reason: '$morph');
      }
    });

    test('does not make a shape of Flutter jump either', () {
      Path wave(Rect rect) => Path()
        ..moveTo(rect.left, rect.top)
        ..lineTo(rect.right, rect.top)
        ..lineTo(rect.right, rect.bottom)
        ..cubicTo(
            rect.left + rect.width * 0.7,
            rect.bottom - rect.height * 0.9,
            rect.left + rect.width * 0.3,
            rect.bottom,
            rect.left,
            rect.center.dy)
        ..close();
      for (final shape in [
        ...flutterShapes().values,
        const StarBorder(
            points: 7, pointRounding: 0.4, valleyRounding: 0.3, rotation: 20),
        const StarBorder.polygon(sides: 5, pointRounding: 0.5),
        const UnknownShape(ticketPath),
        UnknownShape(wave),
      ]) {
        for (final target in const [
          star,
          bubble,
          ArrowShapeBorder(),
          TriangleShapeBorder(),
        ]) {
          final morph = MorphShapeBorder(begin: shape, end: target, t: 0.5);
          expect(largestStep(morph), lessThan(4), reason: '$morph');
        }
      }
    });

    test('does not make a morph jump when two corners meet', () {
      const radius = Radius.circular(40);
      for (final begin in const [
        RoundedRectangleBorder(borderRadius: BorderRadius.all(radius)),
        ContinuousRectangleBorder(borderRadius: BorderRadius.all(radius)),
        RectangleShapeBorder(
            borderRadius: BorderRadius.all(Radius.circular(40))),
      ]) {
        for (final end in const [
          star,
          bubble,
          ArrowShapeBorder(),
          TriangleShapeBorder(),
        ]) {
          final morph = MorphShapeBorder(begin: begin, end: end, t: 0.2);
          Outline? last;
          // The left and the right side have no length any more from 80 on.
          for (double height = 90; height > 70; height -= 0.5) {
            final outline = outlineOf(morph, Size(200, height));
            if (last != null) {
              expect(distanceBetween(outline, last), lessThan(1),
                  reason: '$morph at $height');
            }
            last = outline;
          }
        }
      }
    });

    test('keeps the shadow of a morph symmetric', () {
      const radius = BorderRadius.all(Radius.circular(24));
      for (final begin in const <ShapeBorder>[
        RoundedRectangleBorder(borderRadius: radius),
        ContinuousRectangleBorder(borderRadius: radius),
        StarBorder(points: 8, innerRadiusRatio: 0.7, pointRounding: 0.4),
        StarBorder.polygon(sides: 6, pointRounding: 0.3),
        UnknownShape(ticketPath),
      ]) {
        for (final end in const [star, bubble, CircleShapeBorder()]) {
          final morph = MorphShapeBorder(begin: begin, end: end, t: 0.5);
          // The shadow is drawn in the size of the shape and its spread.
          for (final spread in const [0.0, 8.0, 0.0]) {
            final width = size.width + 2 * spread;
            final outline =
                outlineOf(morph, Size(width, size.height + 2 * spread));
            final mirrored = outline.transform(-1, 1, width, 0);
            // Its arrow is not in the middle.
            if (end != bubble) {
              expect(distanceBetween(outline, mirrored), lessThan(1),
                  reason: '$morph with $spread');
            }
          }
        }
      }
    });

    test('works in sizes without an area', () {
      for (final shape in [
        ...sampleShapes().values,
        ...flutterShapes().values,
      ]) {
        final morph = MorphShapeBorder(begin: shape, end: star, t: 0.5);
        for (final rect in const [
          Rect.zero,
          Rect.fromLTWH(3, 4, 100, 0),
          Rect.fromLTWH(3, 4, 0, 100),
          Rect.fromLTWH(3, 4, 0.01, 0.01),
        ]) {
          final path =
              morph.getOuterPath(rect, textDirection: TextDirection.ltr);
          expect(path.getBounds().isFinite, isTrue);
          expect(rect.inflate(0.5).contains(path.getBounds().topLeft), isTrue,
              reason: '$shape in $rect: ${path.getBounds()}');
        }
      }
    });
  });

  group('what is kept for the next frames', () {
    setUp(MorphOutlines.clearCache);
    tearDown(MorphOutlines.clearCache);

    void draw(int i, double t) => MorphShapeBorder(
          begin: PolygonShapeBorder(sides: 3, cornerRadius: i / 10),
          end: const PolygonShapeBorder(sides: 4),
          t: t,
        ).getOuterPath(Offset.zero & size);

    test('is everything on the screen', () {
      for (final t in const [0.2, 0.4, 0.6]) {
        for (int i = 0; i < 200; i++) {
          draw(i, t);
        }
        expect(MorphOutlines.cacheLength, 200);
      }
      // The next morphs run one after the other.
      for (int i = 200; i < 260; i++) {
        for (int frame = 1; frame < 100; frame++) {
          draw(i, frame / 100);
        }
      }
      expect(MorphOutlines.cacheLength, lessThanOrEqualTo(64));
    });

    test('is shared by everything that is at the same place', () {
      // A constant would keep its outline from another test.
      final morph =
          MorphShapeBorder.lerp(star, circle, 0.4) as MorphShapeBorder;
      final outline = outlineOf(morph, size);
      // Another widget, and a border that is drawn on its own.
      expect(outlineOf(MorphShapeBorder.lerp(star, circle, 0.4), size),
          same(outline));
      expect(
          outlineOf(morph.copyWith(side: gradientBorder), size), same(outline));
      expect(outlineOf(MorphShapeBorder.lerp(star, circle, 0.41), size),
          isNot(same(outline)));
      expect(outlineOf(MorphShapeBorder.lerp(star, circle, 0.4), size / 2),
          isNot(same(outline)));
    });

    test('is the outline of a shape that only gets another border', () {
      const side = DynamicBorderSide(color: Color(0xFF00AA00), width: 3);
      ShapeOutline withSide(ShapeBorder shape, BorderSide side) =>
          shapeOutlineOf(
              MorphShapeBorder(begin: shape, end: shape, t: 0)
                  .copyWith(side: side),
              size);
      for (final MapEntry(key: name, value: shape) in {
        ...sampleShapes(),
        'box': box,
        'StarBorder': const StarBorder(),
        'unknown': UnknownShape(_hexagon),
      }.entries) {
        final ShapeOutline(outer: own, :others) = shapeOutlineOf(shape, size);
        final around = withSide(shape, side);
        if (shape is! UnknownShape) expect(around.outer, same(own));
        expect(distanceBetween(around.outer, own), 0, reason: name);
        expect(around.others, hasLength(others.length), reason: name);
        expect(around.side, side, reason: name);
        // This one doesn't start at the first node.
        final part = withSide(shape, side.copyWith(shiftFraction: 0.25));
        expect(distanceBetween(part.outer, own), 0, reason: name);
        expect(part.side.shiftFraction, 0.25, reason: name);
      }
      // Nobody else knows what this one looks like with a border.
      final inset = withSide(const _InsetShape(), side);
      expect(inset.outer.nodeBounds, (Offset.zero & size).deflate(3));
      expect(inset.side, side);
    });

    test('is used on the way back as well', () {
      const star = StarShapeBorder();
      Path pathOf(ShapeBorder begin, ShapeBorder end, double t) =>
          MorphShapeBorder(begin: begin, end: end, t: t)
              .getOuterPath(Offset.zero & size);
      final forth = pathOf(star, box, 0.3);
      expect(MorphOutlines.cacheLength, 1);
      final back = pathOf(box, star, 0.7);
      expect(MorphOutlines.cacheLength, 1);
      expect(back.getBounds(), forth.getBounds());
      // Only one of the two shapes is the same.
      pathOf(box, const CircleShapeBorder(), 0.7);
      expect(MorphOutlines.cacheLength, 2);
    });

    test('is used in the size that is the nearest', () {
      final samples = sampleShapes();
      // Always a new one, because each of them keeps its outline as well.
      Outline halfwayIn(Size size) => outlineOf(
          MorphShapeBorder(
              begin: samples['Trapezoid.left']!,
              end: samples['Triangle.custom']!,
              t: 0.5),
          size);
      const small = Size(100, 80),
          middle = Size(120, 80),
          large = Size(170, 80);
      Outline after(List<Size> sizes) {
        MorphOutlines.clearCache();
        sizes.forEach(halfwayIn);
        return halfwayIn(middle);
      }

      final near = after([small]), far = after([large]);
      expect(distanceBetween(near, far), greaterThan(1));
      expect(distanceBetween(after([small, large]), near), lessThan(0.01));
      expect(distanceBetween(after([large, small]), near), lessThan(0.01));
    });

    group('is not mixed up with that of other widgets', () {
      /// The outline of each box in each frame, if all of them move together.
      List<List<Outline>> filmsOf(
          List<(ShapeBorder, ShapeBorder, Size, Size)> boxes) {
        MorphOutlines.clearCache();
        final films = [for (final _ in boxes) <Outline>[]];
        for (int frame = 1; frame < 20; frame++) {
          final t = frame / 20;
          for (final (i, (begin, end, from, to)) in boxes.indexed) {
            films[i].add(outlineOf(
                MorphShapeBorder(begin: begin, end: end, t: t),
                Size.lerp(from, to, t)!));
          }
        }
        return films;
      }

      void expectLikeAlone(List<(ShapeBorder, ShapeBorder, Size, Size)> boxes) {
        for (final (i, film) in filmsOf(boxes).indexed) {
          final alone = filmsOf([boxes[i]]).single;
          for (final (frame, outline) in film.indexed) {
            expect(distanceBetween(outline, alone[frame]), lessThan(0.01),
                reason: 'box $i, frame $frame');
          }
        }
      }

      test('that are resized in other ways', () {
        expectLikeAlone([
          for (final (from, to) in const [
            (Size(80, 110), Size(190, 210)),
            (Size(20, 50), Size(120, 110)),
            (Size(40, 200), Size(200, 150)),
          ])
            (
              const StarBorder(),
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              from,
              to
            ),
        ]);
      });

      test('that go the other way', () {
        const small = Size(82, 48), large = Size(294, 48);
        const a = TrapezoidShapeBorder(), b = StadiumBorder();
        expectLikeAlone(const [(a, b, small, large), (b, a, large, small)]);
      });

      test('that have the same constants, and almost the same size', () {
        final samples = sampleShapes();
        final a = samples['Trapezoid.left']!, b = samples['Triangle.custom']!;
        expectLikeAlone([
          (a, b, const Size(100, 80), const Size(130, 80)),
          (a, b, const Size(170, 80), const Size(131, 80)),
        ]);
      });
    });

    test('is each outline, as long as its shape is there', () {
      const star = StarShapeBorder();
      final morph = MorphShapeBorder(begin: star, end: box, t: 0.5);
      for (final shape in [star, morph, const StadiumBorder()]) {
        final outline = shapeOutlineOf(shape, size);
        final shadow = shapeOutlineOf(shape, size + const Offset(8, 8));
        expect(shadow, isNot(same(outline)));
        expect(shapeOutlineOf(shape, size), same(outline));
        expect(ShapeOutline.of(shape, size, TextDirection.rtl),
            isNot(same(outline)));
        for (int i = 0; i < 4; i++) {
          shapeOutlineOf(shape, Size(10.0 + i, 10));
        }
        expect(shapeOutlineOf(shape, size), isNot(same(outline)));
      }
    });

    test('is not more and more', () {
      for (int i = 0; i < 600; i++) {
        draw(i, 0.5);
      }
      expect(MorphOutlines.cacheLength, 512);
    });

    test('is forgotten even if a shape was changed', () {
      final shape = _ChangingShape(0);
      MorphShapeBorder(begin: shape, end: box, t: 0.5)
          .getOuterPath(Offset.zero & size);
      for (int i = 0; i < 63; i++) {
        for (int k = 0; k < 20; k++) {
          draw(i, 0.5);
        }
      }
      expect(MorphOutlines.cacheLength, 64);
      // It is the next one to be forgotten, but it can't be found any more.
      shape.id = 1;
      draw(63, 0.5);
      expect(MorphOutlines.cacheLength, lessThanOrEqualTo(64));
    });

    test('is nothing that a hot reload can change', () {
      double width = 40;
      final shape = UnknownShape(
          (rect) => Path()..addRect(rect.topLeft & Size(width, rect.height)));
      double widthOf(ShapeBorder shape) =>
          shape.getOuterPath(Offset.zero & size).getBounds().width;
      for (width in const [40, 90]) {
        for (final t in const [1e-6, 1 - 1e-6]) {
          final morph = t < 0.5
              ? MorphShapeBorder(begin: shape, end: box, t: t)
              : MorphShapeBorder(begin: box, end: shape, t: t);
          expect(widthOf(morph), closeTo(width, 0.1));
        }
      }
    });
  });

  group('a shape with several contours', () {
    /// A box with round holes. The first one has something in the middle.
    ShapeBorder withHoles(int count, double radius) => UnknownShape((rect) {
          final path = Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(rect);
          for (int i = 1; i <= count; i++) {
            final center = Offset(
                rect.left + rect.width * i / (count + 1), rect.center.dy);
            path.addOval(Rect.fromCircle(center: center, radius: radius));
            if (i > 1) continue;
            path.addOval(Rect.fromCircle(center: center, radius: radius / 2));
          }
          return path;
        });
    Path at(ShapeBorder begin, ShapeBorder end, double t) =>
        MorphShapeBorder(begin: begin, end: end, t: t)
            .getOuterPath(Offset.zero & size);

    test('shrinks those that the other one does not have', () {
      final begin = withHoles(1, 30);
      for (final end in const [star, StadiumBorder()]) {
        for (final (t, radius) in const [(0.01, 29.7), (0.5, 15.0), (0.9, 3)]) {
          for (final path in [at(end, begin, 1 - t), at(begin, end, t)]) {
            Offset right(double x) => size.center(Offset(x, 0));
            expect(path.contains(right(radius + 1)), isTrue, reason: '$t');
            expect(path.contains(right(radius * 0.8)), isFalse, reason: '$t');
            expect(path.contains(right(radius * 0.4)), isTrue, reason: '$t');
          }
        }
        expect(at(begin, end, 1.1).computeMetrics(), hasLength(1));
      }
    });

    test('does not make them larger in a curve that overshoots', () {
      final there = at(withHoles(1, 30), star, -0.2);
      final back = at(star, withHoles(1, 30), 1.2);
      for (final path in [there, back]) {
        expect(path.contains(size.center(const Offset(26, 0))), isFalse);
        expect(path.contains(size.center(const Offset(31, 0))), isTrue);
      }
    });

    test('turns them into each other if there are as many', () {
      final path = at(withHoles(2, 30), withHoles(2, 10), 0.5);
      expect(path.computeMetrics(), hasLength(4));
      for (final x in [size.width / 3, size.width * 2 / 3]) {
        expect(path.contains(Offset(x + 18, 60)), isFalse);
        expect(path.contains(Offset(x + 22, 60)), isTrue);
      }
    });

    test('keeps parts next to each other', () {
      // The tail of this bubble is a contour that runs the other way around.
      final bubble = UnknownShape((rect) => Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTRB(rect.left, rect.top, rect.right, rect.bottom - 20),
            const Radius.circular(20)))
        ..moveTo(rect.center.dx - 10, rect.bottom - 20)
        ..relativeLineTo(10, 20)
        ..relativeLineTo(20, -20)
        ..close());
      expect(at(bubble, star, 0.001).contains(const Offset(101, 115)), isTrue);
      final halfway = at(bubble, const RectangleShapeBorder(), 0.5);
      expect(halfway.getBounds().bottom, closeTo(115, 1));
    });

    test('fits into a box that is smaller than a pixel', () {
      final ring = UnknownShape((rect) => Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(rect)
        ..addOval(rect.deflate(rect.width / 4)));
      const rect = Rect.fromLTWH(5, 5, 0.5, 0.5);
      final path =
          MorphShapeBorder(begin: ring, end: star, t: 0.01).getOuterPath(rect);
      expect(path.computeMetrics(), hasLength(2));
      expect(path.getBounds(), rectCloseTo(rect, epsilon: 0.02));
    });

    test('keeps them if it is interrupted, until they are gone', () {
      ShapeBorder shape = withHoles(1, 30);
      final counts = <int>[];
      for (int i = 0; i < 12; i++) {
        shape = MorphShapeBorder.lerp(shape, i.isEven ? star : box, 0.4);
        counts.add(
            shape.getOuterPath(Offset.zero & size).computeMetrics().length);
      }
      expect(counts.first, 3);
      expect(counts.last, 1);
    });
  });

  group('shapes of Flutter', () {
    for (final MapEntry(key: name, value: shape) in flutterShapes().entries) {
      test('$name morphs to and from the shapes of this package', () {
        const rect = Rect.fromLTWH(10, 20, 200, 120);
        for (final direction in TextDirection.values) {
          Rect bounds(ShapeBorder shape) =>
              shape.getOuterPath(rect, textDirection: direction).getBounds();
          for (final t in const [0.001, 0.4, 0.999]) {
            final to = ShapeBorder.lerp(shape, star, t)!;
            final from = ShapeBorder.lerp(star, shape, t)!;
            for (final (morph, near) in [
              (to, t < 0.5 ? shape : star),
              (from, t < 0.5 ? star : shape),
            ]) {
              expect(bounds(morph).isFinite, isTrue);
              if (t != 0.4) {
                expect(bounds(morph), rectCloseTo(bounds(near), epsilon: 0.6));
              }
              morph.getInnerPath(rect, textDirection: direction);
              paintShape(morph, rect, textDirection: direction);
            }
          }
        }
      });
    }

    test('can morph into each other', () {
      const a = StadiumBorder(), b = StarBorder();
      final shape = MorphShapeBorder.lerp(a, b, 0.5) as MorphShapeBorder;
      expect(shape.begin, a);
      expect(difference(MorphShapeBorder.lerp(a, b, 1e-6), a), lessThan(0.3));
      expect(
          difference(MorphShapeBorder.lerp(a, b, 1 - 1e-6), b), lessThan(0.3));
    });

    test('that need a text direction get the one of the morph', () {
      const begin = RoundedRectangleBorder(
          borderRadius:
              BorderRadiusDirectional.only(topStart: Radius.circular(40)));
      final morph = MorphShapeBorder.lerp(begin, box, 0.5) as MorphShapeBorder;
      for (final (direction, corner, other) in const [
        (TextDirection.ltr, Offset(3, 3), Offset(197, 3)),
        (TextDirection.rtl, Offset(197, 3), Offset(3, 3)),
      ]) {
        final path = morph
            .generateOuterDynamicPath(Offset.zero & size,
                textDirection: direction)
            .getPath(size);
        expect(path.contains(corner), isFalse);
        expect(path.contains(other), isTrue);
      }
    });

    test('are sharp without a radius', () {
      final box = outlineOf(const RectangleShapeBorder(), size);
      for (final shape in const [
        RoundedRectangleBorder(),
        ContinuousRectangleBorder(),
        BeveledRectangleBorder(),
      ]) {
        expect(distanceBetween(outlineOf(shape, size), box), lessThan(1e-9),
            reason: '$shape');
      }
    });

    test('that are boxes keep their corners', () {
      // Each corner has to stay in its quarter of the box.
      const begin = BeveledRectangleBorder(
          borderRadius: BorderRadius.only(topLeft: Radius.circular(60)));
      const end = RectangleShapeBorder(
          borderRadius: BorderRadius.only(bottomRight: Radius.circular(60)));
      final outline = outlineOf(
          MorphShapeBorder.lerp(begin, end, 0.5), const Size(200, 200));
      expect(outline.length, 12);
      final path = outline.toPath();
      expect(path.contains(const Offset(10, 10)), isFalse);
      expect(path.contains(const Offset(196, 196)), isFalse);
      expect(path.contains(const Offset(196, 4)), isTrue);
      expect(path.contains(const Offset(4, 196)), isTrue);
    });
  });

  group('Flutter animates', () {
    Widget at(ShapeBorder shape, {Size size = size}) => Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 600),
            width: size.width,
            height: size.height,
            decoration: ShapeDecoration(color: blue, shape: shape),
          ),
        );
    ShapeBorder shown(WidgetTester tester) =>
        ((tester.renderObject<RenderDecoratedBox>(find.byType(DecoratedBox)))
                .decoration as ShapeDecoration)
            .shape;

    testWidgets('an AnimatedContainer without jumps, also when interrupted',
        (tester) async {
      await tester.pumpWidget(at(star));
      ShapeBorder last = shown(tester);
      int moved = 0;
      Future<void> run(int frames) async {
        for (int i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final now = shown(tester);
          final change = difference(now, last);
          expect(change, lessThan(6));
          if (change > 0.01) moved++;
          last = now;
        }
      }

      await tester.pumpWidget(at(circle));
      await run(20);
      await tester.pumpWidget(at(const StadiumBorder()));
      await run(20);
      await tester.pumpWidget(at(circle));
      await run(20);
      await tester.pumpWidget(at(star));
      await run(45);
      expect(shown(tester), star);
      expect(moved, greaterThan(80));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the size at the same time', (tester) async {
      await tester.pumpWidget(at(star));
      await tester.pumpWidget(at(circle, size: const Size(90, 200)));
      for (int i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      expect(shown(tester), circle);
    });

    testWidgets('AnimatedDecoratedShadowedShape with the shapes of Flutter',
        (tester) async {
      Widget at(ShapeBorder shape) => Center(
            child: AnimatedDecoratedShadowedShape(
              duration: const Duration(milliseconds: 100),
              shape: shape,
              shadows: const [ShapeShadow(blurRadius: 4)],
              child: const SizedBox(width: 100, height: 60),
            ),
          );
      ShapeBorder? shape() => tester
          .widget<DecoratedShadowedShape>(find.byType(DecoratedShadowedShape))
          .shape;
      await tester.pumpWidget(at(const BeveledRectangleBorder()));
      await tester.pumpWidget(at(const StarBorder()));
      await tester.pump(const Duration(milliseconds: 50));
      expect(shape(), isA<MorphShapeBorder>());
      await tester.pumpWidget(at(star));
      await tester.pump(const Duration(milliseconds: 50));
      expect(shape(), isA<MorphShapeBorder>());
      await tester.pumpAndSettle();
      expect(shape(), star);
      // Flutter already knows how to do this.
      await tester.pumpWidget(at(const StadiumBorder()));
      await tester.pumpAndSettle();
      await tester.pumpWidget(at(const CircleBorder()));
      await tester.pump(const Duration(milliseconds: 50));
      expect(shape(), isNot(isA<MorphShapeBorder>()));
    });
  });
}
