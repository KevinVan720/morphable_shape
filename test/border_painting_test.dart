import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/ruler.dart';
import 'package:morphable_shape/src/utils/lerp_gradient.dart';

import 'outline_utils.dart';
import 'preset_shapes.dart';
import 'test_utils.dart';

/// The border of a shape on a transparent background.
class Picture {
  Picture(this._width, this._bytes);

  static const double padding = 10;

  static Future<Picture> of(ShapeBorder shape, Size size) async {
    final recorder = ui.PictureRecorder();
    shape.paint(Canvas(recorder), const Offset(padding, padding) & size,
        textDirection: TextDirection.ltr);
    final width = (size.width + 2 * padding).ceil();
    final height = (size.height + 2 * padding).ceil();
    final image = await recorder.endRecording().toImage(width, height);
    final bytes =
        await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    image.dispose();
    return Picture(width, bytes!);
  }

  final int _width;
  final ByteData _bytes;

  /// The color of the pixel at a [place] inside of the shape.
  Color at(Offset place) {
    final x = (place.dx + padding).floor(), y = (place.dy + padding).floor();
    final value = _bytes.getUint32((y * _width + x) * 4);
    return Color(((value & 0xFF) << 24) | (value >> 8));
  }

  /// The sum of all changes, as a number of pixels.
  double differenceTo(Picture other) {
    double sum = 0;
    for (int i = 0; i < _bytes.lengthInBytes; i += 4) {
      int most = 0;
      for (int k = 0; k < 4; k++) {
        // Straight colors don't mean much where there is not much of them.
        final a =
            _bytes.getUint8(i + k) * (k == 3 ? 255 : _bytes.getUint8(i + 3));
        final b = other._bytes.getUint8(i + k) *
            (k == 3 ? 255 : other._bytes.getUint8(i + 3));
        most = max(most, (a - b).abs());
      }
      sum += most / 255 / 255;
    }
    return sum;
  }
}

/// Measures how far something is away from a part of an outline.
class _Distances {
  _Distances(Outline outline, double begin, double end) {
    final ruler = Ruler(outline);
    final count = (ruler.length * (end - begin) * 2).round();
    final isWhole = end - begin == 1;
    final out = outline.signedArea < 0 ? -1 : 1;
    for (int i = 0; i <= count; i++) {
      final (segment, t) =
          ruler.locate((begin + (end - begin) * i / count) % 1);
      final way = outline.directionAt(segment, t);
      _points.add(outline.pointAt(segment, t));
      _outside.add(Offset(way.dy, -way.dx) * out.toDouble());
      _isEnd.add(isWhole ? i == 0 || i == count : i < 3 || i > count - 3);
    }
    for (int i = 1; i <= count; i++) {
      final a = _outside[i - 1], b = _outside[i];
      if (a.dx * b.dx + a.dy * b.dy > 0.98) continue;
      for (int k = max(0, i - 2); k <= min(count, i + 1); k++) {
        _isEnd[k] = true;
      }
    }
  }

  final List<Offset> _points = [], _outside = [];

  /// What is next to a corner or an end of the part.
  final List<bool> _isEnd = [];

  /// The distance to a [place], negative on the inside. It is null if a corner or
  /// an end is the closest point, as a border can have different ones.
  double? to(Offset place) {
    double shortest = double.infinity;
    int closest = 0;
    for (int i = 0; i < _points.length; i++) {
      final dx = place.dx - _points[i].dx, dy = place.dy - _points[i].dy;
      final distance = dx * dx + dy * dy;
      if (distance < shortest) {
        shortest = distance;
        closest = i;
      }
    }
    if (_isEnd[closest]) return null;
    final way = place - _points[closest], outside = _outside[closest];
    final isOutside = way.dx * outside.dx + way.dy * outside.dy > 0;
    return isOutside ? sqrt(shortest) : -sqrt(shortest);
  }
}

