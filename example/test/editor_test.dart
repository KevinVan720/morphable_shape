import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_shape_editor/editor/editor_page.dart';
import 'package:flutter_shape_editor/editor/fields.dart';
import 'package:flutter_shape_editor/editor/shape_canvas.dart';
import 'package:flutter_shape_editor/presets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

const border = DynamicBorderSide(
    width: 8, gradient: LinearGradient(colors: [Colors.white, Colors.black]));

/// One shape of each kind.
final shapes = <MorphableShapeBorder>[
  const ArcShapeBorder(side: border),
  const ArrowShapeBorder(edge: ShapeSide.left, side: border),
  const BubbleShapeBorder(side: border),
  const CircleShapeBorder(side: border),
  const PolygonShapeBorder(side: border),
  const RectangleShapeBorder(side: border),
  const RoundedRectangleShapeBorder(
      borderSides: RectangleBorderSides.only(top: border, left: border)),
  const StarShapeBorder(side: border),
  const TrapezoidShapeBorder(side: border),
  const TriangleShapeBorder(side: border),
  heart.copyWith(side: border),
];

Future<void> open(WidgetTester tester, MorphableShapeBorder shape,
    {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: EditorPage(shape: shape)));
}

ShapeCanvas canvasOf(WidgetTester tester) =>
    tester.widget(find.byType(ShapeCanvas));

/// Everything that can be changed.
Object stateOf(WidgetTester tester) {
  final ShapeCanvas(:shape, :size, :grid) = canvasOf(tester);
  return (shape, size, grid);
}

/// The marks on the canvas: one for each handle, and four at the corners.
final marks = find.descendant(
    of: find.byType(ShapeCanvas), matching: find.byType(MouseRegion));

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Drags what is at the point [from] of the box.
Future<void> drag(WidgetTester tester, Offset from, Offset to) async {
  final box = tester.getRect(find.byType(FittedBox).first);
  final zoom = box.width / canvasOf(tester).size.width;
  await tester.dragFrom(box.topLeft + from * zoom, (to - from) * zoom);
  await tester.pumpAndSettle();
}

/// The shape is still the same after it was saved and loaded.
void expectSaved(WidgetTester tester) {
  final shape = canvasOf(tester).shape;
  final json = jsonDecode(jsonEncode(shape.toJson()));
  expect(parseMorphableShapeBorder(json as Map<String, dynamic>), shape);
}

