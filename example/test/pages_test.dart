import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_shape_editor/layout.dart';
import 'package:flutter_shape_editor/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

/// Taps all widgets that [finder] finds. After each of them it waits for some
/// [frames], or until nothing moves any more.
Future<void> tapAll(WidgetTester tester, Finder finder, {int? frames}) async {
  for (int i = 0; i < finder.evaluate().length; i++) {
    await tester.ensureVisible(finder.at(i));
    await tester.pump();
    await tester.tap(finder.at(i));
    if (frames == null) await tester.pumpAndSettle();
    for (int j = 0; j < (frames ?? 0); j++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  for (final (name, size, textScale) in const [
    ('phone', Size(390, 844), 1.0),
    ('small phone with large text', Size(320, 568), 2.0),
    ('desktop', Size(1280, 800), 1.0),
  ]) {
    for (final brightness in Brightness.values) {
      group('On a $name, ${brightness.name}:', () {
        Future<void> open(WidgetTester tester, [String? page]) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = textScale;
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          await tester.pumpWidget(const ExampleApp());
          final context = tester.element(find.byType(HomePage));
          expect(Theme.of(context).brightness, brightness);
          if (page == null) return;
          await tapAll(tester, find.text(page));
          expect(find.widgetWithText(AppBar, page), findsOneWidget);
        }

        testWidgets('the shape on the home page morphs', (tester) async {
          await open(tester);
          for (int i = 0; i < 10; i++) {
            // Every second morph isn't over yet when the next one starts.
            await tapAll(tester, find.text('Tap me'), frames: i.isEven ? 7 : 3);
          }
        });

        testWidgets('all shapes morph into each other', (tester) async {
          await open(tester, 'Shapes');
          final shapes = find.descendant(
              of: find.byType(ShapeGrid), matching: find.byType(IconButton));
          await tapAll(tester, shapes, frames: 4);
          // Now also back and forth, and with their points.
          await tapAll(tester, find.byType(Switch), frames: 1);
          await tapAll(tester, shapes, frames: 25);
        });

        testWidgets('the widgets change their shape', (tester) async {
          await open(tester, 'Widgets');
          await tapAll(tester, find.byType(ChoiceChip));
          await tapAll(tester, find.byType(FilledButton));
          final mouse =
              await tester.createGesture(kind: PointerDeviceKind.mouse);
          await mouse.addPointer();
          for (final text in ['Share', 'Add to cart']) {
            final button = find.ancestor(
                of: find.text(text), matching: find.byType(Material));
            ShapeBorder? shape() => tester.widget<Material>(button.first).shape;
            await tester.ensureVisible(button.first);
            await tester.pump();
            expect(shape(), isA<StadiumBorder>());
            await mouse.moveTo(tester.getCenter(find.text(text)));
            await tester.pumpAndSettle();
            expect(shape(), isA<RectangleShapeBorder>());
          }
        });

        testWidgets('the borders and shadows are drawn', (tester) async {
          await open(tester, 'Borders and shadows');
          expect(find.text('100 %'), findsOneWidget);
          final buttons = find.byType(IconButton);
          await tapAll(tester, buttons);
          await tapAll(tester, buttons);
        });

        testWidgets('the editor has four tabs', (tester) async {
          await open(tester, 'Editor');
          expect(find.byType(Tab), findsNWidgets(4));
          await tapAll(tester, find.byType(Tab));
        });
      });
    }
  }
}
