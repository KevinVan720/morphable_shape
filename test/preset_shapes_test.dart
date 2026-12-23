import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'preset_shapes.dart';
import 'test_utils.dart';

void main() {
  for (final name in presetShapes(Size.zero).keys) {
    test('$name paints', () {
      for (final size in [...sampleSizes, Size.zero]) {
        final shape = presetShapes(size)[name]!;
        final rect = const Offset(12, 34) & size;
        final bounds = shape.getOuterPath(rect).getBounds();
        expect(rect.inflate(0.01).contains(bounds.topLeft), isTrue);
        expect(rect.inflate(0.01).contains(bounds.bottomRight), isTrue);
        paintShape(shape, rect);
      }
    });

    testWidgets('$name in widgets', (tester) async {
      const size = Size(100, 80);
      final shape = presetShapes(size)[name]!;
      await pumpCentered(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedShadowedShape(
              shape: shape,
              shadows: const [ShapeShadow(blurRadius: 4)],
              insetShadows: const [BoxShadow(color: red, blurRadius: 2)],
              decoration: const BoxDecoration(color: green),
              child: SizedBox.fromSize(size: size),
            ),
            Container(
              width: size.width,
              height: size.height,
              decoration: ShapeDecoration(shape: shape, color: blue),
            ),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }

  test('presets morph into each other', () {
    const size = Size(100, 100);
    final presets = presetShapes(size).values.toList();
    for (var i = 0; i < presets.length; i++) {
      final begin = presets[i];
      final end = presets[(i + 7) % presets.length];
      final tween = MorphableShapeBorderTween(begin: begin, end: end);
      for (final t in const [0.0, 0.5, 1.0]) {
        final shape = tween.lerp(t)!;
        paintShape(shape, Offset.zero & size);
      }
    }
  });
}