void main() {
  const size = Size(120, 80);
  const nothing = Color(0x00000000);
  const half = Color(0x80FF0000);

  Future<Picture> draw(ShapeBorder shape) => Picture.of(shape, size);

  group('a morph starts with the border it had before', () {
    const thick = BorderSide(color: Color(0xFF7700AA), width: 6);
    final shapes = <String, ShapeBorder>{
      'inside': RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20), side: thick),
      'outside': RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: thick.copyWith(strokeAlign: BorderSide.strokeAlignOutside)),
      'mostly outside': RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: thick.copyWith(strokeAlign: 0.5)),
      'translucent': StadiumBorder(side: thick.copyWith(color: half)),
      'circle': const CircleBorder(side: thick),
      'beveled': BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(25), side: thick),
      'beveled as much as possible': BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(200),
          side: thick.copyWith(strokeAlign: 0.5)),
      'a beveled box without a hole': BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(5),
          side: thick.copyWith(width: 30, color: half)),
      'continuous': ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(30), side: thick),
      'box': Border.fromBorderSide(thick),
      'four sides': const Border(
          top: BorderSide(color: red, width: 3),
          right: BorderSide(color: green, width: 6),
          bottom: BorderSide(color: blue, width: 9)),
      'start': const BorderDirectional(start: thick),
      'linear': LinearBorder.bottom(side: thick, size: 0.5),
      'unknown': UnknownShape(ticketPath,
          paint: (canvas, rect) => canvas.drawPath(
              ticketPath(rect.deflate(4)),
              Paint()
                ..color = red
                ..style = PaintingStyle.stroke
                ..strokeWidth = 5)),
      'based on a shape of Flutter': const _DashedBox(),
      'of an app': const _DashedShape(),
      'two': const CircleBorder(side: thick) +
          const CircleBorder(side: BorderSide(color: red, width: 4)),
      for (final name in [
        'Rectangle.rounded', 'Polygon.cutout', 'Star.rounded', //
        'RoundedRectangle.borders', 'Triangle.custom', 'Circle.border',
      ])
        name: sampleShapes()[name]!,
    };
    const others = [
      CircleShapeBorder(side: gradientBorder),
      StarShapeBorder(),
      RoundedRectangleShapeBorder(
          borderSides: RectangleBorderSides.only(top: solidBorder)),
    ];

    for (final MapEntry(key: name, value: shape) in shapes.entries) {
      test(name, () async {
        final still = await draw(shape);
        for (final other in others) {
          for (final morph in [
            MorphShapeBorder(begin: shape, end: other, t: 1e-4),
            MorphShapeBorder(begin: other, end: shape, t: 1 - 1e-4),
          ]) {
            // Only edges that are a little bit smoother or harder. A border that
            // moves by a pixel would be 400.
            expect((await draw(morph)).differenceTo(still), lessThan(80),
                reason: '$morph');
          }
        }
      });
    }

    test('that was replaced by another one', () async {
      const own = BorderSide(color: blue, width: 5);
      for (final MapEntry(key: name, value: shape) in shapes.entries) {
        for (final lines in [
          shape,
          MorphShapeBorder(begin: shape, end: others.first, t: 0.4),
        ]) {
          final around =
              MorphShapeBorder(begin: shape, end: others.first, t: 0.4)
                  .copyWith(side: own);
          for (final (from, to) in [(around, lines), (lines, around)]) {
            for (final (still, t) in [(from, 1e-4), (to, 1 - 1e-4)]) {
              final next = MorphShapeBorder.lerp(from, to, t);
              expect((await draw(next)).differenceTo(await draw(still)),
                  lessThan(100),
                  reason: '$name: $next');
            }
          }
        }
      }
    });

    test('that was interrupted', () async {
      for (final shape in shapes.values) {
        for (final other in others) {
          final halfway = MorphShapeBorder(begin: shape, end: other, t: 0.4);
          final still = await draw(halfway);
          final next = MorphShapeBorder(
              begin: halfway, end: shapes['Triangle.custom']!, t: 1e-4);
          expect((await draw(next)).differenceTo(still), lessThan(100),
              reason: '$next');
        }
      }
    });
  });

  group('a stroke', () {
    /// A box whose stroke is somewhere between inside and outside.
    ShapeBorder morph(Color color, double t, {Gradient? gradient}) =>
        MorphShapeBorder(
          begin:
              RoundedRectangleBorder(side: BorderSide(color: color, width: 10)),
          end: RectangleShapeBorder(
              side: DynamicBorderSide(
                  color: color,
                  width: 10,
                  gradient: gradient,
                  strokeAlign: BorderSide.strokeAlignCenter)),
          t: t,
        );

    test('moves from the inside to the outline', () async {
      for (final color in const [red, half]) {
        final picture = await draw(morph(color, 0.5));
        // It covers 7.5 pixels inside and 2.5 pixels outside.
        for (double x = -9.5; x < 20; x++) {
          expect(
              picture.at(Offset(x, 40)),
              x == -2.5 || x == 7.5
                  ? anything
                  : looksLike(x > -2.5 && x < 7.5 ? color : nothing),
              reason: '$x');
        }
      }
    });

    test('is also drawn if it is very thin', () async {
      for (final align in const [-1.0, -0.5, 0.0, 0.5, 1.0]) {
        final picture = await draw(MorphShapeBorder(
          begin: RoundedRectangleBorder(
              side: BorderSide(color: red, width: 0.4, strokeAlign: align)),
          end: RoundedRectangleBorder(
              side: BorderSide(color: red, width: 0.4, strokeAlign: align),
              borderRadius: BorderRadius.circular(1)),
          t: 0.5,
        ));
        double amount = 0;
        for (double x = -9.5; x < 10; x++) {
          amount += picture.at(Offset(x, 40)).a;
        }
        // Its edges are blurred, more so if it is on both sides.
        expect(amount, closeTo(0.4, 0.2), reason: '$align');
      }
    });

    test('is not drawn twice when it gets a gradient', () async {
      const gradient = LinearGradient(colors: [half, half]);
      final picture = await draw(morph(half, 0.5, gradient: gradient));
      // The gradient is half transparent as well.
      expect(
          picture.at(const Offset(4, 40)), looksLike(const Color(0x60FF0000)));
      final start = await draw(morph(half, 1e-4, gradient: gradient));
      expect(start.at(const Offset(4, 40)), looksLike(half));
    });

    test('fades in with its own look', () {
      const side = DynamicBorderSide(width: 8, color: half);
      const other =
          DynamicBorderSide(width: 8, color: half, gradient: linearGradient);
      final faded = DynamicBorderSide.lerp(DynamicBorderSide.none, other, 0.5);
      expect(faded.width, 4);
      expect(faded.gradient, linearGradient);
      expect(faded.color, looksLike(const Color(0x40FF0000)));
      expect(DynamicBorderSide.lerp(side, DynamicBorderSide.none, 0.5).color,
          looksLike(const Color(0x40FF0000)));
      expect(
          DynamicBorderSide.lerp(
                  DynamicBorderSide.none, DynamicBorderSide.none, 0.5)
              .style,
          BorderStyle.none);
    });

    test('disappears in a curve that overshoots', () async {
      const shape = MorphShapeBorder(
          begin: CircleShapeBorder(side: solidBorder),
          end: RectangleShapeBorder(),
          t: 1.1);
      final picture = await draw(shape);
      for (double x = 0; x < size.width; x += 7) {
        expect(picture.at(Offset(x, 1)), looksLike(nothing));
      }
    });
  });

  group('a border that is only partly drawn', () {
    test('starts at a place that moves along the outline', () {
      const begin = RectangleShapeBorder(
          side: DynamicBorderSide(width: 6, color: red, endFraction: 0.25));
      const end = StarShapeBorder(
          side: DynamicBorderSide(width: 6, color: red, endFraction: 0.25));
      const steps = 60;
      Offset? last;
      for (int i = 0; i <= steps; i++) {
        final shape = MorphShapeBorder(begin: begin, end: end, t: i / steps);
        final outline = shapeOutlineOf(shape, size);
        final (segment, position) = outline.start;
        final start = outline.outer.pointAt(segment, position);
        if (last != null) expect((start - last).distance, lessThan(8));
        last = start;
      }
    });

    test('covers its part of the outline', () async {
      for (final align in const [-1.0, 0.0, 1.0]) {
        final side = DynamicBorderSide(
            width: 6, color: red, endFraction: 0.5, strokeAlign: align);
        final shape = MorphShapeBorder(
          begin: CircleShapeBorder(side: side),
          end: RectangleShapeBorder(side: side),
          t: 0.5,
        );
        final picture = await draw(shape);
        // The middle of the border.
        final outline = shapeOutlineOf(shape, size).outer;
        final points =
            pointsOfPath(outline.moveSides(3 * align).toPath(), step: 1);
        final covered =
            points.where((point) => picture.at(point) == red).length;
        expect(covered / points.length, closeTo(0.5, 0.06), reason: '$align');
      }
    });

    /// Goes down from the middle of the right side, along the bottom, and up to
    /// the middle of the left side.
    const lowerHalf = DynamicBorderSide(
        width: 10, color: red, beginFraction: 0.1, endFraction: 0.6);

    test('has ends that are as wide as the border', () async {
      for (final align in const [-1.0, -0.5, 0.0, 1.0]) {
        for (final cap in StrokeCap.values) {
          for (final color in const [red, half]) {
            final picture = await draw(RectangleShapeBorder(
                side: lowerHalf.copyWith(
                    color: color, strokeAlign: align, strokeCap: cap)));
            for (final middle in [120 + 5 * align, -5 * align]) {
              for (final across in const [-3.5, 0, 3.5]) {
                final x = (middle + across).floor() + 0.5;
                final top = switch (cap) {
                  StrokeCap.butt => 40,
                  StrokeCap.square => 35,
                  StrokeCap.round => 40 - sqrt(25 - pow(x - middle, 2)),
                };
                for (double y = 20.5; y < 60; y++) {
                  // The pixels at its edge are only covered partly.
                  if ((y - top).abs() < 1) continue;
                  expect(picture.at(Offset(x, y)),
                      looksLike(y > top ? color : nothing),
                      reason: '$align, $cap, $color, at $x, $y');
                }
              }
            }
          }
        }
      }
    });

    test('can begin before the point where the outline starts', () async {
      final expected = await draw(const RectangleShapeBorder(side: lowerHalf));
      for (final side in [
        lowerHalf.copyWith(shiftFraction: 1),
        lowerHalf.copyWith(
            beginFraction: 0.4, endFraction: 0.9, shiftFraction: 0.7),
        // It doesn't matter which one comes first.
        lowerHalf.copyWith(beginFraction: 0.6, endFraction: 0.1),
      ]) {
        final picture = await draw(RectangleShapeBorder(side: side));
        expect(picture.differenceTo(expected), lessThan(1), reason: '$side');
      }
    });

    test('is not drawn if it begins where it ends', () async {
      final canvas = TestRecordingCanvas();
      RectangleShapeBorder(side: lowerHalf.copyWith(beginFraction: 0.6))
          .paint(canvas, Offset.zero & size);
      expect(canvas.invocations, isEmpty);
    });

    test('does not get out of the way of what is inside', () {
      const whole = CircleShapeBorder(side: BorderSide(width: 10));
      const part = CircleShapeBorder(side: lowerHalf);
      final rect = Offset.zero & size;
      expect(whole.getInnerPath(rect).getBounds().width, lessThan(101));
      // There would be a gap where nothing is drawn.
      expect(part.getInnerPath(rect).getBounds().width, greaterThan(119));
    });
  });

  test('a border covers everything at the right distance, and nothing else',
      () async {
    final shapes = {
      ...sampleShapes(),
      ...presetShapes(size),
      'needle': const BubbleShapeBorder(arrowHeight: 40, arrowWidth: 8),
      'spikes': const StarShapeBorder(corners: 5, insetFraction: 0.8),
    };
    const thin = {'needle', 'spikes', 'Star12'};
    for (final MapEntry(key: name, value: shape) in shapes.entries) {
      if (shape is RoundedRectangleShapeBorder && shape.borderSides != null) {
        continue;
      }
      final path = shape.getOuterPath(Offset.zero & size);
      for (final (begin, end) in const [(0.0, 1.0), (0.12, 0.45)]) {
        final distances = _Distances(outlineOf(shape, size), begin, end);
        final places = [
          for (double y = -9.5; y < size.height + 10; y += 2)
            for (double x = -9.5; x < size.width + 10; x += 2)
              if (distances.to(Offset(x, y)) case final distance?)
                (Offset(x, y), distance, path.contains(Offset(x, y))),
        ];
        for (final width in const [1.5, 6.0]) {
          for (final align in const [-2.0, -1.0, -0.4, 0.0, 0.3, 1.0, 2.0]) {
            // There is no room for a border that far inside of their tips.
            if (align == -2 && thin.contains(name)) continue;
            final picture = await draw(shape.copyWith(
                side: DynamicBorderSide(
                    color: red,
                    width: width,
                    strokeAlign: align,
                    beginFraction: begin,
                    endFraction: end)));
            int covered = 0, wrong = 0;
            for (final (place, distance, isInside) in places) {
              // The other side of a tip or a notch, next to a border that ends
              // there. Only one that is on both sides can get to it.
              final isBeyond = isInside == distance > 0;
              if (isBeyond && align.abs() < 1) continue;
              final offCenter = (distance - width * align / 2).abs();
              // The pixels at its edge are only covered partly.
              if ((offCenter - width / 2).abs() < 0.8) continue;
              final isCovered = offCenter < width / 2 && !isBeyond;
              if (isCovered) covered++;
              final alpha = picture.at(place).a;
              if (isCovered ? alpha < 0.8 : alpha > 0.2) wrong++;
            }
            // Far away from the outline, tips are cut off, and corners can get to
            // another part of it.
            final tolerance = align.abs() > 1 ? 0.2 : 0.02;
            expect(wrong, lessThanOrEqualTo(2 + covered * tolerance),
                reason: '$name from $begin to $end, $width px at $align');
          }
        }
      }
    }
  });

  test('the inner path is what a canvas leaves free inside of a border',
      () async {
    const size = Size(100, 80);
    const rect = Rect.fromLTWH(0, 0, 100, 80);
    Future<ByteData> pixelsOf(void Function(Canvas canvas) draw) async {
      final recorder = ui.PictureRecorder();
      draw(Canvas(recorder));
      final image = await recorder.endRecording().toImage(100, 80);
      final bytes = await image.toByteData();
      image.dispose();
      return bytes!;
    }

    final shapes = {
      ...sampleShapes(),
      ...presetShapes(size),
      // Tips that are so sharp that the border leaves nothing of them.
      'needle': const BubbleShapeBorder(arrowHeight: 60, arrowWidth: 8),
      'thin tail': const ArrowShapeBorder(
          arrowHeightFraction: 0.5, tailWidthFraction: 0.1),
      'spikes': const StarShapeBorder(corners: 5, insetFraction: 0.8),
      'tent': const TrapezoidShapeBorder(insetFraction: 0.48),
      // Parts without any width.
      'no tail': const ArrowShapeBorder(tailWidthFraction: 0),
      'arrow at a corner': const BubbleShapeBorder(arrowCenterFraction: 0),
      for (final style in [CornerStyle.concave, CornerStyle.cutout])
        'large $style': RectangleShapeBorder(
            borderRadius: const BorderRadius.all(Radius.circular(40)),
            cornerStyles: RectangleCornerStyles.all(style)),
    };
    for (final MapEntry(key: name, value: shape) in shapes.entries) {
      for (final width in const [2.0, 8.0]) {
        final bordered = shape.copyWith(side: BorderSide(width: width));
        final outer = bordered.getOuterPath(rect);
        final free = await pixelsOf((canvas) => canvas
          ..drawPath(outer, Paint())
          ..drawPath(
              outer,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2 * width
                ..blendMode = BlendMode.clear));
        final inner = await pixelsOf(
            (canvas) => canvas.drawPath(bordered.getInnerPath(rect), Paint()));
        int different = 0;
        for (int i = 3; i < free.lengthInBytes; i += 4) {
          if ((free.getUint8(i) - inner.getUint8(i)).abs() > 160) different++;
        }
        expect(different, lessThan(12), reason: '$name, $width');
      }
    }
  });

  group('a border looks like one of Flutter', () {
    // The box of Flutter has round corners on the outside even if it is sharp.
    const corners = BorderRadius.only(
        topLeft: Radius.circular(30),
        topRight: Radius.circular(10),
        bottomLeft: Radius.circular(20),
        bottomRight: Radius.circular(12));
    for (final align in const [-2.0, -1.0, -0.6, 0.0, 0.6, 1.0, 1.2]) {
      for (final color in const [red, half]) {
        test('with an alignment of $align, in $color', () async {
          final side = BorderSide(width: 9, color: color, strokeAlign: align);
          for (final (shape, expected, size) in [
            (
              RectangleShapeBorder(borderRadius: corners, side: side),
              RoundedRectangleBorder(borderRadius: corners, side: side),
              const Size(120, 80)
            ),
            (
              RoundedRectangleShapeBorder(borderRadius: corners, side: side),
              RoundedRectangleBorder(borderRadius: corners, side: side),
              const Size(120, 80)
            ),
            (
              RectangleShapeBorder(side: side),
              Border.fromBorderSide(side),
              const Size(120, 80)
            ),
            (
              CircleShapeBorder(side: side),
              CircleBorder(side: side),
              const Size(80, 80)
            ),
          ]) {
            final own = await Picture.of(shape, size);
            final flutter = await Picture.of(expected, size);
            // Its edges are a little smoother in some versions of Flutter, and
            // in a browser.
            expect(own.differenceTo(flutter), lessThan(80),
                reason: '$expected');
          }
        });
      }
    }

    test('also far away from the shape, and has the same inner path', () {
      const rect = Rect.fromLTWH(5, 7, 120, 80);
      for (final align in const [-3.0, -2.0, -1.0, -0.4, 0.5, 1.0, 2.0, 3.0]) {
        final side = BorderSide(width: 6, strokeAlign: align);
        for (final (shape, expected) in [
          (
            RectangleShapeBorder(borderRadius: corners, side: side),
            RoundedRectangleBorder(borderRadius: corners, side: side),
          ),
          (
            MorphShapeBorder(
                begin: CircleShapeBorder(side: side),
                end: const StarShapeBorder(),
                t: 0),
            OvalBorder(side: side),
          ),
        ]) {
          final own = shape.getInnerPath(rect).getBounds();
          final flutter = expected.getInnerPath(rect).getBounds();
          expect(own.topLeft,
              offsetMoreOrLessEquals(flutter.topLeft, epsilon: 0.1),
              reason: '$expected');
          expect(own.bottomRight,
              offsetMoreOrLessEquals(flutter.bottomRight, epsilon: 0.1),
              reason: '$expected');
        }
      }
    });

    test('that is as thin as possible', () async {
      final rect = Offset.zero & size;
      for (final align in const [-1.0, 0.0, 1.0]) {
        final side = BorderSide(width: 0, color: red, strokeAlign: align);
        for (final (shape, expected) in [
          (
            RectangleShapeBorder(borderRadius: corners, side: side),
            RoundedRectangleBorder(borderRadius: corners, side: side),
          ),
          (
            StarShapeBorder(side: side),
            UnknownShape(const StarShapeBorder().getOuterPath,
                paint: (canvas, rect) => canvas.drawPath(
                    const StarShapeBorder().getOuterPath(rect), side.toPaint()))
          ),
        ]) {
          final own = await Picture.of(shape, size);
          final line = await Picture.of(expected, size);
          final empty = await Picture.of(const RectangleShapeBorder(), size);
          expect(own.differenceTo(line), lessThan(20), reason: '$shape');
          expect(own.differenceTo(empty), greaterThan(100), reason: '$shape');
          expect(shape.getInnerPath(rect).getBounds(),
              rectCloseTo(shape.getOuterPath(rect).getBounds()));
        }
      }
    });

    test('that has corners', () async {
      for (final (join, isFilled) in const [
        (StrokeJoin.miter, true),
        (StrokeJoin.round, false),
        (StrokeJoin.bevel, false),
      ]) {
        for (final align in const [0.6, 1.0]) {
          final picture = await draw(RectangleShapeBorder(
              side: DynamicBorderSide(
                  width: 9, color: red, strokeAlign: align, strokeJoin: join)));
          final edge = -9 * (1 + align) / 2;
          expect(picture.at(Offset(edge + 1, edge + 1)),
              looksLike(isFilled ? red : nothing),
              reason: '$join, $align');
          expect(picture.at(Offset(edge + 1, 40)), looksLike(red));
        }
      }
    });
  });

  group('a border with four sides', () {
    const translucentSides = RoundedRectangleShapeBorder(
      borderRadius: BorderRadius.all(Radius.circular(20)),
      borderSides:
          RectangleBorderSides.all(DynamicBorderSide(width: 10, color: half)),
    );

    test('has no seams if all sides are the same', () async {
      final picture = await draw(translucentSides);
      for (double x = 1.5; x < size.width; x++) {
        for (final y in const [5.0, 75.0]) {
          if (x < 14 || x > size.width - 14) continue;
          expect(picture.at(Offset(x, y)), looksLike(half, tolerance: 2),
              reason: '$x, $y');
        }
      }
      expect(picture.at(const Offset(60, 40)), looksLike(nothing));
    });

    test('draws sides that look the same in one piece', () {
      const side = DynamicBorderSide(width: 10, color: half);
      const other = DynamicBorderSide(width: 10, color: red);
      for (final sides in const [
        RectangleBorderSides.only(
            top: side, right: side, bottom: other, left: other),
        RectangleBorderSides.only(
            top: side, right: other, bottom: other, left: side),
      ]) {
        final canvas = TestRecordingCanvas();
        RoundedRectangleShapeBorder(borderSides: sides)
            .paint(canvas, Offset.zero & size);
        expect(canvas.invocations, hasLength(2));
      }
    });

    test('keeps its colors if the other shape runs the other way around',
        () async {
      const box = RoundedRectangleShapeBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
        borderSides: RectangleBorderSides.only(
          top: DynamicBorderSide(width: 10, color: red),
          right: DynamicBorderSide(width: 10, color: Color(0xFF00FF00)),
          bottom: DynamicBorderSide(width: 10, color: Color(0xFF0000FF)),
          left: DynamicBorderSide(width: 10, color: Color(0xFF000000)),
        ),
      );
      final picture = await draw(box);
      for (final corners in const [3, 20]) {
        final other = UnknownShape((rect) => Path()
          ..addPolygon([
            for (int i = 0; i < corners; i++)
              rect.center +
                  Offset.fromDirection(
                      -2 * pi * i / corners, rect.shortestSide / 2),
          ], true));
        for (final shape in [
          MorphShapeBorder.lerp(box, other, 0.001),
          MorphShapeBorder.lerp(other, box, 0.999),
        ]) {
          expect((await draw(shape)).differenceTo(picture), lessThan(20),
              reason: '$corners corners');
        }
      }
    });

    test('gives the whole corner to a side whose neighbor is not drawn',
        () async {
      const radius = BorderRadius.all(Radius.circular(30));
      const top = DynamicBorderSide(width: 10, color: red);
      const shape = RoundedRectangleShapeBorder(
          borderRadius: radius,
          borderSides: RectangleBorderSides.only(top: top));
      final flutter = UnknownShape(_box,
          paint: (canvas, rect) =>
              const Border(top: BorderSide(width: 10, color: red)).paint(
                  canvas, rect,
                  borderRadius: const BorderRadius.all(Radius.circular(30))));
      expect(
          (await draw(shape)).differenceTo(await draw(flutter)), lessThan(40));

      // The same if it has a width, but a style of none.
      const hidden = RoundedRectangleShapeBorder(
          borderRadius: radius,
          borderSides: RectangleBorderSides.only(
              top: top,
              right: DynamicBorderSide(width: 10, style: BorderStyle.none)));
      expect((await draw(hidden)).differenceTo(await draw(shape)), 0);
    });

    test('fades in a side that is not drawn', () async {
      const top = DynamicBorderSide(width: 20, color: red);
      const right = DynamicBorderSide(width: 20, color: blue);
      final picture = await draw(const MorphShapeBorder(
        begin: RoundedRectangleShapeBorder(
            borderSides: RectangleBorderSides.only(top: top)),
        end: RoundedRectangleShapeBorder(
            borderSides: RectangleBorderSides.only(top: top, right: right)),
        t: 0.5,
      ));
      expect(picture.at(const Offset(60, 10)), looksLike(red));
      // Half as wide and half as visible, but never black.
      expect(
          picture.at(const Offset(115, 60)), looksLike(blue.withAlpha(0x80)));
      expect(picture.at(const Offset(105, 60)), looksLike(nothing));
    });

    test('is not drawn at all if there is nothing to see', () {
      const invisible = [
        RoundedRectangleShapeBorder(),
        RoundedRectangleShapeBorder(
            borderSides: RectangleBorderSides.all(
                DynamicBorderSide(width: 5, style: BorderStyle.none))),
        RoundedRectangleShapeBorder(
            borderSides: RectangleBorderSides.all(
                DynamicBorderSide(width: 5, color: nothing))),
        CircleShapeBorder(side: DynamicBorderSide(width: 5, color: nothing)),
        StarShapeBorder(),
      ];
      for (final begin in invisible) {
        for (final end in invisible) {
          final canvas = TestRecordingCanvas();
          MorphShapeBorder(begin: begin, end: end, t: 0.5)
              .paint(canvas, Offset.zero & size);
          expect(canvas.invocations, isEmpty, reason: '$begin > $end');
        }
      }
    });

    test('has no inner outline if no side is drawn', () {
      const shape = RoundedRectangleShapeBorder();
      expect(shapeOutlineOf(shape, size).innerEdge, isNull);
      expect(
          shapeOutlineOf(
                  MorphShapeBorder.lerp(shape, const CircleShapeBorder(), 0.5),
                  size)
              .innerEdge,
          isNull);
    });

    test('blends the color of each side', () async {
      const other = RoundedRectangleShapeBorder(
        borderSides: RectangleBorderSides.only(
          top: DynamicBorderSide(width: 10, color: red),
          right: DynamicBorderSide(width: 20, color: green),
          bottom: DynamicBorderSide(width: 10, color: blue),
          left: DynamicBorderSide(width: 20, gradient: linearGradient),
        ),
      );
      final picture = await draw(
          const MorphShapeBorder(begin: translucentSides, end: other, t: 0.5));
      expect(
          picture.at(const Offset(60, 5)), looksLike(const Color(0xC0FF0000)));
      expect(
          picture.at(const Offset(110, 40)),
          // The more opaque side counts twice as much.
          looksLike(const Color(0xC055AA00)));
      expect(
          picture.at(const Offset(60, 75)), looksLike(const Color(0xC05500AA)));
      expect(picture.at(const Offset(100, 40)), looksLike(nothing));
    });

    test('stays visible when it gets another kind of gradient', () async {
      const kinds = [linearGradient, radialGradient, sweepGradient];
      for (final gradient in kinds) {
        for (final other in kinds) {
          for (final t in const [0.25, 0.5, 0.75]) {
            final picture = await draw(MorphShapeBorder(
              begin: RoundedRectangleShapeBorder(
                  borderSides: RectangleBorderSides.all(
                      DynamicBorderSide(width: 8, gradient: gradient))),
              end: RoundedRectangleShapeBorder(
                  borderSides: RectangleBorderSides.all(
                      DynamicBorderSide(width: 8, gradient: other))),
              t: t,
            ));
            expect(picture.at(const Offset(60, 4)).a, greaterThan(0.99));
          }
        }
      }
    });

    test('turns into a line', () async {
      const line = RectangleShapeBorder(
          side: DynamicBorderSide(
              width: 8,
              color: green,
              strokeAlign: BorderSide.strokeAlignCenter));
      final morphs = [
        for (final begin in [
          const RoundedRectangleShapeBorder(
              borderSides: RectangleBorderSides.all(
                  DynamicBorderSide(width: 8, color: red))),
          BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(width: 8, color: red)),
        ])
          for (final t in const [0.0, 0.25, 0.5, 0.75, 1.0])
            await draw(MorphShapeBorder(begin: begin, end: line, t: t)),
      ];
      // There is a border on the edge all the time.
      for (final picture in morphs) {
        // ignore: deprecated_member_use
        expect(picture.at(const Offset(60, 0)).alpha, greaterThan(230));
      }
    });
  });

  test('a border that only its shape can draw fades out', () async {
    for (final shape in [
      LinearBorder.bottom(side: const BorderSide(color: red, width: 10)),
      const UnknownShape(_box, paint: _paintDashes),
      const _DashedBox(),
      const _DashedShape(),
    ]) {
      for (final (t, alpha) in const [
        (0.25, 0xBF), (0.5, 0x80), (0.75, 0x40), //
      ]) {
        for (final morph in [
          MorphShapeBorder(begin: shape, end: const StadiumBorder(), t: t),
          MorphShapeBorder(begin: const StadiumBorder(), end: shape, t: 1 - t),
        ]) {
          expect((await draw(morph)).at(const Offset(65, 77)),
              looksLike(Color((alpha << 24) | 0xFF0000)),
              reason: '$morph');
        }
      }
    }
  });

  group('lerpGradient', () {
    const color = Color(0x40123456);

    test('makes a gradient of a color', () {
      for (final gradient in const [
        linearGradient,
        radialGradient,
        sweepGradient,
      ]) {
        final start = lerpGradient(null, gradient, color, red, 1e-9)!;
        expect(start.runtimeType, gradient.runtimeType);
        // The opacity is applied by the color of the border.
        expect(start.colors, everyElement(looksLike(const Color(0xFF123456))));
        final end = lerpGradient(gradient, null, red, color, 1 - 1e-9)!;
        expect(end.colors, everyElement(looksLike(const Color(0xFF123456))));
      }
      expect(lerpGradient(null, null, red, blue, 0.5), isNull);
      expect(lerpGradient(linearGradient, linearGradient, red, blue, 0.5),
          linearGradient);
    });

    test('turns one kind into another one through a single color', () {
      const kinds = [linearGradient, radialGradient, sweepGradient];
      for (final a in kinds) {
        for (final b in kinds) {
          if (a == b) continue;
          final before = lerpGradient(a, b, red, blue, 0.5 - 1e-9)!;
          final after = lerpGradient(a, b, red, blue, 0.5)!;
          expect(before.runtimeType, a.runtimeType);
          expect(after.runtimeType, b.runtimeType);
          expect([...before.colors, ...after.colors],
              everyElement(looksLike(before.colors.first)));
          for (double t = 0; t <= 1; t += 0.125) {
            final gradient = lerpGradient(a, b, red, blue, t)!;
            expect(
                [for (final color in gradient.colors) color.a], everyElement(1),
                reason: '$a > $b at $t');
          }
          expect(lerpGradient(a, b, red, blue, 0)!.colors, a.colors);
          expect(lerpGradient(a, b, red, blue, 1)!.colors, b.colors);
        }
      }
    });

    test('does not mix in colors that nobody can see', () {
      const nothing = Color(0x00000000);
      Color half(Color color) => color.withValues(alpha: 0.5);
      for (final (make, kind) in <(Gradient Function(List<Color>), Type)>[
        ((colors) => LinearGradient(colors: colors), LinearGradient),
        ((colors) => RadialGradient(colors: colors), RadialGradient),
        ((colors) => SweepGradient(colors: colors), SweepGradient),
      ]) {
        final between = lerpGradient(
            make([red, nothing]), make([nothing, red]), red, red, 0.5)!;
        expect(between.runtimeType, kind);
        expect(between.colors, [looksLike(half(red)), looksLike(half(red))]);
        // With more colors on one side.
        final more = lerpGradient(
            make([red, red, red]), make([nothing, blue]), red, red, 0.5)!;
        expect(more.colors.first, looksLike(half(red)));
        expect(more.colors.last, looksLike(Color.lerp(red, blue, 0.5)!));
        expect(more.stops, [0, 0.5, 1]);
      }
      // A single color takes the place of both, and it isn't darker either.
      final middle = lerpGradient(const LinearGradient(colors: [red, nothing]),
          const RadialGradient(colors: [nothing, red]), red, red, 0.5)!;
      expect(middle.colors, everyElement(looksLike(half(red))));
    });

    test('fades gradients it does not know', () {
      const gradient = _CustomGradient(colors: [red, blue]);
      expect(lerpGradient(null, gradient, color, red, 0.5),
          isA<_CustomGradient>());
      expect(lerpGradient(gradient, null, red, color, 0.5),
          isA<_CustomGradient>());
    });
  });
}

