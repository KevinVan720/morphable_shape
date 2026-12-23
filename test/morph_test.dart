import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'test_utils.dart';

Map<String, List<MorphableShapeBorder>> morphPairs() {
  final shapes = sampleShapes();
  return {
    'rectangle -> circle': [
      const RectangleShapeBorder(),
      const CircleShapeBorder(),
    ],
    'rounded rectangle with borders -> star': [
      shapes['RoundedRectangle.borders']!,
      shapes['Star.concave']!,
    ],
    'circle with border -> rounded rectangle with borders': [
      shapes['Circle.border']!,
      shapes['RoundedRectangle.borders']!,
    ],
    'rounded rectangle -> rounded rectangle': [
      shapes['RoundedRectangle.borders']!,
      shapes['RoundedRectangle.circular100']!,
    ],
    'rectangle -> rounded rectangle': [
      shapes['Rectangle.straight']!,
      shapes['RoundedRectangle.hugeBorder']!,
    ],
    'polygon -> star': [
      const PolygonShapeBorder(sides: 5),
      shapes['Star.rounded']!,
    ],
    'polygon -> polygon': [
      shapes['Polygon.cutout']!,
      shapes['Polygon.rounded']!,
    ],
    'arc -> arrow': [shapes['Arc.top.in']!, shapes['Arrow.left']!],
    'bubble -> triangle': [shapes['Bubble.right']!, shapes['Triangle.custom']!],
    'trapezoid -> path': [shapes['Trapezoid.top']!, shapes['Path.border']!],
    'star (many points) -> rectangle': [
      const StarShapeBorder(corners: 12, insetStyle: CornerStyle.concave),
      const RectangleShapeBorder(),
    ],
    'star -> star': [
      const StarShapeBorder(corners: 5),
      const StarShapeBorder(corners: 5, cornerStyle: CornerStyle.cutout),
    ],
  };
}

Rect boundsOf(ShapeBorder shape, Rect rect) =>
    shape.getOuterPath(rect).getBounds();

