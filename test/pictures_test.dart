@TestOn('vm')
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';
import 'package:morphable_shape/src/morph/morph_outlines.dart';

import 'picture_utils.dart';
import 'preset_shapes.dart';
import 'test_utils.dart';

/// A filled shape with its border.
Drawing _shape(ShapeBorder shape, [Color color = const Color(0xFFFFD900)]) =>
    (canvas, size) {
      final rect = Offset.zero & size;
      canvas.drawPath(
        shape.getOuterPath(rect, textDirection: TextDirection.ltr),
        Paint()..color = color,
      );
      shape.paint(canvas, rect, textDirection: TextDirection.ltr);
    };

/// Seven moments of each morph, one row for each of them.
Map<String, Drawing> _morphs(Map<String, (ShapeBorder, ShapeBorder)> morphs) =>
    {
      for (final MapEntry(key: name, value: (begin, end)) in morphs.entries)
        for (int i = 0; i <= 6; i++)
          '$name at $i/6': _shape(MorphShapeBorder.lerp(begin, end, i / 6)),
    };

Path _frame(Rect rect) => Path()
  ..fillType = PathFillType.evenOdd
  ..addRect(rect)
  ..addOval(rect.deflate(20));

void _paintFrame(Canvas canvas, Rect rect) => canvas.drawPath(
    _frame(rect.deflate(3)),
    Paint()
      ..color = red
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4);

