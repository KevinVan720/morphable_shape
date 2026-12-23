import 'dart:ui' show PictureRecorder;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'test_utils.dart';

const List<ShapeShadow> shadows = [
  ShapeShadow(color: red, offset: Offset(3, 4), blurRadius: 5),
  ShapeShadow(
      gradient: linearGradient, spreadRadius: 6, blurStyle: BlurStyle.solid),
];

const List<ShapeShadow> insetShadows = [
  ShapeShadow(color: blue, offset: Offset(-2, 2), blurRadius: 8),
  ShapeShadow(color: green, spreadRadius: 1000),
];

void main() {
  group('paint on a canvas', () {
    for (final entry in sampleShapes().entries) {
      test(entry.key, () {
        for (final size in sampleSizes) {
          paintShape(entry.value, Offset.zero & size);
          paintShape(entry.value, const Offset(40, 70) & size);
          paintShape(entry.value, const Offset(-10.5, 3.25) & size);
        }
        paintShape(entry.value, Rect.zero);
        paintShape(entry.value, const Rect.fromLTWH(5, 5, 300, 0));
        paintShape(entry.value, const Rect.fromLTWH(5, 5, 0, 300));
        paintShape(entry.value, const Rect.fromLTWH(5, 5, 0.5, 0.5));
      });
    }
  });

  test('painting leaves the canvas as it was', () {
    const side = BorderSide(color: red, width: 6);
    final shapes = <ShapeBorder>[
      ...sampleShapes().values,
      const StadiumBorder(side: side),
      const CircleBorder(side: side) + const CircleBorder(side: side),
      LinearBorder.bottom(side: side),
      const Border(top: side),
    ];
    const rect = Rect.fromLTWH(10, 20, 120, 80);
    for (int i = 0; i < shapes.length; i++) {
      for (final other in [1, 7, 20]) {
        final morph = MorphShapeBorder.lerp(
            shapes[i], shapes[(i + other) % shapes.length], 0.4);
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder)
          ..translate(3, 4)
          ..clipRect(const Rect.fromLTWH(0, 0, 200, 200));
        final layers = canvas.getSaveCount();
        final transform = canvas.getTransform();
        final clip = canvas.getLocalClipBounds();
        shapes[i].paint(canvas, rect, textDirection: TextDirection.ltr);
        morph.paint(canvas, rect, textDirection: TextDirection.ltr);
        expect(canvas.getSaveCount(), layers, reason: '$morph');
        expect(canvas.getTransform(), transform, reason: '$morph');
        expect(canvas.getLocalClipBounds(), clip, reason: '$morph');
        recorder.endRecording().dispose();
      }
    }
  });

  group('issue #16: ShapeDecoration with a RoundedRectangleShapeBorder', () {
    testWidgets('default shape in a Container', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: Container(
              width: 120,
              height: 80,
              decoration: const ShapeDecoration(
                  color: red, shape: RoundedRectangleShapeBorder()),
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
    });

    testWidgets('circular radius and no border sides', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const SizedBox(height: 33),
              Container(
                decoration: const ShapeDecoration(
                  color: blue,
                  shape: RoundedRectangleShapeBorder(
                    borderRadius: BorderRadius.all(Radius.circular(100)),
                    borderSides:
                        RectangleBorderSides.all(DynamicBorderSide.none),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(17),
                child: Container(
                  height: 50,
                  decoration: const ShapeDecoration(
                    color: blue,
                    shape: RoundedRectangleShapeBorder(
                      borderRadius: BorderRadius.all(Radius.circular(100)),
                      borderSides:
                          RectangleBorderSides.all(DynamicBorderSide.none),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
    });

    test('the border is painted where the box is', () {
      const decoration = ShapeDecoration(
        shape: RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
          borderSides: RectangleBorderSides.only(
            top: DynamicBorderSide(width: 10, color: red),
            right: DynamicBorderSide(width: 10, color: green),
            bottom: DynamicBorderSide(width: 10, color: red),
            left: DynamicBorderSide(width: 10, color: blue),
          ),
        ),
      );
      final painter = decoration.createBoxPainter(() {});
      final paths = <Path>[];
      expect(
        (Canvas canvas) => painter.paint(canvas, const Offset(100, 50),
            const ImageConfiguration(size: Size(200, 100))),
        paints
          ..everything((method, arguments) {
            if (method == #drawPath) paths.add(arguments[0] as Path);
            return true;
          }),
      );
      // The border is drawn as filled paths, all of them in the box.
      expect(paths, isNotEmpty);
      final bounds = paths
          .map((path) => path.getBounds())
          .reduce((a, b) => a.expandToInclude(b));
      expect(bounds, rectCloseTo(const Rect.fromLTWH(100, 50, 200, 100)));
      bool painted(Offset point) => paths.any((path) => path.contains(point));
      expect(painted(const Offset(105, 100)), isTrue); // left side
      expect(painted(const Offset(295, 100)), isTrue); // right side
      expect(painted(const Offset(200, 55)), isTrue); // top side
      expect(painted(const Offset(200, 145)), isTrue); // bottom side
      expect(painted(const Offset(200, 100)), isFalse); // inside
      expect(painted(const Offset(5, 5)), isFalse); // outside
    });
  });

  group('an updated widget looks like a new one:', () {
    const star = StarShapeBorder(corners: 5, side: solidBorder);
    const decoration = BoxDecoration(color: green);
    const widget = DecoratedShadowedShape(
      shape: star,
      shadows: shadows,
      insetShadows: insetShadows,
      decoration: decoration,
    );
    const directional = DecoratedShadowedShape(
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadiusDirectional.only(topStart: Radius.circular(40)),
        side: BorderSide(color: blue, width: 5),
      ),
      decoration: decoration,
    );
    for (final (name, before, after, direction) in const [
      (
        'its shape',
        widget,
        DecoratedShadowedShape(
          shape: CircleShapeBorder(side: solidBorder),
          shadows: shadows,
          insetShadows: insetShadows,
          decoration: decoration,
        ),
        TextDirection.ltr,
      ),
      (
        'its border',
        widget,
        DecoratedShadowedShape(
          shape: StarShapeBorder(corners: 5, side: gradientBorder),
          shadows: shadows,
          insetShadows: insetShadows,
          decoration: decoration,
        ),
        TextDirection.ltr,
      ),
      (
        'its shadows',
        widget,
        DecoratedShadowedShape(
          shape: star,
          shadows: [ShapeShadow(color: blue, offset: Offset(6, 6))],
          insetShadows: insetShadows,
          decoration: decoration,
        ),
        TextDirection.ltr,
      ),
      (
        'its inner shadows',
        widget,
        DecoratedShadowedShape(
          shape: star,
          shadows: shadows,
          insetShadows: [ShapeShadow(color: red, offset: Offset(8, 8))],
          decoration: decoration,
        ),
        TextDirection.ltr,
      ),
      (
        'the text direction',
        directional,
        directional,
        TextDirection.rtl,
      ),
    ]) {
      testWidgets(name, (tester) async {
        const boundary = ValueKey('boundary');
        Future<List<int>> draw(Widget widget, TextDirection direction,
            {Key? key}) async {
          await tester.pumpWidget(Directionality(
            key: key,
            textDirection: direction,
            child: Center(
              child: RepaintBoundary(
                key: boundary,
                child: SizedBox(width: 120, height: 90, child: widget),
              ),
            ),
          ));
          final image = await imageOf(tester, boundary);
          final bytes = await tester.runAsync(() => image.toByteData());
          image.dispose();
          return bytes!.buffer.asUint8List();
        }

        final old = await draw(before, TextDirection.ltr);
        final updated = await draw(after, direction);
        final created = await draw(after, direction, key: UniqueKey());
        expect(listEquals(created, old), isFalse, reason: 'It has to change.');
        expect(listEquals(updated, created), isTrue);
      });
    }
  });

  group('widgets', () {
    for (final entry in sampleShapes().entries) {
      testWidgets('DecoratedShadowedShape with ${entry.key}', (tester) async {
        for (final size in const [Size(120, 90), Size(30, 200), Size.zero]) {
          await pumpCentered(
            tester,
            DecoratedShadowedShape(
              shape: entry.value,
              shadows: shadows,
              insetShadows: insetShadows,
              decoration: const BoxDecoration(gradient: radialGradient),
              child: SizedBox.fromSize(size: size),
            ),
          );
          expect(tester.takeException(), isNull);
        }
      });

      testWidgets('ShapeDecoration with ${entry.key}', (tester) async {
        for (final decoration in [
          ShapeDecoration(shape: entry.value, color: green),
          ShapeDecoration(
            shape: entry.value,
            gradient: sweepGradient,
            shadows: const [BoxShadow(blurRadius: 4, spreadRadius: 2)],
          ),
        ]) {
          await pumpCentered(
            tester,
            Container(width: 150, height: 110, decoration: decoration),
          );
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('DecoratedShadowedShape without anything', (tester) async {
      await pumpCentered(tester, DecoratedShadowedShape());
      expect(tester.takeException(), isNull);
      await pumpCentered(tester,
          DecoratedShadowedShape(child: const SizedBox(width: 10, height: 10)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('DecoratedShadowedShape clips its child to the shape',
        (tester) async {
      await pumpCentered(
        tester,
        DecoratedShadowedShape(
          shape: const CircleShapeBorder(),
          decoration: const BoxDecoration(color: red),
          child: const SizedBox(width: 100, height: 100),
        ),
      );
      final clipPath =
          tester.renderObject<RenderClipPath>(find.byType(ClipPath).first);
      final clip = clipPath.clipper!.getClip(const Size(100, 100));
      expect(clip.contains(const Offset(50, 50)), isTrue);
      expect(clip.contains(const Offset(2, 2)), isFalse);
    });

    testWidgets('an inner shadow is as wide on each side', (tester) async {
      Future<List<Color>> colors(double spread, List<Offset> places) async {
        const key = ValueKey('shadow');
        await pumpCentered(
          tester,
          RepaintBoundary(
            key: key,
            child: DecoratedShadowedShape(
              shape: const RectangleShapeBorder(),
              decoration: const BoxDecoration(color: green),
              insetShadows: [ShapeShadow(color: blue, spreadRadius: spread)],
              child: const SizedBox(width: 100, height: 80),
            ),
          ),
        );
        final image = await imageOf(tester, key);
        final bytes = (await tester.runAsync(() => image.toByteData()))!;
        return [
          for (final place in places)
            Color.fromARGB(
              bytes.getUint8(
                  (place.dy.toInt() * 100 + place.dx.toInt()) * 4 + 3),
              bytes.getUint8((place.dy.toInt() * 100 + place.dx.toInt()) * 4),
              bytes.getUint8(
                  (place.dy.toInt() * 100 + place.dx.toInt()) * 4 + 1),
              bytes.getUint8(
                  (place.dy.toInt() * 100 + place.dx.toInt()) * 4 + 2),
            ),
        ];
      }

      const edges = [
        Offset(8, 40), Offset(91, 40), Offset(50, 8), Offset(50, 71), //
      ];
      const inside = [
        Offset(11, 40), Offset(88, 40), Offset(50, 11), Offset(50, 68), //
      ];
      expect(await colors(10, edges), everyElement(blue));
      expect(await colors(10, inside), everyElement(green));
      // Nothing is left of the shape.
      for (final spread in const [40.0, 45.0, 1000.0]) {
        expect(await colors(spread, [...inside, const Offset(50, 40)]),
            everyElement(blue));
      }
      expect(await colors(-10, edges), everyElement(green));
    });

    testWidgets('an inner shadow is as strong as the one of a blurred edge',
        (tester) async {
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      const key = ValueKey('blur');
      const length = 200;
      for (final radius in const [4.0, 20.0, 40.0]) {
        await pumpCentered(
          tester,
          RepaintBoundary(
            key: key,
            child: DecoratedShadowedShape(
              shape: const RectangleShapeBorder(),
              insetShadows: [BoxShadow(color: red, blurRadius: radius)],
              child: const SizedBox.square(dimension: 1.0 * length),
            ),
          ),
        );
        final image = await imageOf(tester, key);
        final bytes = (await tester.runAsync(() => image.toByteData()))!;
        double opacityAt(int x) =>
            bytes.getUint8((length ~/ 2 * length + x) * 4 + 3) / 255;
        // Half of a blurred edge is outside, and the middle of the first pixel is
        // half a pixel inside.
        final sigma = BoxShadow(blurRadius: radius).blurSigma;
        expect(opacityAt(0), closeTo(0.5 - 0.2 / sigma, 0.03),
            reason: '$radius');
        expect(opacityAt(length ~/ 2), lessThan(0.02), reason: '$radius');
      }
      debugDisableShadows = true;
    });

    testWidgets('an inner shadow of an outline that Flutter cannot cut out',
        (tester) async {
      const box = Rect.fromLTWH(0, 0, 100, 60);
      Path outline(Rect rect) => Path()
        ..cubicTo(50, 60, 10, 0, 50, 60)
        ..cubicTo(70, 30, 100, 60, 0, 40)
        ..close();
      if (!kIsWeb) {
        expect(
            () => Path.combine(PathOperation.difference,
                Path()..addRect(box.inflate(8)), outline(box)),
            throwsStateError);
      }
      await pumpCentered(
        tester,
        DecoratedShadowedShape(
          shape: UnknownShape(outline),
          insetShadows: const [BoxShadow(blurRadius: 4)],
          child: SizedBox.fromSize(size: box.size),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Material and ClipPath accept the shapes', (tester) async {
      for (final shape in sampleShapes().values) {
        await tester.pumpWidget(MaterialApp(
          home: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  shape: shape,
                  color: red,
                  elevation: 4,
                  clipBehavior: Clip.antiAlias,
                  child: const SizedBox(width: 80, height: 60),
                ),
                ClipPath(
                  clipper: ShapeBorderClipper(shape: shape),
                  child: const SizedBox(width: 80, height: 60),
                ),
              ],
            ),
          ),
        ));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Material and Card morph them', (tester) async {
      Widget page(ShapeBorder shape) => MaterialApp(
            home: Column(children: [
              Expanded(child: Material(shape: shape)),
              Expanded(child: Card(shape: shape)),
            ]),
          );
      await tester.pumpWidget(page(const CircleShapeBorder()));
      await tester.pumpWidget(page(const StarShapeBorder()));
      await tester.pump(const Duration(milliseconds: 100));
      final shapes = tester
          .widgetList<PhysicalShape>(find.byType(PhysicalShape))
          .map((widget) => (widget.clipper as ShapeBorderClipper).shape)
          .whereType<MorphShapeBorder>()
          .toList();
      expect(shapes, hasLength(2));
      for (final shape in shapes) {
        expect(shape.begin, const CircleShapeBorder());
        expect(shape.end, const StarShapeBorder());
        expect(shape.t, inExclusiveRange(0, 1));
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('right to left', (tester) async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: DecoratedShadowedShape(
            shape: sampleShapes()['RoundedRectangle.borders'],
            shadows: shadows,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
    });
  });
}