Path _box(Rect rect) => Path()..addRect(rect);

/// Dashes at the top and the bottom of a box, that nobody else can draw.
void _paintDashes(Canvas canvas, Rect rect) {
  final paint = Paint()
    ..color = red
    ..strokeWidth = 6;
  for (double x = rect.left; x < rect.right; x += 20) {
    for (final y in [rect.top + 3, rect.bottom - 3]) {
      canvas.drawLine(Offset(x, y), Offset(x + 10, y), paint);
    }
  }
}

/// Has a side that says something else than what is painted.
class _DashedBox extends RoundedRectangleBorder {
  const _DashedBox() : super(side: const BorderSide(width: 2));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      _paintDashes(canvas, rect);
}

/// A shape of an app that draws itself.
class _DashedShape extends OutlinedBorder {
  const _DashedShape();

  @override
  EdgeInsetsGeometry get dimensions => const EdgeInsets.all(6);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _box(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _box(rect.deflate(6));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      _paintDashes(canvas, rect);

  @override
  _DashedShape copyWith({BorderSide? side}) => this;

  @override
  _DashedShape scale(double t) => this;
}

class _CustomGradient extends Gradient {
  const _CustomGradient({required super.colors});

  @override
  Shader createShader(Rect rect, {TextDirection? textDirection}) =>
      LinearGradient(colors: colors).createShader(rect);

  @override
  Gradient scale(double factor) => this;

  @override
  Gradient withOpacity(double opacity) => this;
}
