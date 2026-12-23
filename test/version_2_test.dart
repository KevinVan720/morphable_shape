import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'test_utils.dart';

/// What apps have written for version 2 still compiles if its sizes are in pixels.
/// It looks the same too, except that a border is now inside of the shape.
void main() {
  test('sizes in pixels', () {
    const Length length = Length(2.5);
    expect(length, 2.5);
    expect(length * 2, 5);
    expect(12.toPXLength, 12);
    expect(1.5.toPXLength, 1.5);
  });

  test('corners', () {
    expect(
      RectangleShapeBorder(
        borderRadius:
            DynamicBorderRadius.all(DynamicRadius.circular(12.toPXLength)),
      ),
      const RectangleShapeBorder(
          borderRadius: BorderRadius.all(Radius.circular(12))),
    );
    expect(
      const RoundedRectangleShapeBorder(
        borderRadius: DynamicBorderRadius.only(
          topLeft: DynamicRadius.circular(Length(10)),
          bottomRight: DynamicRadius.elliptical(Length(20), Length(30)),
        ),
      ),
      const RoundedRectangleShapeBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(10),
          bottomRight: Radius.elliptical(20, 30),
        ),
      ),
    );
    expect(
      PolygonShapeBorder(sides: 6, cornerRadius: 20.toPXLength),
      const PolygonShapeBorder(sides: 6, cornerRadius: 20),
    );
    expect(
      const StarShapeBorder(
          corners: 5, cornerRadius: Length(2), insetRadius: Length(3)),
      const StarShapeBorder(corners: 5, cornerRadius: 2, insetRadius: 3),
    );
  });

  test('the corners of a bubble', () {
    expect(const BubbleShapeBorder(borderRadius: 12),
        const BubbleShapeBorder(cornerRadius: 12));
  });

  test('the border', () {
    final shapes = <MorphableShapeBorder>[
      const ArcShapeBorder(border: gradientBorder),
      const ArrowShapeBorder(border: gradientBorder),
      const BubbleShapeBorder(border: gradientBorder),
      const CircleShapeBorder(border: gradientBorder),
      PathShapeBorder(path: samplePath(), border: gradientBorder),
      const PolygonShapeBorder(border: gradientBorder),
      const RectangleShapeBorder(border: gradientBorder),
      const StarShapeBorder(border: gradientBorder),
      const TrapezoidShapeBorder(border: gradientBorder),
      const TriangleShapeBorder(border: gradientBorder),
    ];
    for (final shape in shapes) {
      expect(shape.side, gradientBorder);
      expect(shape, shape.copyWith(side: gradientBorder));
      expect(shape.copyWith(side: BorderSide.none).side, BorderSide.none);
    }
    // The rounded rectangle has always had four of them.
    expect(shapes, hasLength(defaultShapes().length - 1));
  });

  test('ways to morph', () {
    for (final method in MorphMethod.values) {
      final tween = MorphableShapeBorderTween(
        begin: const CircleShapeBorder(),
        end: const StarShapeBorder(),
        method: method,
      );
      expect(
        tween.lerp(0.5),
        MorphableShapeBorderTween(begin: tween.begin, end: tween.end).lerp(0.5),
      );
    }
  });
}
