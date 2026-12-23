import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'outline_utils.dart';
import 'test_utils.dart';

void main() {
  group('outer path of every shape', () {
    for (final entry in sampleShapes().entries) {
      final name = entry.key;
      final shape = entry.value;

      for (final size in sampleSizes) {
        test('$name in $size stays within its rect', () {
          final rect = Offset.zero & size;
          final dynamicPath = shape.generateOuterDynamicPath(rect);
          expect(dynamicPath.nodes.length, greaterThanOrEqualTo(3));
          expectNodesWithin(dynamicPath, rect);

          final path = shape.getOuterPath(rect);
          final bounds = path.getBounds();
          expect(rect.inflate(0.01).contains(bounds.topLeft), isTrue);
          expect(rect.inflate(0.01).contains(bounds.bottomRight), isTrue);
          expect(bounds.width, greaterThan(size.width * 0.5));
          expect(bounds.height, greaterThan(size.height * 0.5));
          expect(path.contains(rect.center), isTrue);
          expect(path.contains(rect.topLeft - const Offset(1, 1)), isFalse);
          expect(path.contains(rect.bottomRight + const Offset(1, 1)), isFalse);
        });
      }

      test('$name outer path follows the rect offset', () {
        const size = Size(120, 90);
        const offset = Offset(37, -12);
        final atOrigin = shape.getOuterPath(Offset.zero & size).getBounds();
        final shifted = shape.getOuterPath(offset & size).getBounds();
        expect(shifted, rectCloseTo(atOrigin.shift(offset), epsilon: 1e-3));

        final innerAtOrigin =
            shape.getInnerPath(Offset.zero & size).getBounds();
        final innerShifted = shape.getInnerPath(offset & size).getBounds();
        expect(innerShifted,
            rectCloseTo(innerAtOrigin.shift(offset), epsilon: 1e-3));
      });

      test('$name generates the same path when asked twice', () {
        const rect = Rect.fromLTWH(0, 0, 150, 100);
        final first = shape.getOuterPath(rect).getBounds();
        shape.getOuterPath(const Rect.fromLTWH(0, 0, 30, 300));
        final second = shape.getOuterPath(rect).getBounds();
        expect(second, rectCloseTo(first, epsilon: 1e-3));
      });

      for (final size in const [Size.zero, Size(100, 0), Size(0, 100)]) {
        test('$name handles the degenerate size $size', () {
          final rect = const Offset(10, 20) & size;
          final path = shape.getOuterPath(rect);
          final bounds = path.getBounds();
          expect(bounds.left.isFinite && bounds.top.isFinite, isTrue);
          expect(bounds.right.isFinite && bounds.bottom.isFinite, isTrue);
          expect(rect.inflate(0.01).contains(bounds.topLeft), isTrue);
          shape.getInnerPath(rect);
          paintShape(shape, rect);
        });
      }
    }
  });

  group('node counts (characterization)', () {
    // These document the number of control points every shape uses, which is
    // what the morphing algorithm relies on.
    const expected = {
      'Rectangle': [12, 12, 12],
      'RoundedRectangle': [12, 12, 12],
      'Circle': [12, 12, 12],
      'Polygon': [15, 15, 15],
      'Star': [24, 24, 24],
      'Arc': [7, 7, 7],
      'Arrow': [7, 7, 7],
      'Bubble': [15, 15, 15],
      'Trapezoid': [4, 4, 4],
      'Triangle': [3, 3, 3],
      'Path': [3, 3, 3],
    };
    final shapes = defaultShapes();
    for (final entry in expected.entries) {
      test(entry.key, () {
        final counts = [
          for (final size in sampleSizes)
            shapes[entry.key]!
                .generateOuterDynamicPath(Offset.zero & size)
                .nodes
                .length
        ];
        expect(counts, entry.value);
      });
    }

    test('polygon and star scale with sides and corners', () {
      for (final sides in [3, 4, 7, 12]) {
        for (final style in CornerStyle.values) {
          final polygon = PolygonShapeBorder(sides: sides, cornerStyle: style);
          expect(
              polygon
                  .generateOuterDynamicPath(const Rect.fromLTWH(0, 0, 100, 100))
                  .nodes
                  .length,
              3 * sides);
        }
        final star = StarShapeBorder(corners: sides);
        expect(
            star
                .generateOuterDynamicPath(const Rect.fromLTWH(0, 0, 100, 100))
                .nodes
                .length,
            6 * sides);
      }
    });
  });

  group('specific geometry', () {
    const rect = Rect.fromLTWH(0, 0, 200, 100);

    test('default rectangle is the rect', () {
      final path = const RectangleShapeBorder().getOuterPath(rect);
      expect(path.getBounds(), rectCloseTo(rect, epsilon: 1e-6));
      expect(path.contains(const Offset(1, 1)), isTrue);
      expect(path.contains(const Offset(199, 99)), isTrue);
    });

    test('rounded corners cut the corner', () {
      const shape = RectangleShapeBorder(
          borderRadius: BorderRadius.all(Radius.circular(40)));
      final path = shape.getOuterPath(rect);
      expect(path.contains(const Offset(2, 2)), isFalse);
      expect(path.contains(const Offset(40, 2)), isTrue);
      expect(path.contains(const Offset(100, 50)), isTrue);
    });

    test('corner radii are scaled down like CSS when too large', () {
      const shape = RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.all(Radius.circular(1000)));
      final path = shape.getOuterPath(rect);
      expect(path.getBounds(), rectCloseTo(rect, epsilon: 1e-3));
      // a stadium: both short sides are half circles of radius 50
      expect(path.contains(const Offset(100, 1)), isTrue);
      expect(path.contains(const Offset(3, 3)), isFalse);
      expect(path.contains(const Offset(1, 50)), isTrue);
    });

    test('rounded rectangle inner path is deflated by the border widths', () {
      const shape = RoundedRectangleShapeBorder(
          borderSides: RectangleBorderSides.only(
        top: DynamicBorderSide(width: 5),
        right: DynamicBorderSide(width: 10),
        bottom: DynamicBorderSide(width: 15),
        left: DynamicBorderSide(width: 20),
      ));
      final inner = shape.getInnerPath(rect).getBounds();
      expect(inner, rectCloseTo(const Rect.fromLTRB(20, 5, 190, 85)));
    });

    test('the inner path leaves out the part of the border that is inside', () {
      for (final (align, width) in const [
        (BorderSide.strokeAlignInside, 10.0),
        (BorderSide.strokeAlignCenter, 5.0),
        (BorderSide.strokeAlignOutside, 0.0),
      ]) {
        final side = BorderSide(width: 10, strokeAlign: align);
        final inside = rect.deflate(width);
        for (final shape in [
          CircleShapeBorder(side: side),
          RectangleShapeBorder(side: side),
          RoundedRectangleShapeBorder(side: side),
        ]) {
          expect(shape.getInnerPath(rect).getBounds(),
              rectCloseTo(inside, epsilon: 0.1),
              reason: '$shape');
          expect(shape.getOuterPath(rect).getBounds(),
              rectCloseTo(rect, epsilon: 0.1));
        }
      }
      // A border that isn't drawn takes no room.
      expect(
          const CircleShapeBorder(
                  side: BorderSide(width: 10, style: BorderStyle.none))
              .getInnerPath(rect)
              .getBounds(),
          rectCloseTo(rect, epsilon: 0.1));
    });

    test('the inner path is empty if the border fills the shape', () {
      const huge = BorderSide(width: 500);
      for (final shape in const <MorphableShapeBorder>[
        CircleShapeBorder(side: huge),
        StarShapeBorder(side: huge),
        RectangleShapeBorder(side: huge),
        RoundedRectangleShapeBorder(
            borderSides: RectangleBorderSides.all(huge)),
      ]) {
        final bounds = shape.getInnerPath(rect).getBounds();
        expect(bounds.width * bounds.height, lessThan(0.01), reason: '$shape');
      }
    });

    test('circle is an ellipse filling the rect', () {
      final path = const CircleShapeBorder().getOuterPath(rect);
      expect(path.getBounds(), rectCloseTo(rect, epsilon: 0.1));
      expect(path.contains(const Offset(3, 3)), isFalse);
      expect(path.contains(const Offset(100, 50)), isTrue);
      expect(path.contains(const Offset(2, 50)), isTrue);
    });

    test('triangle with its default vertices', () {
      final path = const TriangleShapeBorder().getOuterPath(rect);
      expect(path.contains(const Offset(100, 90)), isTrue);
      expect(path.contains(const Offset(10, 90)), isFalse);
      expect(path.contains(const Offset(190, 90)), isFalse);
    });

    test('triangle goes around clockwise, wherever its points are', () {
      final random = Random(5);
      Alignment point() =>
          Alignment(random.nextDouble() * 2 - 1, random.nextDouble() * 2 - 1);
      for (int i = 0; i < 300; i++) {
        final shape = TriangleShapeBorder(
            point1: point(), point2: point(), point3: point());
        final outline = outlineOf(shape, rect.size);
        expect(outline.length, 3, reason: '$shape');
        expect(outline.signedArea, greaterThan(-0.1), reason: '$shape');
      }
    });

    test('trapezoid insets the requested side', () {
      final path =
          const TrapezoidShapeBorder(edge: ShapeSide.top, insetFraction: 0.25)
              .getOuterPath(rect);
      expect(path.contains(const Offset(10, 2)), isFalse);
      expect(path.contains(const Offset(10, 98)), isTrue);
    });

    test('arrow points to its side', () {
      final path =
          const ArrowShapeBorder(edge: ShapeSide.right).getOuterPath(rect);
      expect(path.contains(const Offset(198, 50)), isTrue);
      expect(path.contains(const Offset(198, 5)), isFalse);
      expect(path.contains(const Offset(2, 50)), isTrue);
      expect(path.contains(const Offset(2, 5)), isFalse);
    });

    test('bubble leaves room for its arrow', () {
      final path =
          const BubbleShapeBorder(edge: ShapeSide.bottom).getOuterPath(rect);
      expect(path.contains(const Offset(100, 98)), isTrue);
      expect(path.contains(const Offset(20, 90)), isFalse);
      expect(path.contains(const Offset(20, 70)), isTrue);
    });

    test('arc bulges outwards or inwards', () {
      final outward =
          const ArcShapeBorder(edge: ShapeSide.bottom, arcHeight: 20)
              .getOuterPath(rect);
      expect(outward.contains(const Offset(100, 98)), isTrue);
      expect(outward.contains(const Offset(3, 98)), isFalse);
      final inward = const ArcShapeBorder(
              edge: ShapeSide.bottom, isOutward: false, arcHeight: 20)
          .getOuterPath(rect);
      expect(inward.contains(const Offset(100, 95)), isFalse);
      expect(inward.contains(const Offset(3, 95)), isTrue);
    });

    test('an arc without a height is a rectangle', () {
      for (final edge in ShapeSide.values) {
        for (final isOutward in [true, false]) {
          final shape =
              ArcShapeBorder(edge: edge, arcHeight: 0, isOutward: isOutward);
          // It has the nodes of an arc, to become one.
          expect(shape.generateOuterDynamicPath(rect).nodes, hasLength(7));
          expect(
              farthest(
                  pointsOfPath(shape.getOuterPath(rect)),
                  pointsOfPath(const RectangleShapeBorder().getOuterPath(rect),
                      step: 0.5)),
              lessThan(0.3));
        }
      }
    });

    test('an arc is not higher than half a circle, or half of the box', () {
      const high = ArcShapeBorder(arcHeight: 500);
      // The box is 200 wide and 100 high, so half of its height is the limit.
      expect(high.getOuterPath(rect).contains(const Offset(1, 49)), isTrue);
      expect(high.getOuterPath(rect).contains(const Offset(1, 60)), isFalse);
      const tall = Rect.fromLTWH(0, 0, 100, 200);
      expect(high.getOuterPath(tall).contains(const Offset(1, 149)), isTrue);
      expect(high.getOuterPath(tall).contains(const Offset(1, 160)), isFalse);
    });

    test('a bubble keeps its sizes in every box', () {
      for (final size in const [Size(80, 60), Size(400, 60), Size(400, 300)]) {
        final box = Offset.zero & size;
        for (final edge in ShapeSide.values) {
          final bubble = BubbleShapeBorder(
              edge: edge, cornerRadius: 0, arrowHeight: 10, arrowWidth: 16);
          final path = bubble.getOuterPath(box);
          // In the middle of its edge: next to the tip, and at the bubble.
          final middle = box.center;
          final (tip, across) = switch (edge) {
            ShapeSide.top => (box.topCenter, const Offset(0, 1)),
            ShapeSide.right => (box.centerRight, const Offset(-1, 0)),
            ShapeSide.bottom => (box.bottomCenter, const Offset(0, -1)),
            ShapeSide.left => (box.centerLeft, const Offset(1, 0)),
          };
          final along = Offset(across.dy, across.dx);
          expect(path.contains(tip + across), isTrue);
          expect(path.contains(tip + across + along * 2), isFalse);
          expect(path.contains(tip + across * 9.5 + along * 7), isTrue);
          expect(path.contains(tip + across * 9.5 + along * 9), isFalse);
          expect(path.contains(tip + across * 11 + along * 9), isTrue);
          expect(path.contains(middle), isTrue);
        }
      }
    });

    test('the arrow of a bubble goes from the left to the right', () {
      for (final edge in [ShapeSide.top, ShapeSide.bottom]) {
        final bubble = BubbleShapeBorder(
            edge: edge, arrowCenterFraction: 0.25, arrowHeadFraction: 0);
        final y = edge == ShapeSide.top ? 0.5 : 99.5;
        final tip = [
          for (double x = 0; x < 200; x++)
            if (bubble.getOuterPath(rect).contains(Offset(x + 0.25, y))) x,
        ];
        expect(tip, isNotEmpty);
        expect(tip.last, lessThan(5));
      }
      // From the top to the bottom.
      for (final edge in [ShapeSide.left, ShapeSide.right]) {
        final low = BubbleShapeBorder(edge: edge, arrowCenterFraction: 0.75);
        final x = edge == ShapeSide.left ? 1.0 : 199.0;
        expect(low.getOuterPath(rect).contains(Offset(x, 75)), isTrue);
        expect(low.getOuterPath(rect).contains(Offset(x, 25)), isFalse);
        // Its head is in the middle, and comes from below.
        final bubble = low.copyWith(arrowHeadFraction: 0.5);
        expect(bubble.getOuterPath(rect).contains(Offset(x, 52)), isTrue);
        expect(bubble.getOuterPath(rect).contains(Offset(x, 48)), isFalse);
      }
    });

    test('the arrow of a bubble can stay near an end', () {
      const height = 12.0;
      for (final edge in ShapeSide.values) {
        for (final length in const [80.0, 200.0, 500.0]) {
          final isWide = edge == ShapeSide.top || edge == ShapeSide.bottom;
          final size = isWide ? Size(length, 60) : Size(60, length);
          for (final (fraction, offset, center) in [
            (0.0, 24.0, 24.0),
            (1.0, -24.0, length - 24),
            (0.5, 10.0, length / 2 + 10),
            // Not further than the end.
            (0.0, -10.0, 0.0),
            (1.0, 10.0, length),
          ]) {
            final bubble = BubbleShapeBorder(
                edge: edge, arrowCenterFraction: fraction, arrowOffset: offset);
            final tips = [
              for (final node
                  in bubble.generateOuterDynamicPath(Offset.zero & size).nodes)
                if (switch (edge) {
                  ShapeSide.top => node.position.dy < height / 2,
                  ShapeSide.right => node.position.dx > 60 - height / 2,
                  ShapeSide.bottom => node.position.dy > 60 - height / 2,
                  ShapeSide.left => node.position.dx < height / 2,
                })
                  isWide ? node.position.dx : node.position.dy,
            ];
            expect(tips, [closeTo(center, 1e-3)], reason: '$bubble, $size');
          }
        }
      }
      // The head moves with it, and everything has the same scale.
      const leaning = BubbleShapeBorder(
          arrowCenterFraction: 0.1, arrowHeadFraction: 0.2, arrowOffset: 15);
      final nodes = leaning.generateOuterDynamicPath(rect).nodes;
      expect(nodes.where((node) => node.position.dy > 99).single.position.dx,
          closeTo(200 * 0.2 + 15, 1e-3));
      expect(leaning.scale(2).arrowOffset, 30);
    });

    test('a box with four borders can be thinner than them', () {
      const shape = RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
          borderSides: RectangleBorderSides.only(
              top: BorderSide(width: 3),
              bottom: BorderSide(width: 2),
              left: BorderSide(width: 7)));
      for (final size in [
        for (double length = 0; length <= 8; length += 0.1) ...[
          Size(200, length),
          Size(length, 200),
          Size(length, length),
        ],
      ]) {
        final box = Offset.zero & size;
        final inner = shape.getInnerPath(box).getBounds();
        expect(inner.isFinite, isTrue);
        expect(box.inflate(1e-3).expandToInclude(inner), box.inflate(1e-3));
        expect(shape.getOuterPath(box).getBounds().isFinite, isTrue);
      }
    });

    test('star with a straight inset is a polygon-like star', () {
      final path = const StarShapeBorder(corners: 5, insetFraction: 0)
          .getOuterPath(const Rect.fromLTWH(0, 0, 100, 100));
      expect(path.contains(const Offset(50, 50)), isTrue);
      expect(path.contains(const Offset(50, 2)), isTrue);
    });

    test('star that is cut in all the way is still a star', () {
      const size = Size(100, 100);
      for (final radius in const [0.0, 4.0]) {
        final star = StarShapeBorder(
            corners: 5, cornerRadius: radius, insetRadius: radius);
        final thin = outlineOf(star.copyWith(insetFraction: 1), size);
        expect(thin.length, outlineOf(star, size).length);
        expect(thin.nodeBounds.isFinite, isTrue);
        // Lines from the middle to its five corners.
        for (int i = 0; i < thin.length; i++) {
          final way = thin.pointAt(i, 0) - size.center(Offset.zero);
          if (way.distance < 1) continue;
          final angle = (way.direction + pi / 2) / (2 * pi / 5);
          expect(angle - angle.round(), closeTo(0, 0.02), reason: '$way');
        }
      }
    });

    test('corners in pixels are as large in every box', () {
      for (final size in const [Size(100, 100), Size(300, 300)]) {
        final box = Offset.zero & size;
        // With a cut, the corner is missing up to where the cut is.
        const polygon = PolygonShapeBorder(
            sides: 4, cornerRadius: 10, cornerStyle: CornerStyle.cutout);
        final path = polygon.getOuterPath(box);
        final middle = size.width / 2;
        // The corner of the square on its tip is cut out to a depth of 10 * √2.
        expect(path.contains(Offset(middle, 13)), isFalse);
        expect(path.contains(Offset(middle, 15)), isTrue);
      }
    });

    test('path shape scales its path to the rect', () {
      final shape = PathShapeBorder(path: samplePath());
      final bounds = shape.getOuterPath(rect).getBounds();
      expect(bounds, rectCloseTo(rect, epsilon: 0.5));
    });

    test('painting or measuring a path shape does not modify its path', () {
      final path = DynamicPath(size: const Size(100, 100), nodes: [
        DynamicNode(position: const Offset(0, 0)),
        DynamicNode(position: const Offset(0.01, 0.01)),
        DynamicNode(position: const Offset(100, 0)),
        DynamicNode(position: const Offset(100, 100)),
      ]);
      final shape = PathShapeBorder(path: path, side: solidBorder);
      final json = shape.toJson();
      shape.getOuterPath(rect);
      shape.getInnerPath(rect);
      paintShape(shape, rect);
      expect(path.size, const Size(100, 100));
      expect(path.nodes.length, 4);
      expect(shape.toJson(), json);
    });
  });

  group('has the same outline as in Flutter:', () {
    final random = Random(1);
    Radius radius(double most) => Radius.elliptical(
        random.nextDouble() * most, random.nextDouble() * most);

    void expectSame(ShapeBorder shape, ShapeBorder expected, Size size,
        {TextDirection? textDirection}) {
      expectSamePath(
          shape.getOuterPath(Offset.zero & size, textDirection: textDirection),
          expected.getOuterPath(Offset.zero & size,
              textDirection: textDirection),
          reason: '$expected in $size');
    }

    test('rounded corners, also if they are too large', () {
      for (int i = 0; i < 40; i++) {
        final size = Size(
            20 + random.nextDouble() * 200, 20 + random.nextDouble() * 200);
        // Many of them don't fit next to each other.
        final [
          topLeft,
          topRight,
          bottomLeft,
          bottomRight
        ] = [for (int k = 0; k < 4; k++) radius(i.isEven ? 150 : 30)];
        final corners = BorderRadius.only(
          topLeft: topLeft,
          topRight: topRight,
          bottomLeft: bottomLeft,
          bottomRight: bottomRight,
        );
        final expected = RoundedRectangleBorder(borderRadius: corners);
        expectSame(RectangleShapeBorder(borderRadius: corners), expected, size);
        expectSame(
            RoundedRectangleShapeBorder(borderRadius: corners), expected, size);
      }
    });

    test('corners that follow the text direction', () {
      const corners = BorderRadiusDirectional.only(
          topStart: Radius.circular(30), bottomEnd: Radius.elliptical(20, 50));
      const expected = RoundedRectangleBorder(borderRadius: corners);
      for (final direction in TextDirection.values) {
        for (final shape in const <MorphableShapeBorder>[
          RectangleShapeBorder(borderRadius: corners),
          RoundedRectangleShapeBorder(borderRadius: corners),
        ]) {
          expectSame(shape, expected, const Size(200, 100),
              textDirection: direction);
        }
      }
    });

    test('beveled corners', () {
      for (int i = 0; i < 20; i++) {
        final corners = BorderRadius.all(radius(40));
        expectSame(
          RectangleShapeBorder(
            borderRadius: corners,
            cornerStyles: const RectangleCornerStyles.all(CornerStyle.straight),
          ),
          BeveledRectangleBorder(borderRadius: corners),
          const Size(200, 100),
        );
      }
    });

    test('ovals', () {
      for (final size in sampleSizes) {
        expectSame(const CircleShapeBorder(), const OvalBorder(), size);
      }
    });

    test('the inside of a border', () {
      const rect = Rect.fromLTWH(0, 0, 200, 100);
      const corners = BorderRadius.only(
          topLeft: Radius.circular(40), topRight: Radius.circular(6));
      for (final align in const [-1.0, -0.4, 0.0, 1.0]) {
        final side = BorderSide(width: 12, strokeAlign: align);
        final expected =
            RoundedRectangleBorder(borderRadius: corners, side: side)
                .getInnerPath(rect);
        for (final shape in [
          RectangleShapeBorder(borderRadius: corners, side: side),
          RoundedRectangleShapeBorder(borderRadius: corners, side: side),
          if (align == -1)
            RoundedRectangleShapeBorder(
                borderRadius: corners,
                borderSides: RectangleBorderSides.all(side)),
        ]) {
          expectSamePath(shape.getInnerPath(rect), expected, reason: '$shape');
        }
      }
    });
  });

  test('points of a triangle follow the text direction', () {
    const box = Rect.fromLTWH(0, 0, 100, 60);
    const triangle = TriangleShapeBorder(
        point1: AlignmentDirectional.topStart,
        point2: AlignmentDirectional.bottomStart,
        point3: AlignmentDirectional.centerEnd);
    for (final (direction, inside, outside) in const [
      (TextDirection.ltr, Offset(5, 10), Offset(95, 10)),
      (TextDirection.rtl, Offset(95, 10), Offset(5, 10)),
    ]) {
      final path = triangle.getOuterPath(box, textDirection: direction);
      expect(path.contains(inside), isTrue);
      expect(path.contains(outside), isFalse);
    }
  });

  test('shapes that follow the text direction say that it is missing', () {
    const box = Rect.fromLTWH(0, 0, 100, 60);
    for (final shape in const <ShapeBorder>[
      RectangleShapeBorder(
          borderRadius:
              BorderRadiusDirectional.only(topStart: Radius.circular(9))),
      TriangleShapeBorder(point1: AlignmentDirectional.topStart),
    ]) {
      expect(() => shape.getOuterPath(box), throwsAssertionError);
    }
  });

  group('dimensions', () {
    test('outlined shapes use the border width on every side', () {
      for (final shape in [
        const RectangleShapeBorder(side: solidBorder),
        const CircleShapeBorder(side: solidBorder),
        const PolygonShapeBorder(side: solidBorder),
        const StarShapeBorder(side: solidBorder),
        const ArcShapeBorder(side: solidBorder),
        const ArrowShapeBorder(side: solidBorder),
        const BubbleShapeBorder(side: solidBorder),
        const TrapezoidShapeBorder(side: solidBorder),
        const TriangleShapeBorder(side: solidBorder),
        PathShapeBorder(path: samplePath(), side: solidBorder),
      ]) {
        expect(shape.dimensions, const EdgeInsets.all(4), reason: '$shape');
      }
      expect(const CircleShapeBorder().dimensions, EdgeInsets.zero);
    });

    test('are only as wide as the part of the border that is inside', () {
      for (final (align, width) in const [
        (BorderSide.strokeAlignInside, 8.0),
        (BorderSide.strokeAlignCenter, 4.0),
        (BorderSide.strokeAlignOutside, 0.0),
      ]) {
        final side = BorderSide(width: 8, strokeAlign: align);
        expect(StarShapeBorder(side: side).dimensions, EdgeInsets.all(width));
        expect(RoundedRectangleShapeBorder(side: side).dimensions,
            EdgeInsets.all(width));
      }
    });

    test('rounded rectangle uses each side width', () {
      const shape = RoundedRectangleShapeBorder(
          borderSides: RectangleBorderSides.only(
        top: DynamicBorderSide(width: 1),
        right: DynamicBorderSide(width: 2),
        bottom: DynamicBorderSide(width: 3),
        left: DynamicBorderSide(width: 4),
      ));
      expect(shape.dimensions,
          const EdgeInsets.only(top: 1, right: 2, bottom: 3, left: 4));
    });
  });
}
