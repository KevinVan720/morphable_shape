import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'test_utils.dart';

/// A shape that remembers the borders it was used with.
class _Watched extends MorphableShapeBorder {
  const _Watched({super.side});

  static final Set<BorderSide> sides = {};

  @override
  _Watched copyWith({BorderSide? side}) => _Watched(side: side ?? this.side);

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    sides.add(side);
    return const StarShapeBorder().generateOuterDynamicPath(rect);
  }

  @override
  Map<String, dynamic> toJson() => {'type': 'Watched'};
}

const _shape = _Watched();
const _side = BorderSide(color: red, width: 3);
const _states = WidgetStatePropertyAll<OutlinedBorder>(_shape);
const _sides = WidgetStatePropertyAll<BorderSide>(_side);
const _box = SizedBox(width: 80, height: 60);
const _label = Text('Label');

void _nothing([Object? value]) {}

/// The places that only take a shape.
final Map<String, Widget> _places = {
  'ShapeDecoration': const DecoratedBox(
      decoration: ShapeDecoration(shape: _shape, color: blue), child: _box),
  'Material': const Material(shape: _shape, color: blue, child: _box),
  'Card': const Card(shape: _shape, child: _box),
  'Dialog': const Dialog(shape: _shape, child: _box),
  'AlertDialog': const AlertDialog(shape: _shape, content: _box),
  'ListTile': const ListTile(shape: _shape, tileColor: blue, onTap: _nothing),
  'FloatingActionButton':
      const FloatingActionButton(shape: _shape, onPressed: _nothing),
  'InkWell': const InkWell(customBorder: _shape, onTap: _nothing, child: _box),
  'NavigationBar': NavigationBar(indicatorShape: _shape, destinations: const [
    NavigationDestination(icon: _label, label: 'A'),
    NavigationDestination(icon: _label, label: 'B'),
  ]),
  'RawScrollbar': RawScrollbar(
    shape: _shape,
    thumbVisibility: true,
    child: ListView(primary: true, children: const [SizedBox(height: 9000)]),
  ),
};

/// The places that take a shape and a border for it.
final Map<String, Widget> _placesWithSide = {
  'ButtonStyle': const FilledButton(
      style: ButtonStyle(shape: _states, side: _sides),
      onPressed: _nothing,
      child: _label),
  'FilledButton': FilledButton(
      style: FilledButton.styleFrom(shape: _shape, side: _side),
      onPressed: _nothing,
      child: _label),
  'OutlinedButton': OutlinedButton(
      style: OutlinedButton.styleFrom(shape: _shape, side: _side),
      onPressed: _nothing,
      child: _label),
  'TextButton': TextButton(
      style: TextButton.styleFrom(shape: _shape, side: _side),
      onPressed: _nothing,
      child: _label),
  'IconButton': IconButton(
      style: IconButton.styleFrom(shape: _shape, side: _side),
      onPressed: _nothing,
      icon: _label),
  'SegmentedButton': SegmentedButton<int>(
    style: SegmentedButton.styleFrom(shape: _shape, side: _side),
    segments: const [
      ButtonSegment(value: 1, label: _label),
      ButtonSegment(value: 2, label: _label),
    ],
    selected: const {1},
    onSelectionChanged: _nothing,
  ),
  'Chip': const Chip(shape: _shape, side: _side, label: _label),
  'ChoiceChip': const ChoiceChip(
      shape: _shape,
      side: _side,
      selected: true,
      onSelected: _nothing,
      label: _label),
  'Checkbox': const Checkbox(
      shape: _shape, side: _side, value: false, onChanged: _nothing),
  'MenuBar': const MenuBar(
      style: MenuStyle(shape: _states, side: _sides),
      children: [MenuItemButton(onPressed: _nothing, child: _label)]),
  'SearchBar': const SearchBar(shape: _states, side: _sides),
};

void main() {
  Widget page(Widget child) =>
      MaterialApp(home: Scaffold(body: Center(child: child)));

  setUp(_Watched.sides.clear);

  group('Flutter draws the shape of:', () {
    for (final MapEntry(key: name, value: widget)
        in {..._places, ..._placesWithSide}.entries) {
      testWidgets(name, (tester) async {
        await tester.pumpWidget(page(widget));
        // Some of them only use it for what is drawn while they are pressed.
        final press =
            await tester.startGesture(tester.getCenter(find.byWidget(widget)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(_Watched.sides,
            _placesWithSide.containsKey(name) ? contains(_side) : isNotEmpty);
        expect(tester.takeException(), isNull);
        await press.up();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('PopupMenuButton', (tester) async {
      await tester.pumpWidget(page(PopupMenuButton<int>(
        shape: _shape,
        itemBuilder: (context) => const [PopupMenuItem(child: _label)],
      )));
      await tester.tap(find.byType(PopupMenuButton<int>));
      await tester.pumpAndSettle();
      expect(_Watched.sides, isNotEmpty);
    });

    testWidgets('SnackBar', (tester) async {
      await tester.pumpWidget(page(_label));
      ScaffoldMessenger.of(tester.element(find.text('Label')))
          .showSnackBar(const SnackBar(
        shape: _shape,
        behavior: SnackBarBehavior.floating,
        content: _box,
      ));
      await tester.pumpAndSettle();
      expect(_Watched.sides, isNotEmpty);
    });
  });

  group('Flutter morphs the shape of', () {
    /// The shape that a button has now.
    ShapeBorder shapeOf(WidgetTester tester) {
      final clip = tester.widget<PhysicalShape>(find.descendant(
          of: find.byType(FilledButton), matching: find.byType(PhysicalShape)));
      return (clip.clipper as ShapeBorderClipper).shape;
    }

    testWidgets('a button that is pressed', (tester) async {
      await tester.pumpWidget(page(FilledButton(
        style: ButtonStyle(
          side: _sides,
          shape: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.pressed)
                  ? const StarShapeBorder()
                  : const CircleShapeBorder()),
        ),
        onPressed: () {},
        child: _label,
      )));
      expect(shapeOf(tester), const CircleShapeBorder(side: _side));
      final press = await tester
          .startGesture(tester.getCenter(find.byType(FilledButton)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final morph = shapeOf(tester) as MorphShapeBorder;
      expect(morph.t, inExclusiveRange(0, 1));
      expect(morph.side, DynamicBorderSide.fromBorderSide(_side));
      await tester.pumpAndSettle();
      expect(shapeOf(tester), const StarShapeBorder(side: _side));
      await press.up();
      await tester.pumpAndSettle();
      expect(shapeOf(tester), const CircleShapeBorder(side: _side));
    });

    testWidgets('all buttons when the theme changes', (tester) async {
      Widget themed(OutlinedBorder? shape) => MaterialApp(
            theme: ThemeData(
              filledButtonTheme: FilledButtonThemeData(
                  style: ButtonStyle(
                      shape: shape == null
                          ? null
                          : WidgetStatePropertyAll<OutlinedBorder>(shape))),
            ),
            home: const Center(
                child: FilledButton(onPressed: _nothing, child: _label)),
          );
      // One of them is from Flutter.
      for (final (before, after) in const [
        (StadiumBorder(), StarShapeBorder()),
        (StarShapeBorder(), PolygonShapeBorder(sides: 6)),
        (PolygonShapeBorder(sides: 6), RoundedRectangleBorder()),
      ]) {
        await tester.pumpWidget(themed(before));
        await tester.pumpAndSettle();
        expect(shapeOf(tester), before);
        await tester.pumpWidget(themed(after));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 20));
        expect(shapeOf(tester), isA<MorphShapeBorder>());
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(shapeOf(tester), after);
      }
    });
  });
}
