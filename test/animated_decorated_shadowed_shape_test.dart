import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'test_utils.dart';

Widget animated({
  ShapeBorder? shape,
  Decoration? decoration,
  List<BoxShadow>? shadows,
  List<BoxShadow>? insetShadows,
  MorphMethod? method,
  VoidCallback? onEnd,
  Size size = const Size(120, 90),
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: AnimatedDecoratedShadowedShape(
        duration: const Duration(milliseconds: 200),
        shape: shape,
        decoration: decoration,
        shadows: shadows,
        insetShadows: insetShadows,
        method: method,
        onEnd: onEnd,
        child: SizedBox.fromSize(size: size),
      ),
    ),
  );
}

DecoratedShadowedShape currentShape(WidgetTester tester) =>
    tester.widget<DecoratedShadowedShape>(find.byType(DecoratedShadowedShape));

Future<void> pumpThrough(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.takeException(), isNull);
  }
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('animates between shapes, decorations and shadows',
      (tester) async {
    var ended = 0;
    await tester.pumpWidget(animated(
      shape: const RectangleShapeBorder(side: solidBorder),
      decoration: const BoxDecoration(color: red),
      shadows: const [ShapeShadow(blurRadius: 3)],
      insetShadows: const [ShapeShadow(color: blue, spreadRadius: 2)],
      onEnd: () => ended++,
    ));
    expect(tester.takeException(), isNull);
    expect(currentShape(tester).shape,
        const RectangleShapeBorder(side: solidBorder));

    await tester.pump(const Duration(milliseconds: 10));
    await tester.pumpWidget(animated(
      shape: sampleShapes()['RoundedRectangle.borders'],
      decoration: const BoxDecoration(gradient: linearGradient),
      shadows: const [
        ShapeShadow(blurRadius: 6, offset: Offset(2, 2)),
        ShapeShadow(gradient: radialGradient, spreadRadius: 4),
      ],
      insetShadows: const [],
      onEnd: () => ended++,
    ));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    final halfway = currentShape(tester).shape as MorphShapeBorder;
    expect(halfway.t, closeTo(0.5, 0.01));
    expect(halfway.end, sampleShapes()['RoundedRectangle.borders']);
    await pumpThrough(tester);
    expect(ended, 1);

    expect(
        currentShape(tester).shape, sampleShapes()['RoundedRectangle.borders']);
    expect(currentShape(tester).shadows!.length, 2);
    expect(currentShape(tester).insetShadows, isEmpty);
  });

  testWidgets('every morph method still compiles and animates', (tester) async {
    // ignore_for_file: deprecated_member_use_from_same_package
    for (final method in MorphMethod.values) {
      final tween = MorphableShapeBorderTween(
          begin: const StarShapeBorder(),
          end: const CircleShapeBorder(),
          method: method);
      expect(tween.method, method);
      expect(tween.lerp(0.5), isA<MorphShapeBorder>());
      await tester
          .pumpWidget(animated(shape: const StarShapeBorder(), method: method));
      await tester.pumpWidget(
          animated(shape: const CircleShapeBorder(), method: method));
      await pumpThrough(tester);
    }
  });

  testWidgets('works without a decoration, shape or shadows', (tester) async {
    await tester.pumpWidget(animated());
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(animated(shape: const CircleShapeBorder()));
    await pumpThrough(tester);
    await tester.pumpWidget(animated(
        shape: const CircleShapeBorder(),
        decoration: const BoxDecoration(color: green)));
    await pumpThrough(tester);
    await tester.pumpWidget(animated(shape: const CircleShapeBorder()));
    await pumpThrough(tester);
    await tester.pumpWidget(animated());
    await pumpThrough(tester);
  });

  testWidgets('animates the size of the child', (tester) async {
    await tester.pumpWidget(animated(
        shape: sampleShapes()['RoundedRectangle.borders'], size: Size.zero));
    await tester.pumpWidget(
        animated(shape: const StarShapeBorder(), size: const Size(200, 100)));
    await pumpThrough(tester);
    await tester.pumpWidget(
        animated(shape: const CircleShapeBorder(), size: Size.zero));
    await pumpThrough(tester);
  });

  testWidgets('rebuilding with an equal shape does not restart the animation',
      (tester) async {
    await tester.pumpWidget(animated(shape: const StarShapeBorder(corners: 6)));
    await tester.pumpAndSettle();
    final corners = int.parse('6');
    await tester.pumpWidget(animated(shape: StarShapeBorder(corners: corners)));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('rebuilding with equal shadows does not restart the animation',
      (tester) async {
    int ended = 0;
    Widget build(double blurRadius) => animated(
          shape: const CircleShapeBorder(),
          // Not constant, so these are different lists.
          shadows: [BoxShadow(blurRadius: blurRadius)],
          insetShadows: [BoxShadow(blurRadius: blurRadius)],
          onEnd: () => ended++,
        );
    await tester.pumpWidget(build(0));
    for (int i = 0; i < 12; i++) {
      await tester.pumpWidget(build(8));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(tester.hasRunningAnimations, isFalse);
    expect(ended, 1);
    expect(currentShape(tester).shadows!.single.blurRadius, 8);
  });

  testWidgets('taps go through where there is nothing', (tester) async {
    int behind = 0, inside = 0;
    Future<(int, int)> tapsWith({
      Decoration? decoration,
      List<BoxShadow>? shadows,
      List<BoxShadow>? insetShadows,
      Widget? child,
      required Offset at,
      required bool isAnimated,
    }) async {
      const shape = CircleShapeBorder(side: BorderSide(width: 2));
      behind = inside = 0;
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.square(
            dimension: 100,
            child: Stack(fit: StackFit.expand, children: [
              GestureDetector(
                  behavior: HitTestBehavior.opaque, onTap: () => behind++),
              isAnimated
                  ? AnimatedDecoratedShadowedShape(
                      duration: const Duration(milliseconds: 100),
                      shape: shape,
                      decoration: decoration,
                      shadows: shadows,
                      insetShadows: insetShadows,
                      child: child)
                  : DecoratedShadowedShape(
                      shape: shape,
                      decoration: decoration,
                      shadows: shadows,
                      insetShadows: insetShadows,
                      child: child),
            ]),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getRect(find.byType(Stack)).topLeft + at);
      return (behind, inside);
    }

    const red = BoxDecoration(color: Color(0xFFF44336));
    const corner = Offset(3, 3), middle = Offset(50, 50);
    final button = GestureDetector(
        behavior: HitTestBehavior.opaque, onTap: () => inside++);
    const shadows = [BoxShadow(blurRadius: 4)];
    for (final isAnimated in const [false, true]) {
      for (final (decoration, shadows, insetShadows, child, inTheMiddle) in [
        (null, null, null, null, (1, 0)),
        (null, const <BoxShadow>[], const <BoxShadow>[], null, (1, 0)),
        (red, null, null, null, (0, 0)),
        (null, shadows, null, null, (0, 0)),
        (null, null, shadows, null, (0, 0)),
        (null, null, null, button, (0, 1)),
        (red, shadows, shadows, button, (0, 1)),
      ]) {
        Future<(int, int)> tapsAt(Offset position) => tapsWith(
            at: position,
            decoration: decoration,
            shadows: shadows,
            insetShadows: insetShadows,
            child: child,
            isAnimated: isAnimated);
        expect(await tapsAt(corner), (1, 0));
        expect(await tapsAt(middle), inTheMiddle);
      }
    }
  });

  testWidgets('animates the shadows one by one', (tester) async {
    Future<void> pump(List<BoxShadow>? shadows, List<BoxShadow>? inset) =>
        tester.pumpWidget(animated(
            shape: const CircleShapeBorder(),
            shadows: shadows,
            insetShadows: inset));
    // Shadows of Flutter work as well.
    await pump(const [BoxShadow(blurRadius: 2), BoxShadow(color: red)],
        const [BoxShadow(blurRadius: 8)]);
    await pump(const [ShapeShadow(blurRadius: 4)], null);
    await tester.pump(const Duration(milliseconds: 100));
    final DecoratedShadowedShape(:shadows!, :insetShadows!) =
        currentShape(tester);
    expect(shadows, hasLength(2));
    expect(shadows[0].blurRadius, 3);
    expect(shadows[1].color, red);
    expect(insetShadows.single.blurRadius, 4);
    await tester.pumpAndSettle();
    expect(
        currentShape(tester).shadows!.first, const ShapeShadow(blurRadius: 4));
  });

  testWidgets('the child keeps its state when options come and go',
      (tester) async {
    int built = 0;
    final child = _Counter(onInit: () => built++);
    Widget shape({
      ShapeBorder? shape,
      Decoration? decoration,
      List<BoxShadow>? shadows,
      List<BoxShadow>? insetShadows,
    }) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: AnimatedDecoratedShadowedShape(
              duration: const Duration(milliseconds: 100),
              shape: shape,
              decoration: decoration,
              shadows: shadows,
              insetShadows: insetShadows,
              child: child,
            ),
          ),
        );
    const shadows = [BoxShadow(blurRadius: 3)];
    for (final widget in [
      shape(),
      shape(shape: const CircleShapeBorder()),
      shape(shape: const StarShapeBorder(side: solidBorder)),
      shape(decoration: const BoxDecoration(color: red)),
      shape(shadows: shadows),
      shape(insetShadows: shadows),
      shape(
          shape: const RoundedRectangleBorder(),
          decoration: const BoxDecoration(color: red),
          shadows: shadows,
          insetShadows: shadows),
      shape(),
    ]) {
      await tester.pumpWidget(widget);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(built, 1);
  });

  testWidgets('follows the text direction', (tester) async {
    const shape = RectangleShapeBorder(
        borderRadius:
            BorderRadiusDirectional.only(topStart: Radius.circular(40)));
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(Directionality(
        textDirection: direction,
        child: const Center(
          child: DecoratedShadowedShape(
            shape: shape,
            decoration: BoxDecoration(color: red),
            shadows: [BoxShadow(blurRadius: 3)],
            insetShadows: [BoxShadow(blurRadius: 3)],
            child:
                ColoredBox(color: blue, child: SizedBox(width: 90, height: 90)),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      final box = tester.getRect(find.byType(ColoredBox));
      final (round, sharp) = direction == TextDirection.ltr
          ? (
              box.topLeft + const Offset(4, 4),
              box.topRight - const Offset(4, -4)
            )
          : (
              box.topRight - const Offset(4, -4),
              box.topLeft + const Offset(4, 4)
            );
      bool hits(Offset position) {
        final result = tester.hitTestOnBinding(position);
        final target = tester.renderObject(find.byType(ColoredBox));
        return result.path.any((entry) => entry.target == target);
      }

      expect(hits(round), isFalse);
      expect(hits(sharp), isTrue);
    }
  });
}

class _Counter extends StatefulWidget {
  const _Counter({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 50, height: 50);
}
