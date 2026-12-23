import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';
import 'package:morphable_shape/src/utils/lerp_gradient.dart';

import 'outline_utils.dart';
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

Matcher looksLike(Color expected, {int tolerance = 6}) => predicate<Color>(
      (color) =>
          // ignore: deprecated_member_use
          (color.alpha - expected.alpha).abs() <= tolerance &&
          // ignore: deprecated_member_use
          (color.alpha < 8 ||
              // ignore: deprecated_member_use
              (color.red - expected.red).abs() <= 2 * tolerance &&
                  // ignore: deprecated_member_use
                  (color.green - expected.green).abs() <= 2 * tolerance &&
                  // ignore: deprecated_member_use
                  (color.blue - expected.blue).abs() <= 2 * tolerance),
      'looks like $expected',
    );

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
      'based on a shape of this package': const _DashedShape(),
      'two': const CircleBorder(side: thick) +
          const CircleBorder(side: BorderSide(color: red, width: 4)),
      for (final name in [
        'Rectangle.rounded', 'Polygon.cutout', 'Star.rounded', //
        'RoundedRectangle.borders', 'Triangle.custom', 'Circle.border',
      ])
        name: sampleShapes()[name]!,
    };
    const others = [
      CircleShapeBorder(border: gradientBorder),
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

    test('that was interrupted', () async {
      for (final shape in shapes.values) {
        for (final other in others) {
          final halfway = MorphShapeBorder(begin: shape, end: other, t: 0.4);
          final still = await draw(halfway);
          final next = MorphShapeBorder(
              begin: halfway, end: shapes['Triangle.custom']!, t: 1e-4);
          expect((await draw(next)).differenceTo(still), lessThan(80),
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
              border: DynamicBorderSide(
                  color: color, width: 10, gradient: gradient)),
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
          begin: CircleShapeBorder(border: solidBorder),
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
          border: DynamicBorderSide(
              width: 6, color: red, end: Length(25, unit: LengthUnit.percent)));
      const end = StarShapeBorder(
          border: DynamicBorderSide(
              width: 6, color: red, end: Length(25, unit: LengthUnit.percent)));
      const steps = 60;
      Offset? last;
      for (int i = 0; i <= steps; i++) {
        final shape = MorphShapeBorder(begin: begin, end: end, t: i / steps);
        final outline = shapeOutlineOf(shape, size);
        final (segment, position) = outline.start!;
        final start = outline.outer.pointAt(segment, position);
        if (last != null) expect((start - last).distance, lessThan(8));
        last = start;
      }
    });

    test('covers its part of the outline', () async {
      const shape = MorphShapeBorder(
        begin: CircleShapeBorder(
            border: DynamicBorderSide(
                width: 6,
                color: red,
                end: Length(50, unit: LengthUnit.percent))),
        end: RectangleShapeBorder(
            border: DynamicBorderSide(
                width: 6,
                color: red,
                end: Length(50, unit: LengthUnit.percent))),
        t: 0.5,
      );
      final picture = await draw(shape);
      final path = shape.getOuterPath(Offset.zero & size);
      final points = pointsOfPath(path, step: 1);
      final covered = points.where((point) => picture.at(point) == red).length;
      expect(covered / points.length, closeTo(0.5, 0.06));
    });
  });

  group('a border with four sides', () {
    const translucentSides = RoundedRectangleShapeBorder(
      borderRadius: DynamicBorderRadius.all(DynamicRadius.circular(Length(20))),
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
        borderRadius:
            DynamicBorderRadius.all(DynamicRadius.circular(Length(20))),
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
      const radius =
          DynamicBorderRadius.all(DynamicRadius.circular(Length(30)));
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
      final picture = await draw(hidden);
      expect(picture.at(const Offset(115, 60)), looksLike(nothing));
      expect(picture.at(const Offset(115, 20)), looksLike(red));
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
        CircleShapeBorder(border: DynamicBorderSide(width: 5, color: nothing)),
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
      expect(shapeOutlineOf(shape, size).inner, isNull);
      expect(
          shapeOutlineOf(
                  MorphShapeBorder.lerp(shape, const CircleShapeBorder(), 0.5),
                  size)
              .inner,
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
      expect(picture.at(const Offset(110, 40)),
          looksLike(const Color(0xC0808000)));
      expect(
          picture.at(const Offset(60, 75)), looksLike(const Color(0xC0800080)));
      expect(picture.at(const Offset(100, 40)), looksLike(nothing));
    });

    test('turns into a line', () async {
      const line = RectangleShapeBorder(
          border: DynamicBorderSide(width: 8, color: green));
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

/// A shape of an app that is based on this package, but draws itself.
class _DashedShape extends MorphableShapeBorder {
  const _DashedShape();

  @override
  EdgeInsetsGeometry get dimensions => const EdgeInsets.all(6);

  @override
  DynamicPath generateOuterDynamicPath(Rect rect) =>
      const RectangleShapeBorder().generateOuterDynamicPath(rect);

  @override
  DynamicPath generateInnerDynamicPath(Rect rect) =>
      generateOuterDynamicPath(rect.deflate(6));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      _paintDashes(canvas, rect);

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) => shape is _DashedShape;

  @override
  MorphableShapeBorder copyWith() => this;

  @override
  Map<String, dynamic> toJson() => {};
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