void main() {
  for (final shape in shapes) {
    final kind = shape.toJson()['type'];

    testWidgets('every handle of a $kind can be dragged', (tester) async {
      await open(tester, shape);
      final count = marks.evaluate().length;
      for (int i = 0; i < count; i++) {
        // Some handles are at the end of their range, and only move one way.
        final results = <Object>{};
        for (final way in const [
          Offset.zero,
          Offset(23, 17),
          Offset(-60, -40)
        ]) {
          await tester.dragFrom(tester.getCenter(marks.at(i)), way);
          await tester.pumpAndSettle();
          results.add(stateOf(tester));
          expectSaved(tester);
        }
        expect(results.length, greaterThan(1), reason: 'handle $i');
      }
    });

    testWidgets('every value of a $kind can be changed', (tester) async {
      await open(tester, shape);
      if (shape is PathShapeBorder) await tap(tester, marks.first);

      /// Uses all inputs of this type, and checks that each does something.
      Future<void> useAll(
          Type type, Future<void> Function(Finder input, int index) use) async {
        for (int i = 0; i < find.byType(type).evaluate().length; i++) {
          final before = stateOf(tester);
          final input = find.byType(type).at(i);
          await tester.ensureVisible(input);
          await tester.pumpAndSettle();
          await use(input, i);
          await tester.pumpAndSettle();
          expect(stateOf(tester), isNot(before), reason: '$type $i');
          expectSaved(tester);
        }
      }

      // The first tab comes last, because it makes the box very small.
      for (final tab in ['Shape', 'Border', 'Basic']) {
        await tap(tester, find.text(tab));
        await useAll(Switch, (input, _) => tester.tap(input));
        await useAll(Switch, (input, _) => tester.tap(input));
        await useAll(DropdownButton<Object>, (input, _) async {
          await tap(tester, input);
          final choice = find.byType(DropdownMenuItem<Object>).last;
          await tester.ensureVisible(choice);
          await tester.pumpAndSettle();
          // The ink around it receives the tap.
          await tester.tap(choice, warnIfMissed: false);
        });
        await useAll(Slider,
            (input, index) => tester.drag(input, Offset(20.0 + 4 * index, 0)));
        await useAll(NumberInput,
            (input, index) => tester.enterText(input, '0.${index + 1}'));
      }
    });
  }

  testWidgets('the points of a path can be changed', (tester) async {
    await open(tester, const RectangleShapeBorder());
    DynamicPath path() => (canvasOf(tester).shape as PathShapeBorder).path;
    List<Offset> positions() =>
        [for (final node in path().nodes) node.position];

    await tap(tester, find.text('Shape'));
    await tap(tester, find.text('Turn into a path'));
    const corners = [Offset(280, 280), Offset(0, 280), Offset.zero];
    expect(positions(), const [Offset(280, 0), ...corners]);

    // Move a point. This also selects it.
    await drag(tester, const Offset(280, 0), const Offset(200, 80));
    expect(positions(), const [Offset(200, 80), ...corners]);

    // Add another one between it and the next one.
    await drag(tester, const Offset(240, 180), const Offset(260, 160));
    expect(positions(), const [Offset(200, 80), Offset(260, 160), ...corners]);

    // Make a curve. The control point is still on the line to the next point.
    final control = path().getNodeWithControlPoints(1).next!;
    await drag(tester, control, const Offset(200, 200));
    expect(path().nodes[1].next, const Offset(200, 200));
    expectSaved(tester);

    // Remove the control point, and then the point itself.
    await tap(tester, find.byTooltip('Remove').last);
    expect(path().nodes[1].next, null);
    await tap(tester, find.byTooltip('Remove').first);
    expect(positions(), const [Offset(200, 80), ...corners]);
  });

  testWidgets('the arrow of a bubble can be made straight again',
      (tester) async {
    await open(tester, const BubbleShapeBorder(arrowOffset: 10));
    await tap(tester, find.text('Shape'));
    expect(find.byTooltip('Remove'), findsNothing);
    // The center of the arrow moves its tip too, but not the other way around.
    await drag(tester, const Offset(150, 268), const Offset(94, 268));
    const straight =
        BubbleShapeBorder(arrowCenterFraction: 0.3, arrowOffset: 10);
    expect(canvasOf(tester).shape, straight);
    await drag(tester, const Offset(94, 280), const Offset(234, 280));
    expect(
        canvasOf(tester).shape,
        const BubbleShapeBorder(
            arrowCenterFraction: 0.3, arrowHeadFraction: 0.8, arrowOffset: 10));
    await tap(tester, find.byTooltip('Remove'));
    expect(canvasOf(tester).shape, straight);
  });

  testWidgets('a handle snaps to the grid', (tester) async {
    await open(tester, const BubbleShapeBorder());
    await tester.enterText(find.byType(NumberInput).last, '30');
    await tester.pumpAndSettle();
    expect(find.byType(GridPaper), findsOneWidget);
    await drag(tester, const Offset(140, 280), const Offset(233, 280));
    // This is 240 of 280 pixels.
    expect(canvasOf(tester).shape,
        const BubbleShapeBorder(arrowHeadFraction: 0.857));
  });

  testWidgets('a number can be typed', (tester) async {
    await open(tester, const CircleShapeBorder(side: BorderSide(width: 8)));
    await tap(tester, find.text('Border'));
    for (final (text, width) in const [
      ('2,5', 2.5),
      ('1.5', 1.5),
      ('', 1.5),
      ('x', 1.5),
      ('500', 40.0),
    ]) {
      await tester.enterText(find.byType(NumberInput).first, text);
      await tester.pump();
      expect(canvasOf(tester).shape.side.width, width, reason: text);
    }
    // The text is corrected as soon as something else is tapped.
    expect(find.text('500'), findsOneWidget);
    await tester.tap(find.byType(TabBar));
    await tester.pumpAndSettle();
    expect(find.text('500'), findsNothing);
  });

  testWidgets('a shape morphs into another one and back', (tester) async {
    await open(tester, const CircleShapeBorder());
    await tester.tap(find.text('Morph'));
    await tester.pump(const Duration(seconds: 1));

    Future<void> waitFor(MorphableShapeBorder expected) async {
      final container = find.byWidgetPredicate((widget) => switch (widget) {
            DecoratedBox(decoration: ShapeDecoration(:final shape)) =>
              shape == expected,
            _ => false,
          });
      final large =
          find.descendant(of: find.byType(FittedBox), matching: container);
      for (int i = 0; i < 30 && large.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(large, findsOneWidget);
    }

    final star = presets(const Size(280, 280))['Star']!;
    await waitFor(star);
    await waitFor(const CircleShapeBorder());
    await waitFor(star);
  });

  testWidgets('the code can be copied', (tester) async {
    Object? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments;
      return null;
    });
    await open(tester, const StarShapeBorder(corners: 6));
    await tap(tester, find.text('Code'));
    await tap(tester, find.byTooltip('Copy').first);
    expect(copied, {'text': 'StarShapeBorder(corners: 6)'});
    expect(find.text('Dart code copied'), findsOneWidget);
  });
}