void main() {
  final presets = presetShapes(const Size(100, 80));
  final samples = sampleShapes();

  // A morph that was already drawn in another size looks a little different.
  setUp(MorphOutlines.clearCache);

  test('all presets', () async {
    await expectPicture('presets', {
      for (final MapEntry(key: name, value: shape) in presets.entries)
        name: _shape(shape),
    });
  });

  test('all kinds of shapes and borders', () async {
    await expectPicture('shapes', {
      for (final MapEntry(key: name, value: shape) in samples.entries)
        name: _shape(shape),
    });
  });

  test('morphs of presets', () async {
    await expectPicture(
      'morphs',
      _morphs({
        for (final (begin, end) in const [
          // Corners that become round.
          ('Star5', 'Circle'),
          ('Polygon6', 'Circle'),
          ('RoundRectangleAll10', 'Circle'),
          // More corners than the other shape has.
          ('Triangle', 'Star5'),
          ('Star8', 'Polygon3'),
          ('Polygon12', 'Star4'),
          ('ArrowRight', 'Polygon6'),
          // Round corners that turn by different angles.
          ('Polygon5Rounded', 'Star8Rounded'),
          ('Star6Rounded', 'RoundRectangleTLBR25'),
          // Only one of them is symmetric, or both along other axes.
          ('ArrowRight', 'BubbleTop'),
          ('BubbleRight', 'Star5'),
          ('TriangleLeft', 'TriangleRight'),
          // A tail that disappears.
          ('BubbleTop', 'RoundRectangleAll25'),
          // Corners that go inwards.
          ('Star4Rounded', 'ConcaveCornerAll25'),
          ('CutoutCornerAll25', 'Polygon6Cutout'),
          ('DonutTL', 'ArcBR'),
          // The nodes are the same.
          ('RoundRectangleAll25', 'Diamond'),
          ('ChevronLeft', 'ChevronRight'),
        ])
          '$begin > $end': (presets[begin]!, presets[end]!),
      }),
    );
  });

  test('many more morphs, halfway', () async {
    for (final (picture, size, closeCalls) in const [
      (
        'morphs_halfway',
        Size(80, 80),
        [
          // More than one way to match them is almost as good as the best one.
          ('Star12', 'BubbleBottom'),
          ('Star12', 'BubbleRight'),
          ('RoundRectangleTLBR25', 'Star12'),
          ('RoundRectangleTRBL25', 'Star12'),
          ('RoundRectangleTRBL25', 'Polygon6Concave'),
          ('DonutTL', 'Polygon6Straight'),
          ('ArcTop', 'ArrowRight'),
          ('CutoutCornerAll25', 'TriangleRight'),
          ('Star4', 'Star8Rounded'),
          ('BubbleBottom', 'ArrowRight'),
          ('Polygon8', 'Star12'),
          ('Polygon6Concave', 'BubbleBottom'),
          ('Polygon6Concave', 'BubbleTop'),
        ],
      ),
      (
        'morphs_halfway_flat',
        Size(120, 24),
        [
          ('DiagonalBottomLeft', 'Star8Rounded'),
          ('Star8', 'TriangleLeft'),
          ('ArcTL', 'TriangleLeft'),
          ('ArcBR', 'Star6Rounded'),
        ],
      ),
    ]) {
      final presets = presetShapes(size);
      final names = presets.keys.toList();
      await expectPicture(
        picture,
        {
          for (final (begin, end) in [
            for (int i = 0; i < names.length; i++)
              (names[i], names[(i + 17) % names.length]),
            ...closeCalls,
          ])
            '$begin > $end': _shape(
                MorphShapeBorder.lerp(presets[begin]!, presets[end]!, 0.5)),
        },
        columns: 11,
        size: size,
      );
    }
  });

  test('borders with every alignment', () async {
    const translucent = Color(0xB07700AA);
    const line = LinearGradient(colors: [Color(0xFFFF0000), Color(0xFF0000FF)]);
    const part = DynamicBorderSide(
        color: translucent, width: 10, beginFraction: 0.12, endFraction: 0.7);
    final shapes = <String, MorphableShapeBorder>{
      'star': const StarShapeBorder(corners: 5),
      'box': const RectangleShapeBorder(
          borderRadius: BorderRadius.only(topLeft: Radius.circular(30))),
    };
    await expectPicture('borders', {
      for (final MapEntry(key: name, value: shape) in shapes.entries)
        for (final align in const [-1.0, -0.5, 0.0, 0.5, 1.0])
          for (final (kind, side) in [
            ('a color', const BorderSide(color: translucent, width: 10)),
            ('a gradient', const DynamicBorderSide(width: 10, gradient: line)),
            (
              'round corners',
              const DynamicBorderSide(
                  color: translucent, width: 10, strokeJoin: StrokeJoin.round)
            ),
            ('a part', part),
            (
              'a part with square ends',
              part.copyWith(strokeCap: StrokeCap.square)
            ),
            (
              'a part with round ends',
              part.copyWith(strokeCap: StrokeCap.round, gradient: line)
            ),
          ])
            '$name, $kind, $align':
                _shape(shape.copyWith(side: side.copyWith(strokeAlign: align))),
    });
  });

  test('morphs of borders', () async {
    const line = BorderSide(color: Color(0xFF7700AA), width: 8);
    const round = BorderRadius.all(Radius.circular(20));
    final star = samples['Star.rounded']!, circle = samples['Circle.border']!;
    await expectPicture(
      'morphs_of_borders',
      _morphs({
        'solid > gradient': (samples['Rectangle.rounded']!, circle),
        'solid > none': (samples['Trapezoid.top']!, const StarShapeBorder()),
        'part > whole': (star, samples['Rectangle.cutout']!),
        'part > part': (samples['Triangle.custom']!, star),
        'four sides > gradient': (samples['RoundedRectangle.borders']!, circle),
        'four sides > none': (
          samples['RoundedRectangle.borders']!,
          const PolygonShapeBorder(sides: 6),
        ),
        'four sides > four sides': (
          samples['RoundedRectangle.borders']!,
          samples['RoundedRectangle.circular100']!,
        ),
        'inside > on the edge': (
          const RoundedRectangleBorder(borderRadius: round, side: line),
          samples['Polygon.rounded']!,
        ),
        'outside > on the edge': (
          RoundedRectangleBorder(
              borderRadius: round,
              side: line.copyWith(strokeAlign: BorderSide.strokeAlignOutside)),
          samples['Arc.top.out']!,
        ),
        'inside > outside': (
          StadiumBorder(side: line.copyWith(color: const Color(0xB0000000))),
          CircleBorder(
              side: line.copyWith(
                  color: const Color(0xB0000000),
                  strokeAlign: BorderSide.strokeAlignOutside)),
        ),
      }),
    );
  });

  test('morphs of the shapes of Flutter', () async {
    const side = BorderSide(color: Color(0xFF7700AA), width: 5);
    const round = BorderRadius.all(Radius.circular(30));
    const star = StarShapeBorder(corners: 6);
    await expectPicture(
      'morphs_of_flutter',
      _morphs(const {
        'StadiumBorder': (StadiumBorder(side: side), star),
        'CircleBorder': (star, CircleBorder(side: side)),
        'OvalBorder': (OvalBorder(), BubbleShapeBorder()),
        'BeveledRectangleBorder': (
          BeveledRectangleBorder(borderRadius: round, side: side),
          CircleShapeBorder(),
        ),
        'ContinuousRectangleBorder': (
          TriangleShapeBorder(),
          ContinuousRectangleBorder(borderRadius: round, side: side),
        ),
        'StarBorder': (StarBorder.polygon(sides: 5), RectangleShapeBorder()),
        'Border': (
          Border(top: side, bottom: BorderSide(color: red, width: 12)),
          CircleShapeBorder(),
        ),
        'StadiumBorder > BeveledRectangleBorder': (
          StadiumBorder(side: side),
          BeveledRectangleBorder(borderRadius: round, side: side),
        ),
        'a shape with a hole that draws its own border': (
          UnknownShape(_frame, paint: _paintFrame),
          star,
        ),
      }),
    );
  });

  testWidgets('shadows', (tester) async {
    // Tests draw shadows without blur otherwise.
    debugDisableShadows = false;
    const color = Color(0xFF7700AA);
    const line = LinearGradient(colors: [Color(0xFFFF0000), Color(0xFF0000FF)]);
    const kinds = <String, ShapeShadow>{
      'moved': ShapeShadow(color: color, offset: Offset(6, 4)),
      'larger': ShapeShadow(color: color, spreadRadius: 6),
      'blurred': ShapeShadow(color: color, offset: Offset(2, 4), blurRadius: 8),
      'a gradient':
          ShapeShadow(gradient: line, offset: Offset(3, 3), spreadRadius: 4),
    };
    final shapes = <String, ShapeBorder>{
      'Star5': presets['Star5']!,
      'with a border': samples['Rectangle.cutout']!,
      'a morph': MorphShapeBorder.lerp(
          presets['BubbleTop']!, presets['Polygon6']!, 0.5),
      'StadiumBorder': const StadiumBorder(),
    };
    final drawings = <String, Drawing>{};
    for (final MapEntry(key: name, value: shape) in shapes.entries) {
      for (final MapEntry(key: kind, value: shadow) in kinds.entries) {
        for (final isInside in [false, true]) {
          await tester.pumpWidget(Center(
            child: RepaintBoundary(
              key: const ValueKey('picture'),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: SizedBox(
                  width: 100,
                  height: 80,
                  child: DecoratedShadowedShape(
                    shape: shape,
                    shadows: isInside ? null : [shadow],
                    insetShadows: isInside ? [shadow] : null,
                    decoration: const BoxDecoration(color: Color(0xFFFFD900)),
                  ),
                ),
              ),
            ),
          ));
          final image = await imageOf(tester, const ValueKey('picture'));
          addTearDown(image.dispose);
          drawings['$name, $kind, ${isInside ? 'inside' : 'outside'}'] =
              (canvas, size) =>
                  canvas.drawImage(image, const Offset(-10, -10), Paint());
        }
      }
    }
    debugDisableShadows = true;
    await tester.runAsync(() => expectPicture('shadows', drawings, columns: 8));
  });

  test('morphs that were interrupted', () async {
    final shapes = [
      presets['Star5']!,
      samples['Circle.border']!,
      presets['BubbleTop']!,
      samples['RoundedRectangle.borders']!,
      presets['ArrowRight']!,
      presets['Polygon6Cutout']!,
    ];
    ShapeBorder shape = shapes.first;
    final morphs = <String, (ShapeBorder, ShapeBorder)>{};
    for (final (i, next) in shapes.skip(1).indexed) {
      morphs['${i + 1}'] = (shape, next);
      shape = MorphShapeBorder.lerp(shape, next, 0.5);
    }
    await expectPicture('morphs_interrupted', _morphs(morphs));
  });
}
