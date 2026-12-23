import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';
import 'package:morphable_shape/src/utils/geometry.dart';

import 'outline_utils.dart';
import 'test_utils.dart';

DynamicPath square({double size = 100}) =>
    DynamicPath(size: Size(size, size), nodes: [
      DynamicNode(position: Offset.zero),
      DynamicNode(position: Offset(size, 0)),
      DynamicNode(position: Offset(size, size)),
      DynamicNode(position: Offset(0, size)),
    ]);

void main() {
  group('DynamicNode', () {
    test('json', () {
      final node = DynamicNode(
          position: const Offset(1, 2),
          prev: const Offset(3, 4),
          next: const Offset(5, 6));
      final copy = DynamicNode.fromJson(node.toJson());
      expect(copy.position, node.position);
      expect(copy.prev, node.prev);
      expect(copy.next, node.next);
      expect(DynamicNode(position: Offset.zero).toJson().keys, ['pos']);
    });
  });

  group('DynamicPath', () {
    test('clamps nodes into its size and rounds them', () {
      final path = DynamicPath(size: const Size(10, 10), nodes: [
        DynamicNode(position: const Offset(-5, 3.123456)),
        DynamicNode(position: const Offset(15, 5)),
        DynamicNode(position: const Offset(5, 20)),
      ]);
      expect(path.nodes.map((e) => e.position).toList(),
          const [Offset(0, 3.123), Offset(10, 5), Offset(5, 10)]);
    });

    test('splits curves whose control points are out of bounds', () {
      final path = DynamicPath(size: const Size(100, 100), nodes: [
        DynamicNode(position: const Offset(0, 50), next: const Offset(0, -60)),
        DynamicNode(
            position: const Offset(100, 50), prev: const Offset(100, -60)),
      ]);
      expect(path.nodes.length, greaterThan(2));
      expectNodesWithin(path, const Rect.fromLTWH(0, 0, 100, 100));
    });

    test('looks the same after a curve has been split', () {
      const size = Size(100, 100);
      // Its control points are above the box, but the curve isn't.
      final curve = Path()
        ..moveTo(0, 50)
        ..cubicTo(20, -10, 70, -5, 100, 60)
        ..close();
      final path = DynamicPath(size: size, nodes: [
        DynamicNode(position: const Offset(0, 50), next: const Offset(20, -10)),
        DynamicNode(
            position: const Offset(100, 60), prev: const Offset(70, -5)),
      ]);
      expect(path.nodes.length, greaterThan(2));
      expectSamePath(path.getPath(size), curve);
    });

    test('splits the curve before a node if that is out of bounds', () {
      final path = DynamicPath(size: const Size(100, 100), nodes: [
        DynamicNode(position: const Offset(0, 100)),
        DynamicNode(
            position: const Offset(100, 50), prev: const Offset(100, -60)),
        DynamicNode(position: const Offset(100, 100)),
      ]);
      expectNodesWithin(path, const Rect.fromLTWH(0, 0, 100, 100));
      // Only this curve has more nodes now, and it is still in its place.
      expect(path.nodes.first.position, const Offset(0, 100));
      expect(path.nodes.last.position, const Offset(100, 100));
      expect(path.nodes[path.nodes.length - 2].position, const Offset(100, 50));
      expect(path.nodes.length, greaterThan(3));
      final middle = path.nodes[1].position;
      expect(middle.dy, inInclusiveRange(20, 60));
      expect(middle.dx, inInclusiveRange(30, 70));
    });

    test('splits a curve, no matter how many nodes are out of bounds', () {
      final path = DynamicPath(size: const Size(100, 100), nodes: [
        DynamicNode(position: const Offset(-40, 0)),
        DynamicNode(position: const Offset(0, 50), next: const Offset(0, -60)),
        DynamicNode(
            position: const Offset(100, 50), prev: const Offset(100, -60)),
        DynamicNode(position: const Offset(150, 300)),
      ]);
      expect(path.nodes.length, greaterThan(4));
      expect(path.nodes.first.position, Offset.zero);
      expect(path.nodes.last.position, const Offset(100, 100));
      expectNodesWithin(path, const Rect.fromLTWH(0, 0, 100, 100));
    });

    test('moves nodes into its size before it splits their curves', () {
      final path = DynamicPath(size: const Size(100, 100), nodes: [
        DynamicNode(position: Offset.zero),
        DynamicNode(position: const Offset(100, 0)),
        DynamicNode(
            position: const Offset(150, 140),
            prev: const Offset(150, 110),
            next: const Offset(120, 140)),
        DynamicNode(position: const Offset(0, 100)),
      ]);
      expect(path.nodes, hasLength(4));
      expect(path.nodes[2].position, const Offset(100, 100));
      expect(path.nodes[2].prev, const Offset(100, 70));
      expect(path.nodes[2].next, const Offset(70, 100));
    });

    test('does not split a curve because of a rounding error', () {
      DynamicPath withControlAt(double x) =>
          DynamicPath(size: const Size(100, 100), nodes: [
            DynamicNode(position: const Offset(100, 0), next: Offset(x, 5)),
            DynamicNode(position: const Offset(0, 100)),
          ]);
      expect(withControlAt(100.05).nodes, hasLength(2));
      expect(withControlAt(100.05).nodes.first.next, const Offset(100, 5));
      expect(withControlAt(101).nodes.length, greaterThan(2));
    });

    test('does not change paths that are already within bounds', () {
      for (final shape in sampleShapes().values) {
        final path =
            shape.generateOuterDynamicPath(const Rect.fromLTWH(0, 0, 100, 100));
        final copy = parseDynamicPath(path.toJson())!;
        expect(copy.nodes.length, path.nodes.length);
      }
    });

    test('works with an empty size', () {
      for (final size in const [Size.zero, Size(0, 10), Size(10, 0)]) {
        final path = DynamicPath(size: size, nodes: [
          DynamicNode(position: Offset.zero, next: const Offset(3, 3)),
          DynamicNode(position: const Offset(5, 5), prev: const Offset(1, 1)),
          DynamicNode(position: const Offset(0, 5)),
        ]);
        expect(path.nodes.length, 3);
        expectNodesWithin(path, Offset.zero & size);
        final result = path.getPath(const Size(20, 20)).getBounds();
        expect(result.left.isFinite && result.bottom.isFinite, isTrue);
        path.resize(Size.zero);
        expectNodesWithin(path, Rect.zero);
      }
    });

    test('resize scales every point', () {
      final path = DynamicPath(size: const Size(10, 20), nodes: [
        DynamicNode(position: const Offset(5, 10), prev: const Offset(1, 2)),
        DynamicNode(position: const Offset(10, 20), next: const Offset(10, 0)),
        DynamicNode(position: Offset.zero),
      ]);
      path.resize(const Size(20, 10));
      expect(path.size, const Size(20, 10));
      expect(path.nodes[0].position, const Offset(10, 5));
      expect(path.nodes[0].prev, const Offset(2, 1));
      expect(path.nodes[1].next, const Offset(20, 0));
    });

    test('getPath draws lines and cubics', () {
      final path = square().getPath(const Size(50, 50));
      expect(path.getBounds(), rectCloseTo(const Rect.fromLTWH(0, 0, 50, 50)));
      expect(path.contains(const Offset(25, 25)), isTrue);

      final curved = samplePath().getPath(const Size(100, 100));
      expect(curved.contains(const Offset(80, 60)), isTrue);
      expect(curved.contains(const Offset(10, 90)), isFalse);

      expect(
          DynamicPath(size: const Size(10, 10), nodes: [])
              .getPath(const Size(10, 10))
              .getBounds(),
          Rect.zero);
    });

    test('node editing stays within bounds', () {
      final path = square();
      path.moveNodeTo(0, const Offset(-10, 20));
      expect(path.nodes[0].position, const Offset(0, 20));
      path.moveNodeBy(1, const Offset(30, 30));
      expect(path.nodes[1].position, const Offset(100, 30));
      path.moveNodeControlTo(2, true, const Offset(150, 50.12345));
      expect(path.nodes[2].prev, const Offset(100, 50.123));
      path.moveNodeControlTo(2, false, const Offset(-5, 50));
      expect(path.nodes[2].next, const Offset(0, 50));

      final curved = samplePath();
      curved.moveNodeTo(1, const Offset(90, 10));
      // control points move along with their node
      expect(curved.nodes[1].next, const Offset(90, 60));
      curved.moveNodeBy(2, const Offset(-10, 0));
      expect(curved.nodes[2].prev, const Offset(80, 100));
    });

    test('control points', () {
      final path = samplePath();
      expect(path.getNextPathControlPointsAt(0),
          const [Offset(0, 0), Offset(100, 0)]);
      expect(path.getNextPathControlPointsAt(1).length, 4);
      expect(path.getNextPathControlPointsAt(2).length, 2);
    });

    test('control points of a straight line are a third of the way along', () {
      final path = square(size: 90);
      void expectControls(int index, Offset prev, Offset next) {
        final node = path.getNodeWithControlPoints(index);
        expect(node.position, path.nodes[index].position);
        expect(node.prev, prev);
        expect(node.next, next);
      }

      expectControls(0, const Offset(0, 30), const Offset(30, 0));
      expectControls(1, const Offset(60, 0), const Offset(90, 30));
      expectControls(3, const Offset(30, 90), const Offset(0, 60));

      // The same if only the other end of the line has one.
      path.moveNodeControlTo(1, false, const Offset(50, 40));
      expect(path.getNextPathControlPointsAt(1), const [
        Offset(90, 0), Offset(50, 40), Offset(90, 60), Offset(90, 90), //
      ]);
      path.moveNodeControlTo(0, true, const Offset(20, 50));
      expect(path.getNextPathControlPointsAt(3), const [
        Offset(0, 90), Offset(0, 60), Offset(20, 50), Offset(0, 0), //
      ]);
      // It has those that it was given.
      expectControls(1, const Offset(60, 0), const Offset(50, 40));
    });

    test('splitCubicAt', () {
      const points = [
        Offset(0, 0),
        Offset(0, 10),
        Offset(10, 10),
        Offset(10, 0)
      ];
      final split = DynamicPath.splitCubicAt(0.5, points);
      expect(split.length, 7);
      expect(split.first, points.first);
      expect(split.last, points.last);
      expect(split[3], const Offset(5, 7.5));
    });

    test('joins nodes that are in the same place', () {
      final path = DynamicPath(size: const Size(100, 100), nodes: [
        DynamicNode(position: Offset.zero, next: const Offset(10, 5)),
        DynamicNode(
            position: const Offset(50, 0),
            prev: const Offset(40, 5),
            next: const Offset(51, 0)),
        DynamicNode(position: const Offset(50.05, 0)),
        DynamicNode(
            position: const Offset(50, 0.05),
            prev: const Offset(50, 1),
            next: const Offset(70, 10)),
        // This one is not close enough.
        DynamicNode(position: const Offset(50.2, 0)),
        DynamicNode(position: const Offset(100, 100)),
        // The first node comes after the last one.
        DynamicNode(position: const Offset(0, 0.05), prev: const Offset(0, 50)),
        DynamicNode(position: const Offset(0.05, 0), next: const Offset(9, 9)),
      ])
        ..removeOverlappingNodes();
      expect(
          path.nodes.map((node) => (node.position, node.prev, node.next)),
          const [
            (Offset.zero, Offset(0, 50), Offset(10, 5)),
            (Offset(50, 0), Offset(40, 5), Offset(70, 10)),
            (Offset(50.2, 0), null, null),
            (Offset(100, 100), null, null),
          ]);
    });

    test('joins all nodes if all of them are in the same place', () {
      final path = DynamicPath(size: const Size(100, 100), nodes: [
        for (int i = 0; i < 4; i++) DynamicNode(position: const Offset(7, 8)),
      ])
        ..removeOverlappingNodes();
      expect(path.nodes.single.position, const Offset(7, 8));
      path
        ..nodes = []
        ..removeOverlappingNodes();
      expect(path.nodes, isEmpty);
    });

    test('a copy can be changed on its own', () {
      final path = samplePath();
      final json = path.toJson();
      final copy = path.copy();
      expect(copy.toJson(), json);
      copy
        ..moveNodeTo(1, const Offset(90, 10))
        ..resize(const Size(10, 10));
      copy.nodes.removeLast();
      expect(path.toJson(), json);
      expect(path.nodes, hasLength(3));
    });

    test('json round trip', () {
      final path = samplePath();
      final copy = parseDynamicPath(path.toJson())!;
      expect(copy.toJson(), path.toJson());
    });

    test('is the same after saving it, no matter how it was changed', () {
      for (final change in <void Function(DynamicPath path)>[
        (path) => path.resize(const Size(57.09, 33.3)),
        (path) => path.resize(const Size(1, 1)),
        (path) => path.moveNodeTo(2, const Offset(100 / 3, 200 / 7)),
        (path) => path.moveNodeBy(1, const Offset(-0.1 / 3, 0.7)),
        (path) => path.moveNodeControlTo(1, false, const Offset(1 / 3, 2 / 3)),
      ]) {
        final path = samplePath();
        change(path);
        final shape = PathShapeBorder(path: path);
        expect(PathShapeBorder.fromJson(shape.toJson()), shape);
      }
    });
  });

  group('geometry', () {
    test('arcs are cut in half', () {
      const rect = Rect.fromLTWH(0, 0, 100, 100);
      final quarter = arcToCubics(rect, 0, pi / 2);
      expect(quarter, hasLength(8));
      expect(quarter.first, const Offset(100, 50));
      expect(quarter.last, offsetMoreOrLessEquals(const Offset(50, 100)));
      expect(quarter[3], quarter[4]);
      expect(arcToCubics(rect, 0, pi / 2, splitTimes: 0), hasLength(4));
      expect(arcToCubics(rect, 0, 0, splitTimes: 2), hasLength(16));
      // They stay on the circle, in both directions.
      for (final sweep in const [2 * pi, -2 * pi, 0.3]) {
        final points = arcToCubics(rect, 1, sweep);
        for (int i = 0; i < points.length; i += 4) {
          for (final t in const [0.0, 0.3, 0.5, 1.0]) {
            final point =
                DynamicPath.splitCubicAt(t, points.sublist(i, i + 4))[3];
            expect((point - rect.center).distance, closeTo(50, 0.01));
          }
        }
      }
    });

    test('triangles', () {
      expect(thirdSide(3, 4, pi / 2), closeTo(5, 1e-9));
      expect(angleAcross(5, 3, 4), closeTo(pi / 2, 1e-9));
    });

    test('points of a box', () {
      const box = Size(10, 20);
      expect(const Offset(-1, 25).clampTo(box), const Offset(0, 20));
      expect(const Offset(3, 4).clampTo(const Size(-1, 0)), Offset.zero);
      expect(const Offset(1.23456, 2.34567).round(2), const Offset(1.23, 2.35));
      expect('${const Offset(-0.0001, 1e300).round(3)}'.contains('-'), isFalse);
      // Clockwise around the box.
      for (final (edge, length, depth, point) in const [
        (ShapeSide.top, 10, 20, Offset(3, 1)),
        (ShapeSide.right, 20, 10, Offset(9, 3)),
        (ShapeSide.bottom, 10, 20, Offset(7, 19)),
        (ShapeSide.left, 20, 10, Offset(1, 17)),
      ]) {
        expect(edge.lengthIn(box), length);
        expect(edge.depthIn(box), depth);
        expect(edge.pointIn(box, 3, 1), point);
      }
    });

    test('corners fit into their box', () {
      const box = Rect.fromLTWH(0, 0, 100, 40);
      for (final (radius, expected) in const [
        (Radius.circular(10), Radius.circular(10)),
        (Radius.circular(50), Radius.circular(20)),
        (Radius.circular(9999), Radius.circular(20)),
        (Radius.circular(double.infinity), Radius.circular(20)),
        (Radius.circular(-5), Radius.zero),
        (Radius.elliptical(100, 40), Radius.elliptical(50, 20)),
      ]) {
        final corners = fitCorners(box, BorderRadius.all(radius));
        for (final corner in [
          corners.tlRadius, corners.trRadius, //
          corners.blRadius, corners.brRadius,
        ]) {
          expect(corner.x, closeTo(expected.x, 1e-3), reason: '$radius');
          expect(corner.y, closeTo(expected.y, 1e-3), reason: '$radius');
        }
      }
    });

    test('all styles of a corner start and end at the same points', () {
      const center = Offset(50, 50);
      final start = center + Offset.fromDirection(-pi / 4, 10);
      final end = center + Offset.fromDirection(pi / 4, 10);
      // The tip of the corner that is cut off.
      final tip = center + Offset(10 * sqrt2, 0);
      for (final (style, middle) in [
        (CornerStyle.rounded, center + const Offset(10, 0)),
        (CornerStyle.concave, tip - const Offset(10, 0)),
        (CornerStyle.straight, (start + end) / 2),
        (CornerStyle.cutout, center),
      ]) {
        final nodes = <DynamicNode>[]
          ..addCorner(style, center, 10, -pi / 4, pi / 2);
        expect(nodes, hasLength(3), reason: style.name);
        for (final (node, position) in [
          (nodes[0], start),
          (nodes[1], middle),
          (nodes[2], end),
        ]) {
          expect(node.position, offsetMoreOrLessEquals(position),
              reason: style.name);
        }
      }
    });
  });
}
