import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/outline_match.dart';

import 'outline_utils.dart';
import 'preset_shapes.dart';
import 'test_utils.dart';

/// The outlines between two shapes.
class Way {
  Way(Outline a, Outline b, Size size) : match = OutlineMatch.find(a, b, size) {
    begin = match.begin.cut(a);
    end = match.end.cut(b);
  }

  final OutlineMatch match;
  late final Outline begin, end;

  Outline at(double t) =>
      Outline.lerp(begin, end, t, Outline.smoothNodes(begin, end));
}

/// How far the outline is from its mirror image.
double lopsidedness(Outline outline, {double? centerX, double? centerY}) {
  final points = pointsOf(outline);
  return farthest([
    for (final point in points)
      Offset(centerX == null ? point.dx : 2 * centerX - point.dx,
          centerY == null ? point.dy : 2 * centerY - point.dy),
  ], points);
}

void main() {
  final names = presetShapes(Size.zero).keys.toList();
  const sizes = [Size(200, 200), Size(280, 100)];

  /// The names of all pairs of presets.
  Iterable<(String, String)> pairs() sync* {
    for (int i = 0; i < names.length; i++) {
      for (int k = i + 1; k < names.length; k++) {
        yield (names[i], names[k]);
      }
    }
  }

  test('is the same on the way back', () {
    for (final size in sizes) {
      final outlines = {
        for (final MapEntry(key: name, value: shape)
            in presetShapes(size).entries)
          name: outlineOf(shape, size),
      };
      for (final (a, b) in pairs()) {
        final way = Way(outlines[a]!, outlines[b]!, size);
        final back = Way(outlines[b]!, outlines[a]!, size);
        expect(way.begin.compareTo(back.end), 0, reason: '$a > $b');
        expect(way.end.compareTo(back.begin), 0, reason: '$a > $b');
      }
    }
  });

  group('between all presets', () {
    late Map<String, ShapeBorder> presets;
    late Map<String, Outline> outlines;
    Outline at(String a, String b, double t, Size size) => outlineOf(
        MorphShapeBorder(begin: presets[a]!, end: presets[b]!, t: t), size);

    for (final size in sizes) {
      group('$size', () {
        setUpAll(() {
          presets = presetShapes(size);
          outlines = {
            for (final name in names) name: outlineOf(presets[name]!, size),
          };
        });

        test('a morph starts and ends with the exact outlines', () {
          for (final (a, b) in pairs()) {
            for (final (t, name) in [(0.0, a), (1.0, b)]) {
              final outline = at(a, b, t, size), exact = outlines[name]!;
              expect(outline.length, lessThan(160), reason: '$a > $b');
              expect(farthest(pointsOf(exact, perCurve: 2), pointsOf(outline)),
                  lessThan(0.2),
                  reason: '$a > $b');
              expect(farthest(pointsOf(outline, perCurve: 2), pointsOf(exact)),
                  lessThan(0.5),
                  reason: '$a > $b');
            }
          }
        });

        test('no outline crosses itself or shrinks', () {
          final shrinking = <String>[];
          for (final (a, b) in pairs()) {
            final areaA = areaOf(pointsOf(outlines[a]!));
            final areaB = areaOf(pointsOf(outlines[b]!));
            for (final t in const [0.25, 0.5, 0.75]) {
              final points = pointsOf(at(a, b, t, size), perCurve: 4);
              expect(crossesItself(points), isFalse, reason: '$a > $b at $t');
              if (areaOf(points) < 0.85 * (areaA + (areaB - areaA) * t)) {
                shrinking.add('$a > $b');
              }
            }
          }
          // Triangles can only become each other by turning.
          expect(shrinking.toSet().length, lessThan(3), reason: '$shrinking');
          expect(shrinking.every('Triangle.*Triangle'.hasMatchIn), isTrue);
        });

        test('symmetric shapes stay symmetric', () {
          int count = 0;
          for (final (x, y) in [
            (size.width / 2, null),
            (null, size.height / 2),
          ]) {
            double mirrored(Outline outline) =>
                lopsidedness(outline, centerX: x, centerY: y);
            final symmetric = {
              for (final name in names)
                if (mirrored(outlines[name]!) < 0.1) name,
            };
            for (final (a, b) in pairs()) {
              if (!symmetric.contains(a) || !symmetric.contains(b)) continue;
              // This can turn to the left or to the right.
              if ('Triangle.*Triangle'.hasMatchIn('$a > $b')) continue;
              count++;
              for (final t in const [0.25, 0.5]) {
                expect(mirrored(at(a, b, t, size)), lessThan(1.5),
                    reason: '$a > $b at $t');
              }
            }
          }
          expect(count, greaterThan(900));
        });
      });
    }
  });

  test('symmetric shapes stay symmetric in flat boxes', () {
    const radius = Radius.circular(20);
    final shapes = <String, ShapeBorder>{
      'box': const RectangleShapeBorder(
          borderRadius: BorderRadius.all(Radius.circular(20))),
      'cut box':
          const BeveledRectangleBorder(borderRadius: BorderRadius.all(radius)),
      'soft box': const ContinuousRectangleBorder(
          borderRadius: BorderRadius.all(radius)),
      'stadium': const StadiumBorder(),
      'star': const StarShapeBorder(corners: 5),
      'soft star': const StarBorder(
          points: 8, innerRadiusRatio: 0.7, pointRounding: 0.4),
      'hexagon': const StarBorder.polygon(sides: 6, pointRounding: 0.3),
      'pentagon': const PolygonShapeBorder(
          cornerRadius: 10, cornerStyle: CornerStyle.cutout),
      for (final edge in ShapeSide.values) ...{
        'arrow ${edge.name}': ArrowShapeBorder(edge: edge),
        'bubble ${edge.name}': BubbleShapeBorder(edge: edge),
        'arc ${edge.name}': ArcShapeBorder(edge: edge),
      },
    };
    int count = 0;
    for (final size in const [Size(300, 60), Size(360, 56), Size(56, 360)]) {
      for (final (x, y) in [(size.width / 2, null), (null, size.height / 2)]) {
        double mirrored(ShapeBorder shape) =>
            lopsidedness(outlineOf(shape, size), centerX: x, centerY: y);
        final symmetric = [
          for (final shape in shapes.entries)
            if (mirrored(shape.value) < 0.1) shape,
        ];
        for (final (i, MapEntry(key: a, value: begin)) in symmetric.indexed) {
          for (final MapEntry(key: b, value: end) in symmetric.skip(i + 1)) {
            count++;
            expect(mirrored(MorphShapeBorder(begin: begin, end: end, t: 0.5)),
                lessThan(1.5),
                reason: '$a > $b in $size');
          }
        }
      }
    }
    expect(count, greaterThan(300));
  });

  test('no shape vanishes on the way, however deep its notches are', () {
    final shapes = sampleShapes().entries.toList();
    for (final size in const [Size(130, 50), Size(60, 140), Size(100, 80)]) {
      double areaAt(ShapeBorder shape) =>
          areaOf(pointsOf(outlineOf(shape, size), perCurve: 4));
      final areas = [for (final shape in shapes) areaAt(shape.value)];
      for (final (i, MapEntry(key: a, value: begin)) in shapes.indexed) {
        for (final (k, MapEntry(key: b, value: end)) in shapes.indexed) {
          if (k <= i) continue;
          final halfway =
              areaAt(MorphShapeBorder(begin: begin, end: end, t: 0.5));
          expect(halfway, greaterThan(0.85 * min(areas[i], areas[k])),
              reason: '$a > $b in $size');
        }
      }
    }
  });

  test('does not depend on how the points are rounded', () {
    final random = Random(3);
    for (final size in sizes) {
      Outline outline(MorphableShapeBorder shape, {required bool isMoved}) {
        final path = shape.generateOuterDynamicPath(Offset.zero & size);
        for (final node in isMoved ? path.nodes : const <DynamicNode>[]) {
          final way =
              Offset(random.nextInt(3) - 1, random.nextInt(3) - 1) * 0.001;
          node
            ..position += way
            ..prev = node.prev == null ? null : node.prev! + way
            ..next = node.next == null ? null : node.next! + way;
        }
        return Outline.fromDynamicPath(path);
      }

      final shapes = presetShapes(size);
      final changed = <String>[];
      int count = 0;
      for (final (a, b) in pairs()) {
        Outline halfway({required bool isMoved}) => Way(
                outline(shapes[a]!, isMoved: isMoved),
                outline(shapes[b]!, isMoved: isMoved),
                size)
            .at(0.5);
        count++;
        final distance =
            distanceBetween(halfway(isMoved: false), halfway(isMoved: true));
        if (distance > 0.5) changed.add('$a > $b: $distance');
      }
      // Some shapes fit onto each other in two ways that are equally good, such as
      // a triangle whose tip is in the middle between two corners. Most of them
      // are only that symmetric in a square.
      final limit = count * (size.width == size.height ? 0.03 : 0.015);
      expect(changed.length, lessThan(limit), reason: '$size: $changed');
    }
  });

  test('smooth shapes stay smooth', () {
    const radius = 20.0;
    final shapes = <String, ShapeBorder>{
      'box': const RectangleShapeBorder(
          borderRadius: BorderRadius.all(Radius.circular(radius))),
      'stadium': const StadiumBorder(),
      'circle': const CircleShapeBorder(),
      'triangle': const PolygonShapeBorder(sides: 3, cornerRadius: radius),
      'hexagon': const PolygonShapeBorder(sides: 6, cornerRadius: radius),
      'star':
          const StarShapeBorder(corners: 5, cornerRadius: 8, insetRadius: 8),
    };
    for (final MapEntry(key: a, value: begin) in shapes.entries) {
      for (final MapEntry(key: b, value: end) in shapes.entries) {
        if (a == b) continue;
        for (final t in const [0.25, 0.5, 0.75]) {
          final outline = outlineOf(
              MorphShapeBorder(begin: begin, end: end, t: t),
              const Size(200, 160));
          // Segments without a length are not drawn.
          final segments = [
            for (int i = 0; i < outline.length; i++)
              if ((outline.pointAt(i, 0) - outline.pointAt(i, 0.5)).distance >
                  1e-6)
                i,
          ];
          int last = segments.last;
          for (final segment in segments) {
            final into = outline.directionAt(last, 1);
            final out = outline.directionAt(segment, 0);
            expect((into - out).distance, lessThan(0.02),
                reason: '$a > $b at $t, segment $segment');
            last = segment;
          }
        }
      }
    }
  });

  test('works in both directions of rotation', () {
    const size = Size(200, 120);
    final star = outlineOf(const StarShapeBorder(corners: 5), size);
    final box = outlineOf(const RectangleShapeBorder(), size);
    final way = Way(star, box, size), other = Way(star.reversed, box, size);
    expect(other.at(0.5).signedArea.abs(),
        closeTo(way.at(0.5).signedArea.abs(), 200));
    for (final t in const [0.0, 0.3, 0.5, 0.9, 1.0]) {
      final points = pointsOf(other.at(t));
      expect(crossesItself(points), isFalse);
      expect(areaOf(points), greaterThan(6000));
    }
  });

  test('finds the piece a place ends up in', () {
    const size = Size(200, 120);
    final random = Random(3);
    for (final (a, b) in [
      (sampleShapes()['Star.rounded']!, sampleShapes()['Bubble.left']!),
      (sampleShapes()['Path']!, sampleShapes()['Circle']!),
    ]) {
      final x = outlineOf(a, size), y = outlineOf(b, size);
      for (final (from, to) in [(x, y), (x.reversed, y), (x, y.reversed)]) {
        final way = Way(from, to, size);
        for (int i = 0; i < 30; i++) {
          for (final (cuts, whole, cut) in [
            (way.match.begin, from, way.begin),
            (way.match.end, to, way.end),
          ]) {
            final segment = random.nextInt(whole.length);
            final position = i % 5 == 0 ? 0.0 : random.nextDouble();
            final (piece, place) = cuts.pieceAt(segment, position);
            expect(cut.pointAt(piece, place),
                offsetMoreOrLessEquals(whole.pointAt(segment, position)));
          }
        }
      }
    }
  });

  test('can match shapes without an area', () {
    const size = Size(100, 100);
    Outline of(List<Offset> points) => Outline.fromDynamicPath(DynamicPath(
        size: size,
        nodes: [for (final point in points) DynamicNode(position: point)]));
    final shapes = [
      of(const [Offset(50, 50)]),
      of(const [Offset(20, 20), Offset(20, 20), Offset(20, 20)]),
      of(const [Offset(0, 0), Offset(100, 0)]),
      of(const [Offset(0, 0), Offset(50, 50), Offset(100, 100)]),
      outlineOf(const StarShapeBorder(), size),
    ];
    for (final a in shapes) {
      for (final b in shapes) {
        final way = Way(a, b, size);
        for (final t in const [0.0, 0.5, 1.0]) {
          for (final point in pointsOf(way.at(t))) {
            expect(isFiniteOffset(point), isTrue);
          }
        }
        expect(farthest(pointsOf(a), pointsOf(way.begin)), lessThan(0.2));
        expect(farthest(pointsOf(b), pointsOf(way.end)), lessThan(0.2));
      }
    }
  });
}

extension on String {
  bool hasMatchIn(String text) => RegExp(this).hasMatch(text);
}
