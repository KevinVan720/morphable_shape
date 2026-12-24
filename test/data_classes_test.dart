import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'test_utils.dart';

void main() {
  group('DynamicBorderSide', () {
    test('defaults', () {
      const side = DynamicBorderSide();
      expect(side.color, const Color(0xFF000000));
      expect(side.width, 1.0);
      expect(side.style, BorderStyle.solid);
      expect(side.strokeAlign, BorderSide.strokeAlignInside);
      expect(side.gradient, isNull);
      expect(side.beginFraction, 0);
      expect(side.endFraction, 1);
      expect(side.shiftFraction, 0);
      expect(side.isWhole, isTrue);
      expect(side.strokeJoin, StrokeJoin.miter);
      expect(side.strokeCap, StrokeCap.butt);
      expect(DynamicBorderSide.none.style, BorderStyle.none);
      expect(DynamicBorderSide.none.width, 0);
    });

    test('lerp at the ends returns the ends', () {
      expect(DynamicBorderSide.lerp(solidBorder, gradientBorder, 0),
          same(solidBorder));
      expect(DynamicBorderSide.lerp(solidBorder, gradientBorder, 1),
          same(gradientBorder));
    });

    test('lerp between solid sides', () {
      final side = DynamicBorderSide.lerp(
          solidBorder, const DynamicBorderSide(width: 8, color: blue), 0.5);
      expect(side.width, 6);
      expect(side.color, Color.lerp(red, blue, 0.5));
      expect(side.style, BorderStyle.solid);
      expect(side.isWhole, isTrue);
    });

    test('lerp between partial sides', () {
      final side = DynamicBorderSide.lerp(solidBorder, partialBorder, 0.5);
      expect(side.beginFraction, closeTo(0.05, 1e-9));
      expect(side.endFraction, closeTo(0.8, 1e-9));
      expect(side.shiftFraction, closeTo(0.1, 1e-9));
      expect(side.isWhole, isFalse);
      expect(side.strokeCap, StrokeCap.round);
      expect(side.strokeJoin, StrokeJoin.round);
    });

    test('lerp with the sides of Flutter', () {
      const plain = BorderSide(width: 2, color: blue, strokeAlign: 1);
      expect(DynamicBorderSide.fromBorderSide(solidBorder), same(solidBorder));
      final own = DynamicBorderSide.fromBorderSide(plain);
      expect(
          own, const DynamicBorderSide(width: 2, color: blue, strokeAlign: 1));
      expect(DynamicBorderSide.lerp(plain, solidBorder, 0), own);
      final side = DynamicBorderSide.lerp(solidBorder, plain, 0.25);
      expect(side.width, 3.5);
      expect(side.strokeAlign, -0.5);
    });

    test('lerp does not mix in a color that nobody can see', () {
      const white = BorderSide(color: Color(0xFFFFFFFF));
      const nothing = BorderSide(color: Color(0x00000000));
      for (final t in [0.1, 0.5, 0.9]) {
        expect(DynamicBorderSide.lerp(nothing, white, t).color,
            looksLike(const Color(0xFFFFFFFF).withValues(alpha: t)));
        expect(DynamicBorderSide.lerp(white, nothing, t).color,
            looksLike(const Color(0xFFFFFFFF).withValues(alpha: 1 - t)));
      }
      // The more opaque one counts more.
      final red25 = BorderSide(color: red.withValues(alpha: 0.25));
      expect(
          DynamicBorderSide.lerp(red25, const BorderSide(color: blue), 0.5)
              .color,
          looksLike(Color.lerp(red, blue, 0.8)!.withValues(alpha: 0.625)));
      // Curves can overshoot.
      expect(DynamicBorderSide.lerp(nothing, white, 1.2).color,
          looksLike(const Color(0xFFFFFFFF)));
      expect(DynamicBorderSide.lerp(nothing, white, -0.2).color.a, 0);
      expect(DynamicBorderSide.lerp(nothing, nothing, 0.5).color.a, 0);
    });

    test('lerp does not go too far in a curve that overshoots', () {
      const outside = DynamicBorderSide(
          strokeAlign: BorderSide.strokeAlignOutside, beginFraction: 0.5);
      for (final t in const [-0.2, 1.2]) {
        final side = DynamicBorderSide.lerp(solidBorder, outside, t);
        expect(side.strokeAlign, t < 0 ? -1 : 1);
        expect(side.beginFraction, t < 0 ? 0 : closeTo(0.6, 1e-9));
        expect(side.endFraction, 1);
      }
      const thin = DynamicBorderSide(width: 0.1);
      expect(DynamicBorderSide.lerp(solidBorder, thin, 1.2),
          DynamicBorderSide.none);
    });

    test('fractions have to be fractions', () {
      for (final (value, result) in _fractions) {
        for (final side in <BorderSide Function()>[
          () => DynamicBorderSide(beginFraction: value),
          () => DynamicBorderSide(endFraction: value),
          () => partialBorder.copyWith(shiftFraction: value),
        ]) {
          expect(side, result, reason: '$value');
        }
      }
    });

    test('goes all the way around, no matter where it begins', () {
      expect(const DynamicBorderSide(shiftFraction: 0.3).isWhole, isTrue);
      expect(const DynamicBorderSide(beginFraction: 1, endFraction: 0).isWhole,
          isTrue);
      expect(const DynamicBorderSide(beginFraction: 0.5).isWhole, isFalse);
    });

    test('lerp from no side fades the color', () {
      final side = DynamicBorderSide.lerp(DynamicBorderSide.none,
          const DynamicBorderSide(width: 10, color: red), 0.5);
      expect(side.style, BorderStyle.solid);
      expect(side.width, 5);
      expect(side.color.a, closeTo(0.5, 0.01));
    });

    test('scale', () {
      final scaled = gradientBorder.scale(0.5);
      expect(scaled.width, 3);
      expect(scaled.style, BorderStyle.solid);
      expect(scaled.gradient, isNotNull);
      expect(solidBorder.scale(0).style, BorderStyle.none);
      expect(solidBorder.scale(-1).width, 0);
    });
  });

  test('fractions of shapes have to be fractions', () {
    const star = StarShapeBorder();
    const arrow = ArrowShapeBorder();
    const bubble = BubbleShapeBorder();
    for (final (value, result) in _fractions) {
      for (final shape in <ShapeBorder Function()>[
        () => star.copyWith(insetFraction: value),
        () => const TrapezoidShapeBorder().copyWith(insetFraction: value),
        () => arrow.copyWith(arrowHeightFraction: value),
        () => arrow.copyWith(tailWidthFraction: value),
        () => bubble.copyWith(arrowCenterFraction: value),
        () => bubble.copyWith(arrowHeadFraction: value),
      ]) {
        expect(shape, result, reason: '$value');
      }
    }
  });

  test('CornerStyle and ShapeSide', () {
    expect(CornerStyle.values, hasLength(4));
    expect([for (final side in ShapeSide.values) side.name],
        unorderedEquals(['top', 'right', 'bottom', 'left']));
  });

  group('RectangleBorderSides', () {
    const sides = RectangleBorderSides.only(
        top: solidBorder,
        right: outsideBorder,
        left: BorderSide(width: 2, color: blue));

    test('scale', () {
      final large = sides.scale(2);
      expect(large.top, solidBorder.copyWith(width: 8));
      expect(large.right, outsideBorder.copyWith(width: 10));
      expect(large.bottom.style, BorderStyle.none);
      expect(large.left, const BorderSide(width: 4, color: blue));
    });

    test('symmetric', () {
      const symmetric = RectangleBorderSides.symmetric(
          horizontal: solidBorder, vertical: outsideBorder);
      expect([symmetric.top, symmetric.bottom], everyElement(solidBorder));
      expect([symmetric.left, symmetric.right], everyElement(outsideBorder));
    });
  });

  test('a RoundedRectangleShapeBorder has one side or four', () {
    const four = RectangleBorderSides.only(
        right: outsideBorder, bottom: BorderSide(width: 3));
    const box = RoundedRectangleShapeBorder(side: solidBorder);
    expect(box.side, solidBorder);
    expect(box.borderSides, isNull);
    expect(box.dimensions, const EdgeInsets.all(4));
    final other = box.copyWith(borderSides: four);
    // The first one that is drawn, clockwise from the top.
    expect(other.side, outsideBorder);
    expect(other.dimensions, const EdgeInsets.only(right: 5, bottom: 3));
    expect(other.copyWith(borderRadius: BorderRadius.circular(3)).borderSides,
        four);
    // Flutter replaces the border of a button like this.
    expect(other.copyWith(side: gradientBorder),
        const RoundedRectangleShapeBorder(side: gradientBorder));
    expect(
        const RoundedRectangleShapeBorder(
                side: solidBorder, borderSides: RectangleBorderSides.only())
            .side,
        BorderSide.none);
  });

  group('ShapeShadow', () {
    test('fromBoxShadow', () {
      final shadow = ShapeShadow.fromBoxShadow(const BoxShadow(
          color: red,
          offset: Offset(1, 2),
          blurRadius: 3,
          spreadRadius: 4,
          blurStyle: BlurStyle.inner));
      expect(
          shadow,
          const ShapeShadow(
              color: red,
              offset: Offset(1, 2),
              blurRadius: 3,
              spreadRadius: 4,
              blurStyle: BlurStyle.inner));
    });

    test('scale', () {
      const shadow = ShapeShadow(
          offset: Offset(2, 4),
          blurRadius: 6,
          spreadRadius: 8,
          gradient: linearGradient);
      final scaled = shadow.scale(0.5);
      expect(scaled.offset, const Offset(1, 2));
      expect(scaled.blurRadius, 3);
      expect(scaled.spreadRadius, 4);
      expect(scaled.gradient, linearGradient);
      expect(shadow.scale(-1).blurRadius, 0);
    });

    test('lerp', () {
      expect(ShapeShadow.lerp(null, null, 0.5), isNull);
      const a = ShapeShadow(color: red, blurRadius: 2, spreadRadius: 2);
      const b = ShapeShadow(
          color: blue,
          blurRadius: 4,
          offset: Offset(4, 4),
          blurStyle: BlurStyle.outer);
      final middle = ShapeShadow.lerp(a, b, 0.5)!;
      expect(middle.blurRadius, 3);
      expect(middle.spreadRadius, 1);
      expect(middle.offset, const Offset(2, 2));
      expect(middle.color, Color.lerp(red, blue, 0.5));
      expect(ShapeShadow.lerp(a, b, 0.4)!.blurStyle, BlurStyle.normal);
      expect(ShapeShadow.lerp(a, b, 0.6)!.blurStyle, BlurStyle.outer);
      expect(ShapeShadow.lerp(null, b, 0.5)!.blurRadius, 2);
      expect(ShapeShadow.lerp(a, null, 0.5)!.blurRadius, 1);
    });

    test('lerp does not mix in a color that nobody can see', () {
      const nothing = BoxShadow(color: Color(0x00FFFFFF));
      expect(
          ShapeShadow.lerp(nothing, const BoxShadow(color: blue), 0.5)!.color,
          looksLike(blue.withValues(alpha: 0.5)));
    });

    test('lerp with the shadows of Flutter', () {
      const plain = BoxShadow(color: blue, blurRadius: 4, spreadRadius: 2);
      const other = ShapeShadow(color: blue, gradient: linearGradient);
      final middle = ShapeShadow.lerp(plain, other, 0.5)!;
      expect(middle.blurRadius, 2);
      expect(middle.spreadRadius, 1);
      expect(middle.gradient, isA<LinearGradient>());
      // Each color of the gradient is half way from the one of the shadow.
      expect(middle.gradient!.colors.first, Color.lerp(blue, red, 0.5));
      final list = ShapeShadow.lerpList(const [plain], const [other], 0.5)!;
      expect(list.single, middle);
    });

    test('lerpList', () {
      expect(ShapeShadow.lerpList(null, null, 0.5), isNull);
      final list = ShapeShadow.lerpList(const [ShapeShadow(blurRadius: 2)],
          const [ShapeShadow(blurRadius: 4), ShapeShadow(blurRadius: 8)], 0.5)!;
      expect(list.map((e) => e.blurRadius).toList(), [3, 4]);
      expect(
          ShapeShadow.lerpList(null, const [ShapeShadow(blurRadius: 4)], 0.25)!
              .single
              .blurRadius,
          1);
    });

    test('toPaint uses the color and blur style', () {
      const shadow =
          ShapeShadow(color: red, blurRadius: 4, blurStyle: BlurStyle.outer);
      // Paint stores the sigma as a float, compare with a filter that went
      // through a Paint as well.
      MaskFilter? blur(BlurStyle style) => (Paint()
            ..maskFilter =
                MaskFilter.blur(style, Shadow.convertRadiusToSigma(4)))
          .maskFilter;
      final paint = shadow.toPaint();
      expect(paint.color, red);
      expect(paint.maskFilter, blur(BlurStyle.outer));
      expect(const ShapeShadow(blurRadius: 4).toPaint().maskFilter,
          blur(BlurStyle.normal));
    });
  });
}

final Matcher _saysFraction = throwsA(isA<AssertionError>()
    .having((error) => error.message, 'message', contains('from 0 to 1')));

final _fractions = [
  for (final value in const [0.0, 1.0]) (value, returnsNormally),
  for (final value in const [-0.1, 1.1, 40.0]) (value, _saysFraction),
];