void main() {
  group('MorphableShapeBorderTween', () {
    for (final pair in morphPairs().entries) {
      test(pair.key, () {
        final begin = pair.value[0];
        final end = pair.value[1];
        final tween = MorphableShapeBorderTween(begin: begin, end: end);

        for (final size in sampleSizes) {
          final rect = Offset.zero & size;
          for (final t in const [0.0, 0.25, 0.5, 1.0]) {
            final shape = tween.lerp(t)!;
            expectNodesWithin(shape.generateOuterDynamicPath(rect), rect,
                tolerance: 0.5);
            final bounds = boundsOf(shape, rect);
            for (final bounds in [
              bounds,
              shape.getInnerPath(rect).getBounds(),
            ]) {
              expect(rect.inflate(0.5).contains(bounds.topLeft), isTrue);
              expect(rect.inflate(0.5).contains(bounds.bottomRight), isTrue);
            }

            paintShape(shape, rect);
            paintShape(shape, rect.shift(const Offset(31, 17)));
            expect(boundsOf(shape, rect.shift(const Offset(31, 17))),
                rectCloseTo(bounds.shift(const Offset(31, 17)), epsilon: 1e-3));
          }

          expect(boundsOf(tween.lerp(0)!, rect),
              rectCloseTo(boundsOf(begin, rect), epsilon: 1));
          expect(boundsOf(tween.lerp(1)!, rect),
              rectCloseTo(boundsOf(end, rect), epsilon: 1));
        }

        // empty rects must not break the morph data either
        final shape = tween.lerp(0.5)!;
        for (final rect in const [
          Rect.zero,
          Rect.fromLTWH(3, 4, 100, 0),
          Rect.fromLTWH(3, 4, 0, 100),
        ]) {
          shape.getOuterPath(rect);
          shape.getInnerPath(rect);
          paintShape(shape, rect);
        }
        final rect = const Offset(0, 0) & sampleSizes.first;
        expect(boundsOf(tween.lerp(0)!, rect),
            rectCloseTo(boundsOf(begin, rect), epsilon: 1));
      });
    }

    test('lerps the dimensions', () {
      final tween = MorphableShapeBorderTween(
        begin: const CircleShapeBorder(side: DynamicBorderSide(width: 10)),
        end: const RoundedRectangleShapeBorder(
            borderSides:
                RectangleBorderSides.only(top: DynamicBorderSide(width: 20))),
      );
      expect(tween.lerp(0)!.dimensions, const EdgeInsets.all(10));
      expect(tween.lerp(0.5)!.dimensions,
          const EdgeInsets.only(left: 5, top: 15, right: 5, bottom: 5));
      expect(tween.lerp(1)!.dimensions, const EdgeInsets.only(top: 20));
    });

    test('null ends morph from and to a rectangle', () {
      expect(MorphableShapeBorderTween().lerp(0.5), isNull);
      const rect = Rect.fromLTWH(0, 0, 100, 100);

      final fromNull =
          MorphableShapeBorderTween(end: const CircleShapeBorder());
      expect(boundsOf(fromNull.transform(0)!, rect), rectCloseTo(rect));
      expect(
          fromNull
              .transform(1)!
              .getOuterPath(rect)
              .contains(const Offset(3, 3)),
          isFalse);
      expect(
          fromNull
              .transform(0)!
              .getOuterPath(rect)
              .contains(const Offset(3, 3)),
          isTrue);

      final toNull =
          MorphableShapeBorderTween(begin: const CircleShapeBorder());
      expect(
          toNull.transform(0)!.getOuterPath(rect).contains(const Offset(3, 3)),
          isFalse);
      expect(
          toNull.transform(1)!.getOuterPath(rect).contains(const Offset(3, 3)),
          isTrue);
    });

    test('morphing a shape into itself keeps the shape', () {
      for (final shape in sampleShapes().values) {
        final tween = MorphableShapeBorderTween(begin: shape, end: shape);
        const rect = Rect.fromLTWH(0, 0, 120, 80);
        expect(boundsOf(tween.lerp(0.5)!, rect),
            rectCloseTo(boundsOf(shape, rect), epsilon: 0.5));
      }
    });
  });

  group('MorphShapeBorder', () {
    test('can be used without a tween', () {
      const shape = MorphShapeBorder(
        begin: RectangleShapeBorder(),
        end: StarShapeBorder(),
        t: 0.5,
      );
      const rect = Rect.fromLTWH(0, 0, 100, 100);
      expect(rect.inflate(0.5).contains(boundsOf(shape, rect).topLeft), isTrue);
      paintShape(shape, rect);
    });

    test('can not be saved', () {
      const shape = MorphShapeBorder(
          begin: RectangleShapeBorder(), end: CircleShapeBorder(), t: 0.5);
      expect(shape.toJson(), isEmpty);
      expect(parseMorphableShapeBorder(shape.toJson()), isNull);
    });

    test('can be scaled', () {
      const begin = RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
          borderSides: RectangleBorderSides.only(top: solidBorder));
      const end = StadiumBorder(side: BorderSide(width: 2));
      const shape = MorphShapeBorder(begin: begin, end: end, t: 0.5);
      expect(
          shape.scale(0.5),
          MorphShapeBorder(
              begin: begin.scale(0.5), end: end.scale(0.5), t: 0.5));
      expect(shape.copyWith(side: solidBorder).scale(0.5).side,
          solidBorder.scale(0.5));
    });

    test('lerps border colors and gradients', () {
      const begin = RoundedRectangleShapeBorder(
          borderSides: RectangleBorderSides.all(
              DynamicBorderSide(width: 10, color: red)));
      const end = RoundedRectangleShapeBorder(
          borderSides: RectangleBorderSides.all(
              DynamicBorderSide(width: 10, gradient: linearGradient)));
      final tween = MorphableShapeBorderTween(begin: begin, end: end);
      for (final t in const [0.0, 0.3, 0.7, 1.0]) {
        paintShape(tween.lerp(t)!, const Rect.fromLTWH(10, 10, 100, 100));
      }
      final outlined = MorphableShapeBorderTween(
        begin: const CircleShapeBorder(
            side: DynamicBorderSide(width: 4, gradient: radialGradient)),
        end: const StarShapeBorder(
            side: DynamicBorderSide(width: 2, gradient: sweepGradient)),
      );
      for (final t in const [0.0, 0.3, 0.7, 1.0]) {
        paintShape(outlined.lerp(t)!, const Rect.fromLTWH(10, 10, 100, 100));
      }
    });
  });
}
