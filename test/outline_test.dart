import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/ruler.dart';
import 'package:morphable_shape/src/morph/simplify.dart';

import 'outline_utils.dart';
import 'preset_shapes.dart';
import 'test_utils.dart';

void main() {
  const size = Size(200, 120);

  group('Outline', () {
    test('follows the nodes of a shape', () {
      final path = samplePath();
      final outline = Outline.fromDynamicPath(path);
      expect(outline.length, 3);
      expect(outline.isLine(0), isTrue);
      expect(outline.isLine(1), isFalse);
      expect(outline.isLine(2), isTrue);
      expect(outline.pointAt(0, 0.5), const Offset(50, 0));
      expect(outline.pointAt(1, 1), const Offset(50, 100));
      expect(outline.directionAt(0, 0.3), const Offset(1, 0));
      expect(outline.directionAt(1, 0), const Offset(0, 1));
      expect(outline.signedArea, greaterThan(0));
      expect(
          farthest(pointsOfPath(path.getPath(const Size(100, 100))),
              pointsOf(outline, perCurve: 40)),
          lessThan(0.05));
    });

    test('has a direction where a control point is on a node', () {
      final outline = Outline.fromDynamicPath(DynamicPath(
        size: const Size(100, 100),
        nodes: [
          DynamicNode(position: const Offset(0, 0), next: const Offset(0, 0)),
          DynamicNode(
              position: const Offset(100, 100), prev: const Offset(100, 0)),
        ],
      ));
      final direction = outline.directionAt(0, 0);
      expect(direction.dx, closeTo(1, 0.05));
      expect(direction.distance, closeTo(1, 1e-9));
      // Not the direction of the other end.
      final curl = (OutlineBuilder()
            ..add(Offset.zero, Offset.zero, const Offset(0, 100),
                const Offset(100, 0))
            ..add(const Offset(100, 0), null, null, const Offset(50, -50))
            ..add(const Offset(50, -50), null, null, Offset.zero))
          .build();
      expect(curl.directionAt(0, 0),
          offsetMoreOrLessEquals(const Offset(0, 1), epsilon: 0.03));
      expect(curl.reversed.directionAt(2, 1),
          offsetMoreOrLessEquals(const Offset(0, -1), epsilon: 0.03));
    });

    test('knows that a curve is a line', () {
      for (int i = 0; i < 16; i++) {
        final way = Offset.fromDirection(i * pi / 8, 50);
        const start = Offset(7, 9);
        bool isLine(Offset control1, Offset control2) => (OutlineBuilder()
              ..add(start, start + control1, start + control2, start + way))
            .build()
            .isLine(0);
        expect(isLine(way * 0.2, way * 0.9), isTrue, reason: '$way');
        expect(isLine(Offset.zero, way), isTrue, reason: '$way');
        // It would go back and forth.
        expect(isLine(-way * 0.2, way * 0.9), isFalse, reason: '$way');
        expect(isLine(way * 0.2, way * 1.2), isFalse, reason: '$way');
        final aside = Offset(-way.dy, way.dx) * 0.01;
        expect(isLine(way * 0.2 + aside, way * 0.9), isFalse, reason: '$way');
      }
    });

    test('stays the same when it is cut, reversed, moved or started elsewhere',
        () {
      final random = Random(1);
      for (final shape in sampleShapes().values) {
        final outline = outlineOf(shape, size);
        final segments = <int>[], positions = <double>[];
        for (int i = 0; i < outline.length; i++) {
          final cuts = [
            0.0,
            for (int k = random.nextInt(3); k > 0; k--) random.nextDouble(),
          ]..sort();
          for (final position in cuts) {
            segments.add(i);
            positions.add(position);
          }
        }
        final cut = outline.cut(segments, positions);
        expect(cut.length, segments.length);
        expect(distanceBetween(cut, outline, perCurve: 30), lessThan(0.1));

        final reversed = outline.reversed;
        expect(reversed.signedArea, closeTo(-outline.signedArea, 1e-6));
        expect(distanceBetween(reversed, outline), lessThan(1e-6));
        expect(reversed.reversed.compareTo(outline), 0);

        final segment = random.nextInt(outline.length);
        final moved = outline.startingAt(segment, 0.4);
        expect(moved.pointAt(0, 0),
            offsetMoreOrLessEquals(outline.pointAt(segment, 0.4)));
        expect(distanceBetween(moved, outline, perCurve: 30), lessThan(0.1));
        final same = outline.startingAt(segment, 0);
        expect(same.length, outline.length);
        expect(same.pointAt(0, 0), outline.pointAt(segment, 0));

        final larger = outline.transform(2, 3, 10, -5);
        expect(
            larger.pointAt(segment, 0.3),
            offsetMoreOrLessEquals(outline.pointAt(segment, 0.3).scale(2, 3) +
                const Offset(10, -5)));
      }
    });

    test('knows a point beside it, on the inside', () {
      for (final MapEntry(key: name, value: shape) in sampleShapes().entries) {
        final outline = outlineOf(shape, size);
        final path = outline.toPath();
        expect(path.contains(outline.innerPoint), isTrue, reason: name);
        expect(path.contains(outline.reversed.innerPoint), isTrue,
            reason: name);
      }
    });

    test('stays smooth at all nodes on the way to another one', () {
      // An ellipse of four curves.
      const n = 4;
      final ellipse = Outline.fromDynamicPath(DynamicPath(size: size, nodes: [
        for (final (node, handle) in const [
          (Offset(100, 0), Offset(55, 0)),
          (Offset(200, 60), Offset(0, 33)),
          (Offset(100, 120), Offset(-55, 0)),
          (Offset(0, 60), Offset(0, -33)),
        ])
          DynamicNode(position: node, prev: node - handle, next: node + handle),
      ]));
      final begin = ellipse.cut([
        for (int i = 0; i < n; i++) ...[i, i],
      ], [
        for (int i = 0; i < n; i++) ...[0, 0.3],
      ]);
      // Every long piece belongs to a short one.
      final end = begin.startingAt(1, 0);
      final halfway =
          Outline.lerp(begin, end, 0.5, Outline.smoothNodes(begin, end));
      for (int i = 0; i < halfway.length; i++) {
        final arriving = halfway.directionAt((i - 1) % halfway.length, 1);
        expect((arriving - halfway.directionAt(i, 0)).distance, lessThan(1e-6),
            reason: '$i');
      }
    });

    test('turns into a path and back into nodes', () {
      for (final shape in sampleShapes().values) {
        final outline = outlineOf(shape, size);
        final points = pointsOf(outline, perCurve: 60);
        final path = outline.toPath(const Offset(7, 9));
        expect(farthest(pointsOfPath(path.shift(const Offset(-7, -9))), points),
            lessThan(0.05));
        final nodes = outline.toDynamicPath(size);
        expect(nodes.size, size);
        expect(nodes.nodes, hasLength(outline.length));
        expect(Outline.fromDynamicPath(nodes).compareTo(outline), 0);
      }
    });
  });

  group('Outline.rrect', () {
    const radii = BorderRadius.only(
        topLeft: Radius.circular(30),
        topRight: Radius.elliptical(70, 40),
        bottomRight: Radius.elliptical(10, 20));
    void expectRRect(ShapeBorder shape, RRect? expected, {Size box = size}) {
      final outline = outlineOf(shape, box);
      final found = outline.rrect;
      if (expected == null) return expect(found, isNull, reason: '$shape');
      List<double> valuesOf(RRect rrect) => [
            rrect.left, rrect.top, rrect.right, rrect.bottom, //
            rrect.tlRadiusX, rrect.tlRadiusY, rrect.trRadiusX, rrect.trRadiusY,
            rrect.brRadiusX, rrect.brRadiusY, rrect.blRadiusX, rrect.blRadiusY,
          ];
      expect(found, isNotNull, reason: '$shape');
      for (final (i, value) in valuesOf(expected).indexed) {
        expect(valuesOf(found!)[i], closeTo(value, 0.01), reason: '$shape, $i');
      }
      expectSamePath(outline.toPath(), outline.toPathFromStart(),
          reason: '$shape');
    }

    final rect = Offset.zero & size;

    test('finds boxes and ovals', () {
      expectRRect(
          const RectangleShapeBorder(), BorderRadius.zero.toRRect(rect));
      expectRRect(
          const RectangleShapeBorder(borderRadius: radii), radii.toRRect(rect));
      expectRRect(const RoundedRectangleShapeBorder(borderRadius: radii),
          radii.toRRect(rect));
      final oval = RRect.fromRectXY(rect, size.width / 2, size.height / 2);
      expectRRect(const CircleShapeBorder(), oval);
      expectRRect(const OvalBorder(), oval);
      final radius = size.shortestSide / 2;
      expectRRect(
          const StadiumBorder(), RRect.fromRectXY(rect, radius, radius));
      // Corners that don't fit next to each other are smaller.
      expectRRect(
          const RectangleShapeBorder(
              borderRadius: BorderRadius.all(Radius.circular(9999))),
          RRect.fromRectXY(rect, radius, radius));
    });

    test('finds what is between them', () {
      const box = RectangleShapeBorder(borderRadius: radii);
      for (final t in const [0.2, 0.5, 0.9]) {
        expectRRect(
            MorphShapeBorder(
                begin: box, end: const RectangleShapeBorder(), t: t),
            RRect.lerp(radii.toRRect(rect), RRect.fromRectXY(rect, 0, 0), t));
        expectRRect(
            MorphShapeBorder(begin: box, end: const CircleShapeBorder(), t: t),
            RRect.lerp(radii.toRRect(rect),
                RRect.fromRectXY(rect, size.width / 2, size.height / 2), t));
      }
      expectRRect(
          const MorphShapeBorder(begin: box, end: StarShapeBorder(), t: 0.5),
          null);
    });

    test('does not find anything else', () {
      for (final shape in <ShapeBorder>[
        for (final style in CornerStyle.values)
          if (style != CornerStyle.rounded)
            RectangleShapeBorder(
                borderRadius:
                    const BorderRadius.only(bottomLeft: Radius.circular(10)),
                cornerStyles: RectangleCornerStyles.all(style)),
        const ContinuousRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(40))),
        const StarShapeBorder(),
        const TriangleShapeBorder(),
        const TriangleShapeBorder(
            point1: Alignment.topLeft,
            point2: Alignment.topRight,
            point3: Alignment.bottomRight),
        const PolygonShapeBorder(cornerRadius: 10),
        const BubbleShapeBorder(),
        const TrapezoidShapeBorder(insetFraction: 0.01),
        const ArcShapeBorder(arcHeight: 2),
      ]) {
        expectRRect(shape, null);
      }
      final box = outlineOf(const RectangleShapeBorder(), size);
      expect(box.reversed.rrect, isNull);
      expect(outlineOf(const RectangleShapeBorder(), const Size(90, 0)).rrect,
          isNull);
    });
  });

  test('Outline.moveSides', () {
    Outline polygon(List<Offset> points) =>
        Outline.allFromPath(Path()..addPolygon(points, true)).first;
    final box = polygon(const [
      Offset(10, 10), Offset(50, 10), Offset(50, 30), Offset(10, 30), //
    ]);
    // It doesn't matter in which direction it runs.
    for (final outline in [box, box.reversed]) {
      final larger = outline.moveSides(4), smaller = outline.moveSides(-4);
      expect(larger.nodeBounds,
          rectCloseTo(const Rect.fromLTRB(6, 6, 54, 34), epsilon: 1e-3));
      expect(larger.signedArea.abs(), closeTo(48 * 28, 0.1));
      expect(smaller.nodeBounds,
          rectCloseTo(const Rect.fromLTRB(14, 14, 46, 26), epsilon: 1e-3));
      expect(smaller.signedArea.abs(), closeTo(32 * 12, 0.1));
    }
    // Nodes in the same place, and on a line, stay on the corner and the line.
    const bevel = BeveledRectangleBorder(
        borderRadius: BorderRadius.only(topLeft: Radius.elliptical(100, 40)));
    final beveled = outlineOf(bevel, size);
    final moved = beveled.moveSides(5);
    expect(moved.length, beveled.length);
    for (int i = 0; i < beveled.length; i++) {
      final way = beveled.pointAt(i, 1) - beveled.pointAt(i, 0);
      if (way.distance < 1e-6) continue;
      for (final t in const [0.0, 0.5, 1.0]) {
        final from = moved.pointAt(i, t) - beveled.pointAt(i, 0);
        final distance = (from.dx * way.dy - from.dy * way.dx) / way.distance;
        expect(distance, closeTo(5, 1e-6), reason: 'side $i');
      }
    }
    // A corner that is too sharp doesn't end far away.
    final needle = polygon(const [Offset(0, 0), Offset(100, 1), Offset(0, 2)]);
    expect(needle.moveSides(2).nodeBounds.right, lessThan(120));
    // This one is just not sharp enough for that: 3.7 times the distance.
    final tip = polygon([
      const Offset(0, 0),
      Offset(100, 100 * tan(pi / 11.5)),
      Offset(0, 200 * tan(pi / 11.5)),
    ]);
    expect(tip.moveSides(2).nodeBounds.right,
        closeTo(100 + 2 / sin(pi / 11.5), 1e-3));
  });

  test('Outline.moveSides cuts off sharp tips at the same distance', () {
    // The point is on the right.
    final needle = outlineOf(
            const TriangleShapeBorder(
                point1: Alignment.topLeft,
                point2: Alignment.centerRight,
                point3: Alignment.bottomLeft),
            const Size(200, 40))
        .toMove();
    final moved = needle.moveSides(10);
    expect(moved.nodeBounds.right, moreOrLessEquals(210, epsilon: 0.1));
    for (final point in pointsOfPath(moved.toPath())) {
      double shortest = double.infinity;
      for (final other in pointsOfPath(needle.toPath())) {
        shortest = min(shortest, (point - other).distance);
      }
      expect(shortest, greaterThan(9.9), reason: '$point');
    }
  });

  test('Outline.part is the way from one place to another one', () {
    final random = Random(3);
    for (final shape in presetShapes(size).values.take(40)) {
      final outline = outlineOf(shape, size);
      final ruler = Ruler(outline);
      for (int i = 0; i < 6; i++) {
        final from = random.nextDouble();
        // It can also go over the start of the outline.
        final share = i == 0 ? 0.002 : random.nextDouble();
        final part =
            outline.part(ruler.locate(from), ruler.locate((from + share) % 1));
        final gap = part.length - 1;
        expect(part.isLine(gap), isTrue);
        expect(part.pointAt(0, 0), offsetMoreOrLessEquals(ruler.at(from)));
        expect(part.pointAt(gap, 0),
            offsetMoreOrLessEquals(ruler.at(from + share)));
        final path = part.toOpenPath().computeMetrics();
        expect(path.fold(0.0, (sum, metric) => sum + metric.length),
            closeTo(ruler.length * share, 0.02 * ruler.length));
      }
    }
  });

  test('Outline.moveSides moves the sides of a curve that turns around', () {
    // Both of its ends go straight down, so they never meet.
    final arch = Outline.fromDynamicPath(DynamicPath(size: size, nodes: [
      DynamicNode(position: const Offset(20, 80), next: const Offset(20, 20)),
      DynamicNode(position: const Offset(100, 80), prev: const Offset(100, 20)),
    ]));
    final moved = arch.moveSides(5);
    expect(moved.length, arch.length);
    expect(moved.controlsOf(0), const [
      Offset(15, 85), Offset(15, 15), Offset(105, 15), Offset(105, 85), //
    ]);
  });

  test('Outline.moveSides keeps curves at the same distance', () {
    BorderRadius round(double radius) =>
        BorderRadius.all(Radius.circular(radius));
    for (final (shape, tolerance) in <(ShapeBorder, double)>[
      (const CircleBorder(), 0.001),
      (RectangleShapeBorder(borderRadius: round(40)), 0.001),
      (const CircleShapeBorder(), 0.02),
      // At its corners, a curve isn't cut where it meets the other side.
      (const ArcShapeBorder(), 0.03),
      // Its corners are one curve, and not two.
      (ContinuousRectangleBorder(borderRadius: round(80)), 0.1),
    ]) {
      final outline = outlineOf(shape, size);
      final points = pointsOf(outline, perCurve: 60);
      for (final distance in const [-12.0, -3.0, 3.0, 12.0]) {
        final moved = outline.moveSides(distance);
        expect(moved.length, outline.length);
        final exact = <Offset>[];
        for (int i = 0; i < outline.length; i++) {
          if (outline.isLine(i)) continue;
          for (final t in const [0.1, 0.3, 0.5, 0.7, 0.9]) {
            final Offset(:dx, :dy) = outline.directionAt(i, t);
            final point = outline.pointAt(i, t) + Offset(dy, -dx) * distance;
            // Next to a corner, another side can be closer.
            if (farthest([point], points) > distance.abs() - 0.1) {
              exact.add(point);
            }
          }
        }
        expect(exact.length, greaterThan(9));
        expect(farthest(exact, pointsOf(moved, perCurve: 60)),
            lessThan(tolerance * distance.abs()),
            reason: '$shape, $distance');
      }
    }
  });

  group('Outline.allFromPath', () {
    Outline read(Path path) => Outline.allFromPath(path).first;

    final shapes = <String, ShapeBorder>{
      'RoundedRectangleBorder':
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      'ellipses': const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
              topLeft: Radius.elliptical(60, 20),
              bottomRight: Radius.elliptical(10, 50))),
      'too large corners': const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(
              left: Radius.circular(300), right: Radius.circular(90))),
      'BeveledRectangleBorder':
          BeveledRectangleBorder(borderRadius: BorderRadius.circular(24)),
      'ContinuousRectangleBorder':
          ContinuousRectangleBorder(borderRadius: BorderRadius.circular(10)),
      'CircleBorder': const CircleBorder(),
      'CircleBorder.eccentricity': const CircleBorder(eccentricity: 0.4),
      'OvalBorder': const OvalBorder(),
      'StadiumBorder': const StadiumBorder(),
      'StarBorder': const StarBorder(),
      'StarBorder.rounded': const StarBorder(
          points: 7, pointRounding: 0.4, valleyRounding: 0.3, rotation: 20),
      'StarBorder.polygon':
          const StarBorder.polygon(sides: 5, pointRounding: 0.5),
      'LinearBorder': const LinearBorder(),
      'Border': Border.all(),
      'BorderDirectional': const BorderDirectional(),
      'unknown': const UnknownShape(ticketPath),
    };

    for (final MapEntry(key: name, value: shape) in shapes.entries) {
      test(name, () {
        for (final size in const [Size(200, 120), Size(48, 48), Size(20, 90)]) {
          final path = shape.getOuterPath(Offset.zero & size,
              textDirection: TextDirection.ltr);
          final points = pointsOfPath(path, step: 0.25);
          for (final outline in [
            read(path),
            outlineOf(shape, size),
          ]) {
            final own = pointsOf(outline, perCurve: 40);
            expect(farthest(points, own), lessThan(0.12), reason: '$size');
            expect(farthest(own, points), lessThan(0.16), reason: '$size');
            expect(outline.signedArea, greaterThan(0));
            expect(outline.length, lessThan(100));
          }
        }
      });
    }

    test('keeps corners', () {
      const corners = [
        Offset(3, 4),
        Offset(90, 10),
        Offset(60, 40),
        Offset(95, 95),
        Offset(20, 80),
      ];
      final outline = read(Path()..addPolygon(corners, true));
      final nodes = [
        for (int i = 0; i < outline.length; i++) outline.pointAt(i, 0),
      ];
      for (final corner in corners) {
        expect(nodes.any((node) => (node - corner).distance < 0.01), isTrue,
            reason: '$corner');
      }
      expect(outline.length, corners.length);
    });

    test('returns the longest contour first', () {
      final outlines = Outline.allFromPath(Path()
        ..addOval(const Rect.fromLTWH(0, 0, 20, 20))
        ..moveTo(5, 5)
        ..addRect(const Rect.fromLTWH(30, 0, 100, 100))
        ..addRect(const Rect.fromLTWH(40, 10, 50, 50)));
      expect(outlines, hasLength(3));
      for (final (i, area) in const [10000, 314, 2500].indexed) {
        expect(outlines[i].signedArea.abs(), closeTo(area, 10));
      }
    });

    test('has the same nodes in every size', () {
      Path round(Rect rect) => Path()
        ..addRRect(RRect.fromRectAndRadius(
            rect, Radius.elliptical(rect.width / 3, rect.height / 5)));
      for (final shape in [
        shapes['StarBorder']!,
        shapes['StarBorder.rounded']!,
        shapes['StarBorder.polygon']!,
        const StarBorder(points: 9, pointRounding: 1, squash: 0.5),
        const UnknownShape(ticketPath),
        UnknownShape(round),
      ]) {
        int? length;
        for (int i = 0; i < 60; i++) {
          final size = Size(48 + 5.0 * i, 48 + 3.0 * i);
          final path = shape.getOuterPath(Offset.zero & size);
          final outline = read(path);
          expect(outline.length, length ??= outline.length,
              reason: '$shape in $size');
          expect(
              farthest(
                  pointsOfPath(path, step: 1), pointsOf(outline, perCurve: 24)),
              lessThan(0.12),
              reason: '$shape in $size');
        }
      }
    });

    test('follows random paths', () {
      final random = Random(9);
      Offset point() =>
          Offset(random.nextDouble() * 200, random.nextDouble() * 120);
      for (int i = 0; i < 150; i++) {
        final path = Path()..moveTo(point().dx, point().dy);
        for (int k = random.nextInt(6); k >= 0; k--) {
          final a = point(), b = point(), c = point();
          switch (random.nextInt(5)) {
            case 0:
              path.lineTo(a.dx, a.dy);
            case 1:
              path.quadraticBezierTo(a.dx, a.dy, b.dx, b.dy);
            case 2:
              path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
            case 3:
              path.arcTo(Rect.fromPoints(a, b), random.nextDouble() * 6,
                  random.nextDouble() * 12 - 6, false);
            default:
              // There and back, and twice to the same point.
              path
                ..relativeLineTo(a.dx / 4, a.dy / 4)
                ..relativeLineTo(0, 0)
                ..relativeLineTo(-a.dx / 4, -a.dy / 4);
          }
        }
        final points = pointsOfPath(path, step: 1);
        if (points.isEmpty) continue;
        final own = pointsOf(read(path), perCurve: 80);
        expect(farthest(points, own), lessThan(0.6), reason: 'path $i');
        expect(farthest(own, points), lessThan(1), reason: 'path $i');
      }
    });

    test('closes open paths', () {
      final outline = read(Path()
        ..lineTo(100, 0)
        ..lineTo(100, 100));
      expect(outline.signedArea, closeTo(5000, 1));
    });

    test('does not have more and more segments', () {
      // Each of these waves would need several of them.
      const waves = 300, count = 60 * waves;
      final outline = read(Path()
        ..addPolygon([
          for (int i = 0; i < count; i++)
            Offset.fromDirection(
                2 * pi * i / count, 50 + 0.2 * sin(waves * 2 * pi * i / count)),
        ], true));
      expect(outline.length, lessThan(2000));
      expect(outline.signedArea, closeTo(pi * 50 * 50, 50));
    });

    test('of nothing is empty', () {
      expect(Outline.allFromPath(Path()), isEmpty);
      final outline = OutlineBuilder().build();
      expect(outline.length, 0);
      expect(outline.toPath().getBounds(), Rect.zero);
      expect(outline.signedArea, 0);
    });
  });

  test('a StarBorder is only stretched in another size', () {
    for (final star in [
      const StarBorder(),
      const StarBorder(
          points: 7, pointRounding: 0.4, valleyRounding: 0.3, rotation: 20),
      const StarBorder(points: 5.5, innerRadiusRatio: 0.7, squash: 1),
      const StarBorder(points: 4, rotation: 45, squash: 0.4),
      const StarBorder.polygon(sides: 5, pointRounding: 0.5, squash: 0.6),
    ]) {
      final nodes = outlineOf(star, size).length;
      for (final other in const [
        Size(120, 200), Size(60, 60), Size(300, 40), Size(900, 700), //
      ]) {
        // The border makes no difference, and neither does another object.
        for (final shape in [
          star,
          star.copyWith(side: const BorderSide(width: 5)),
        ]) {
          final outline = outlineOf(shape, other);
          expect(outline.length, nodes);
          expect(
              farthest(
                  pointsOfPath(shape.getOuterPath(Offset.zero & other),
                      step: 2),
                  pointsOf(outline, perCurve: 40)),
              lessThan(0.15),
              reason: '$shape in $other');
        }
      }
    }
  });

  test('the corners of a ContinuousRectangleBorder do not overlap', () {
    for (final (size, radius) in const [
      (Size(200, 60), BorderRadius.all(Radius.circular(50))),
      (Size(20, 90), BorderRadius.all(Radius.circular(50))),
      (Size(48, 48), BorderRadius.all(Radius.circular(200))),
      (
        Size(120, 80),
        BorderRadius.only(
            topLeft: Radius.elliptical(100, 30),
            topRight: Radius.circular(70),
            bottomLeft: Radius.circular(5))
      ),
    ]) {
      final shape = ContinuousRectangleBorder(borderRadius: radius);
      final outline = outlineOf(shape, size);
      final path = outline.toPath();
      final flutter = shape.getOuterPath(Offset.zero & size);
      for (double x = 0.25; x < size.width; x++) {
        for (double y = 0.25; y < size.height; y++) {
          final point = Offset(x, y);
          if (path.contains(point) == flutter.contains(point)) continue;
          // Only what is thinner than a pixel is missing.
          expect(
              farthest([point], pointsOf(outline, perCurve: 40)), lessThan(1),
              reason: '$point in $size');
        }
      }
      // It never turns back, as Flutter does on its way to the next corner.
      final lengths = [
        for (int i = 0; i < outline.length; i++)
          (outline.pointAt(i, 1) - outline.pointAt(i, 0)).distance,
      ];
      final segments = [
        for (int i = 0; i < outline.length; i++)
          if (lengths[i] > 0.01) i,
      ];
      int last = segments.last;
      for (final segment in segments) {
        final into = outline.directionAt(last, 1);
        final out = outline.directionAt(segment, 0);
        expect(into.dx * out.dx + into.dy * out.dy, greaterThan(-0.1),
            reason: '$segment in $size');
        last = segment;
      }
    }
  });

  test('Samples know the direction in the next turn as well', () {
    for (final MapEntry(key: name, value: shape) in sampleShapes().entries) {
      final outline = outlineOf(shape, size);
      for (final (way, turn) in [
        (outline, 2 * pi),
        (outline.reversed, -2 * pi)
      ]) {
        for (final start in const [0.0, 0.37]) {
          final Samples(:angle) = Samples(Ruler(way), start, 120, 120);
          for (int i = 0; i <= 120; i++) {
            expect(angle[120 + i] - angle[i], closeTo(turn, 1e-9),
                reason: '$name, $i');
          }
        }
      }
    }
  });

  test('Samples of a part are the first ones of all', () {
    for (final shape in sampleShapes().values) {
      final ruler = Ruler(outlineOf(shape, size));
      final all = Samples(ruler, 0.2, 120, 120);
      final part = Samples(ruler, 0.2, 30, 120);
      for (final (some, every) in [
        (part.x, all.x),
        (part.y, all.y),
        (part.dx, all.dx),
        (part.dy, all.dy),
        (part.angle, all.angle),
      ]) {
        expect(some, every.take(30), reason: '$shape');
      }
    }
  });

  test('Walk finds the same places as a Ruler, wherever it was before', () {
    final random = Random(5);
    for (final MapEntry(key: name, value: shape) in {
      ...sampleShapes(),
      // Some of its segments don't have a length.
      'sharp': const RectangleShapeBorder(),
    }.entries) {
      final outline = outlineOf(shape, size);
      final ruler = Ruler(outline), walk = Walk(ruler);
      final places = [
        0.0, 1.0, 0.999, 0.0, -0.25, 7.5, //
        for (int i = 0; i < 40; i++) random.nextDouble() * 4 - 2,
        // All around, and back again.
        for (int i = 0; i < 40; i++) i / 40,
        for (int i = 40; i > 0; i--) i / 40,
      ];
      for (final share in places) {
        walk.goTo(share);
        final (segment, position) = ruler.locate(share - share.floor());
        expect(walk.point, outline.pointAt(segment, position),
            reason: '$name at $share');
        expect(walk.direction, outline.directionAt(segment, position),
            reason: '$name at $share');
      }
    }
  });

  test('Ruler measures how far a place is along an outline', () {
    for (final MapEntry(key: name, value: shape) in sampleShapes().entries) {
      final outline = outlineOf(shape, size);
      final ruler = Ruler(outline);
      final metric = outline.toPathFromStart().computeMetrics().first;
      expect(ruler.length, closeTo(metric.length, 0.01 * metric.length),
          reason: name);
      for (int i = 0; i < outline.length; i++) {
        for (final position in const [0.0, 0.05, 0.3, 0.55, 0.95]) {
          final share = ruler.shareAt(i, position);
          expect(
              (outline.pointAt(i, position) -
                      metric
                          .getTangentForOffset(share * metric.length)!
                          .position)
                  .distance,
              lessThan(1.5),
              reason: '$name, $position in $i');
          expect((ruler.at(share) - outline.pointAt(i, position)).distance,
              lessThan(0.01),
              reason: '$name, $position in $i');
        }
      }
      expect(ruler.shareAt(outline.length - 1, 1), closeTo(1, 1e-9));
    }
  });

  group('simplify', () {
    (Outline, List<int>) simple(Outline outline,
        [bool Function(int segment)? canJoin]) {
      final (outlines, firsts) = simplify([outline], canJoin ?? (_) => true);
      return (outlines.single, firsts);
    }

    /// How far two outlines are from each other, precisely enough for curves.
    double distance(Outline a, Outline b) => max(
        farthest(pointsOf(a, perCurve: 7), pointsOf(b, perCurve: 80)),
        farthest(pointsOf(b, perCurve: 7), pointsOf(a, perCurve: 80)));

    test('puts the pieces of an outline together again', () {
      // An even number, so that every second node is inside of a segment.
      const positions = [0.0, 0.2, 0.5, 0.9];
      for (final MapEntry(key: name, value: shape) in {
        ...sampleShapes(),
        'stadium': const StadiumBorder(),
        'polygon': const PolygonShapeBorder(sides: 5),
      }.entries) {
        final (outline, _) = simple(outlineOf(shape, size));
        final pieces = outline.cut([
          for (int i = 0; i < outline.length; i++)
            for (final _ in positions) i,
        ], [
          for (int i = 0; i < outline.length; i++) ...positions,
        ]);
        expect(pieces.length, positions.length * outline.length);
        final (joined, firsts) = simple(pieces);
        // Curves that were almost the same can be joined at another place.
        expect(joined.length, lessThan(1.5 * outline.length), reason: name);
        expect(distance(joined, outline), lessThan(0.1), reason: name);
        expect(firsts, hasLength(joined.length));
        for (int i = 0; i < firsts.length; i++) {
          expect(joined.pointAt(i, 0), pieces.pointAt(firsts[i], 0));
        }
        if (outline.isLine(0) && outline.isLine(1)) {
          expect(joined.pointAt(1, 0), outline.pointAt(1, 0), reason: name);
        }
        // Every second node has to stay.
        final (some, _) = simple(pieces, (segment) => segment.isOdd);
        expect(some.length, (pieces.length / 2).ceil(), reason: name);
      }
    });

    test('keeps what can be seen', () {
      for (final shape in sampleShapes().values) {
        final outline = outlineOf(
            MorphShapeBorder(
                begin: shape, end: const StarShapeBorder(), t: 0.5),
            size);
        final (simplified, _) = simple(outline);
        expect(simplified.length, lessThanOrEqualTo(outline.length));
        expect(distance(simplified, outline), lessThan(0.1), reason: '$shape');
      }
    });
  });

  group('Ruler.findCorners', () {
    /// The corners of a [shape], with its outline starting at different places.
    Iterable<List<Corner>> cornersOf(ShapeBorder shape,
        [List<Offset>? middles]) sync* {
      final outline = outlineOf(shape, size);
      for (int i = 0; i < outline.length; i++) {
        for (final start in const [0.0, 0.5]) {
          final ruler = Ruler(outline.startingAt(i, start));
          final corners = ruler.findCorners();
          if (middles != null) {
            expect(
                [for (final corner in corners) ruler.at(corner.middle)],
                unorderedMatches([
                  for (final middle in middles)
                    offsetMoreOrLessEquals(middle, epsilon: 0.1),
                ]));
          }
          for (final corner in corners) {
            expect(corner.middle, inInclusiveRange(0, 1));
          }
          yield corners;
        }
      }
    }

    test('finds sharp and round corners', () {
      const radii = [0.0, 10.0, 20.0, 30.0];
      const shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(10),
          bottomRight: Radius.circular(20),
          bottomLeft: Radius.circular(30),
        ),
      );
      final length = 2 * (size.width + size.height) - (2 - pi / 2) * 60;
      // How far the middle of a round corner is from both sides.
      const part = 1 - sqrt1_2;
      final middles = [
        Offset.zero,
        Offset(size.width - 10 * part, 10 * part),
        Offset(size.width - 20 * part, size.height - 20 * part),
        Offset(30 * part, size.height - 30 * part),
      ];
      for (final corners in cornersOf(shape, middles)) {
        expect(corners.length, 4);
        final halves = [for (final corner in corners) corner.half]..sort();
        for (int i = 0; i < 4; i++) {
          expect(halves[i] * length, closeTo(radii[i] * pi / 4, 0.1));
          expect(corners[i].turn, closeTo(pi / 2, 0.02));
        }
      }
    });

    test('finds two of them at each end of a stadium', () {
      final length = 2 * (size.width - size.height) + pi * size.height;
      for (final corners in cornersOf(const StadiumBorder())) {
        expect(corners.length, 4);
        for (final corner in corners) {
          expect(corner.turn, closeTo(pi / 2, 0.02));
          expect(corner.half * length, closeTo(size.height * pi / 8, 0.1));
        }
      }
    });

    test('finds none in a circle', () {
      for (final corners in cornersOf(const OvalBorder())) {
        // The ends of an ellipse turn faster than the rest of it.
        expect(corners.length, anyOf(0, 2));
      }
      expect(
          Ruler(outlineOf(const CircleBorder(), const Size.square(80)))
              .findCorners(),
          isEmpty);
    });
  });
}
