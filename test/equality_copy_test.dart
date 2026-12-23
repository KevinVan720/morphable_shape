// Shapes are deliberately created without `const` so that equality is checked
// on distinct instances instead of canonicalized constants.
// ignore_for_file: prefer_const_constructors
// ignore_for_file: prefer_const_constructors_in_immutables

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'test_utils.dart';

/// Builds two distinct but equal instances and a list of variations that must
/// all differ from them.
class EqualityCase {
  EqualityCase(this.build, this.variations);

  final Object Function() build;
  final List<Object> Function(Object value) variations;
}

void expectValueSemantics(EqualityCase c) {
  final a = c.build();
  final b = c.build();
  expect(identical(a, b), isFalse);
  expect(a, equals(b));
  expect(a.hashCode, b.hashCode);
  // ignore: unrelated_type_equality_checks
  expect(a == 'not a shape', isFalse);
  for (final variation in c.variations(a)) {
    expect(variation, isNot(equals(a)), reason: '$variation');
  }
}

void main() {
  group('data classes', () {
    test('DynamicBorderSide', () {
      expectValueSemantics(EqualityCase(
        () => DynamicBorderSide(
          color: red,
          width: 3,
          gradient: LinearGradient(colors: [red, blue]),
          beginFraction: 0.1,
          endFraction: 0.2,
          shiftFraction: 0.3,
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.bevel,
        ),
        (v) => [
          (v as DynamicBorderSide).copyWith(color: blue),
          v.copyWith(width: 4),
          v.copyWith(gradient: LinearGradient(colors: [blue, red])),
          v.copyWith(style: BorderStyle.none),
          v.copyWith(strokeAlign: BorderSide.strokeAlignCenter),
          v.copyWith(beginFraction: 0.5),
          v.copyWith(endFraction: 0.5),
          v.copyWith(shiftFraction: 0.5),
          v.copyWith(strokeCap: StrokeCap.square),
          v.copyWith(strokeJoin: StrokeJoin.miter),
          BorderSide(color: red, width: 3),
        ],
      ));
      expect(partialBorder.copyWith(), partialBorder);
    });

    test('RectangleCornerStyles', () {
      expectValueSemantics(EqualityCase(
        () => RectangleCornerStyles.only(
            topLeft: CornerStyle.concave, bottomRight: CornerStyle.cutout),
        (v) => [
          (v as RectangleCornerStyles).copyWith(topLeft: CornerStyle.rounded),
          v.copyWith(topRight: CornerStyle.straight),
          v.copyWith(bottomLeft: CornerStyle.straight),
          v.copyWith(bottomRight: CornerStyle.rounded),
        ],
      ));
      expect(RectangleCornerStyles.all(CornerStyle.rounded),
          RectangleCornerStyles.only());
    });

    test('RectangleBorderSides', () {
      expectValueSemantics(EqualityCase(
        () => RectangleBorderSides.only(
            top: BorderSide(width: 1), left: DynamicBorderSide(width: 2)),
        (v) => [
          (v as RectangleBorderSides).copyWith(top: BorderSide.none),
          v.copyWith(bottom: BorderSide(width: 3)),
          v.copyWith(left: BorderSide.none),
          v.copyWith(right: BorderSide(width: 3)),
        ],
      ));
      expect(RectangleBorderSides.all(BorderSide.none),
          RectangleBorderSides.only());
      expect(
          RectangleBorderSides.symmetric(
              horizontal: solidBorder, vertical: gradientBorder),
          RectangleBorderSides.only(
              top: solidBorder,
              bottom: solidBorder,
              left: gradientBorder,
              right: gradientBorder));
    });

    test('ShapeShadow', () {
      expectValueSemantics(EqualityCase(
        () => ShapeShadow(
            color: red,
            offset: Offset(1, 2),
            blurRadius: 3,
            spreadRadius: 4,
            gradient: LinearGradient(colors: [red, blue])),
        (v) => [
          ShapeShadow(color: red, offset: Offset(1, 2), blurRadius: 3),
          ShapeShadow(
              color: red,
              offset: Offset(1, 2),
              blurRadius: 3,
              spreadRadius: 4,
              gradient: LinearGradient(colors: [red, blue]),
              blurStyle: BlurStyle.outer),
          (v as ShapeShadow).copyWith(color: blue),
          v.copyWith(offset: Offset(2, 1)),
          v.copyWith(blurRadius: 4),
          v.copyWith(spreadRadius: 3),
          v.copyWith(blurStyle: BlurStyle.inner),
          v.copyWith(gradient: LinearGradient(colors: [blue, red])),
        ],
      ));
      const shadow = ShapeShadow(
          color: red,
          offset: Offset(1, 2),
          blurRadius: 3,
          spreadRadius: 4,
          blurStyle: BlurStyle.solid);
      expect(shadow.copyWith(), shadow);
    });
  });

  group('shape borders', () {
    BorderSide side() => BorderSide(width: 2);
    BorderSide other() => BorderSide(width: 3);
    final cases = <String, EqualityCase>{
      'Rectangle': EqualityCase(
        () => RectangleShapeBorder(
          borderRadius: BorderRadius.circular(10),
          cornerStyles: RectangleCornerStyles.all(CornerStyle.concave),
          side: side(),
        ),
        (v) => [
          (v as RectangleShapeBorder)
              .copyWith(borderRadius: BorderRadius.circular(11)),
          v.copyWith(
              borderRadius:
                  BorderRadiusDirectional.only(topStart: Radius.circular(10))),
          v.copyWith(
              cornerStyles: RectangleCornerStyles.all(CornerStyle.cutout)),
          v.copyWith(side: other()),
          RoundedRectangleShapeBorder(
              borderRadius: BorderRadius.circular(10), side: side()),
        ],
      ),
      'RoundedRectangle': EqualityCase(
        () => RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.circular(10),
          borderSides: RectangleBorderSides.only(top: side()),
        ),
        (v) => [
          (v as RoundedRectangleShapeBorder)
              .copyWith(borderRadius: BorderRadius.circular(11)),
          v.copyWith(borderSides: RectangleBorderSides.only(left: side())),
          v.copyWith(side: side()),
          RectangleShapeBorder(
              borderRadius: BorderRadius.circular(10), side: side()),
        ],
      ),
      'RoundedRectangle with one side': EqualityCase(
        () => RoundedRectangleShapeBorder(
            borderRadius: BorderRadius.circular(10), side: side()),
        (v) => [
          (v as RoundedRectangleShapeBorder).copyWith(side: other()),
          v.copyWith(borderSides: RectangleBorderSides.all(side())),
        ],
      ),
      'Circle': EqualityCase(
        () => CircleShapeBorder(side: side()),
        (v) => [
          (v as CircleShapeBorder).copyWith(side: other()),
          CircleShapeBorder(),
        ],
      ),
      'Polygon': EqualityCase(
        () => PolygonShapeBorder(
            sides: 6,
            cornerRadius: 5,
            cornerStyle: CornerStyle.straight,
            side: side()),
        (v) => [
          (v as PolygonShapeBorder).copyWith(sides: 7),
          v.copyWith(cornerRadius: 6),
          v.copyWith(cornerStyle: CornerStyle.rounded),
          v.copyWith(side: other()),
        ],
      ),
      'Star': EqualityCase(
        () => StarShapeBorder(
            corners: 6,
            insetFraction: 0.3,
            cornerRadius: 5,
            insetRadius: 4,
            cornerStyle: CornerStyle.concave,
            insetStyle: CornerStyle.straight,
            side: side()),
        (v) => [
          (v as StarShapeBorder).copyWith(corners: 7),
          v.copyWith(insetFraction: 0.31),
          v.copyWith(cornerRadius: 6),
          v.copyWith(insetRadius: 6),
          v.copyWith(cornerStyle: CornerStyle.rounded),
          v.copyWith(insetStyle: CornerStyle.rounded),
          v.copyWith(side: other()),
        ],
      ),
      'Arc': EqualityCase(
        () => ArcShapeBorder(
            edge: ShapeSide.left,
            isOutward: false,
            arcHeight: 12,
            side: side()),
        (v) => [
          (v as ArcShapeBorder).copyWith(edge: ShapeSide.right),
          v.copyWith(isOutward: true),
          v.copyWith(arcHeight: 13),
          v.copyWith(side: other()),
        ],
      ),
      'Arrow': EqualityCase(
        () => ArrowShapeBorder(
            edge: ShapeSide.top,
            arrowHeightFraction: 0.1,
            tailWidthFraction: 0.2,
            side: side()),
        (v) => [
          (v as ArrowShapeBorder).copyWith(edge: ShapeSide.bottom),
          v.copyWith(arrowHeightFraction: 0.11),
          v.copyWith(tailWidthFraction: 0.21),
          v.copyWith(side: other()),
        ],
      ),
      'Bubble': EqualityCase(
        () => BubbleShapeBorder(
            edge: ShapeSide.left,
            cornerRadius: 3,
            arrowHeight: 4,
            arrowWidth: 5,
            arrowCenterFraction: 0.6,
            arrowHeadFraction: 0.7,
            side: side()),
        (v) => [
          (v as BubbleShapeBorder).copyWith(edge: ShapeSide.top),
          v.copyWith(cornerRadius: 1),
          v.copyWith(arrowHeight: 1),
          v.copyWith(arrowWidth: 1),
          v.copyWith(arrowCenterFraction: 0.1),
          v.copyWith(arrowHeadFraction: 0.1),
          v.copyWith(arrowOffset: 1),
          v.copyWith(side: other()),
        ],
      ),
      'Trapezoid': EqualityCase(
        () => TrapezoidShapeBorder(
            edge: ShapeSide.right, insetFraction: 0.1, side: side()),
        (v) => [
          (v as TrapezoidShapeBorder).copyWith(edge: ShapeSide.left),
          v.copyWith(insetFraction: 0.11),
          v.copyWith(side: other()),
        ],
      ),
      'Triangle': EqualityCase(
        () => TriangleShapeBorder(
            point1: Alignment(0.1, 0.2),
            point2: AlignmentDirectional(0.3, 0.4),
            point3: Alignment(0.5, 0.6),
            side: side()),
        (v) => [
          (v as TriangleShapeBorder).copyWith(point1: Alignment.center),
          v.copyWith(point2: Alignment.center),
          v.copyWith(point3: Alignment.center),
          v.copyWith(side: other()),
        ],
      ),
      'Path': EqualityCase(
        () => PathShapeBorder(path: samplePath(), side: side()),
        (v) {
          final paths = [
            for (final change in <void Function(DynamicPath path)>[
              (path) => path.moveNodeTo(0, const Offset(1, 0)),
              (path) => path.nodes[1].next = const Offset(100, 60),
              (path) => path.nodes[2].prev = null,
              (path) => path.nodes.removeLast(),
              (path) => path.resize(const Size(200, 100)),
            ])
              samplePath()..also(change),
          ];
          return [
            for (final path in paths)
              (v as PathShapeBorder).copyWith(path: path),
            (v as PathShapeBorder).copyWith(side: other()),
          ];
        },
      ),
      'A shape of an app': EqualityCase(
        () => _HouseShapeBorder(side: side()),
        (v) => [
          (v as _HouseShapeBorder).copyWith(side: other()),
          CircleShapeBorder(side: side()),
        ],
      ),
    };

    for (final entry in cases.entries) {
      test('${entry.key} has value equality', () {
        expectValueSemantics(entry.value);
      });

      test('${entry.key}.copyWith() without arguments keeps every value', () {
        final shape = entry.value.build() as MorphableShapeBorder;
        final copy = shape.copyWith();
        expect(identical(copy, shape), isFalse);
        expect(copy, shape);
        expect(copy.toJson(), shape.toJson());
      });

      test('${entry.key}.copyWith(side:) only changes the border', () {
        final shape = entry.value.build() as MorphableShapeBorder;
        const rect = Rect.fromLTWH(0, 0, 120, 80);
        final copy = shape.copyWith(side: gradientBorder);
        expect(copy.side, gradientBorder);
        List<Offset> nodes(MorphableShapeBorder shape) => [
              for (final node in shape
                  .generateOuterDynamicPath(rect,
                      textDirection: TextDirection.ltr)
                  .nodes)
                node.position,
            ];
        expect(nodes(copy), nodes(shape));
        expect(copy.copyWith(side: BorderSide.none).side, BorderSide.none);
      });
    }

    test('different shape types are never equal', () {
      final shapes = defaultShapes().values.toList();
      for (var i = 0; i < shapes.length; i++) {
        for (var j = 0; j < shapes.length; j++) {
          if (i != j) expect(shapes[i] == shapes[j], isFalse);
        }
      }
    });

    test('a path can only be changed with copyWith', () {
      final path = samplePath();
      final shape = PathShapeBorder(path: path);
      final json = shape.toJson();
      path.moveNodeTo(0, const Offset(50, 50));
      shape.path.moveNodeTo(0, const Offset(50, 50));
      shape.path.nodes.clear();
      expect(shape.toJson(), json);
      expect(shape, PathShapeBorder(path: samplePath()));
      expect(shape.copyWith(path: path).path.nodes.first.position,
          const Offset(50, 50));
    });
  });

  group('isSameMorphGeometry', () {
    test('matches shapes that share their control point layout', () {
      expect(
          RectangleShapeBorder()
              .isSameMorphGeometry(RoundedRectangleShapeBorder()),
          isTrue);
      expect(
          RoundedRectangleShapeBorder()
              .isSameMorphGeometry(RectangleShapeBorder()),
          isTrue);
      expect(CircleShapeBorder().isSameMorphGeometry(RectangleShapeBorder()),
          isTrue);
      expect(RectangleShapeBorder().isSameMorphGeometry(CircleShapeBorder()),
          isFalse);
      expect(
          PolygonShapeBorder(sides: 5)
              .isSameMorphGeometry(PolygonShapeBorder(sides: 5)),
          isTrue);
      expect(
          PolygonShapeBorder(sides: 5)
              .isSameMorphGeometry(PolygonShapeBorder(sides: 6)),
          isFalse);
      expect(
          StarShapeBorder(corners: 5)
              .isSameMorphGeometry(StarShapeBorder(corners: 5)),
          isTrue);
      expect(
          StarShapeBorder(corners: 5)
              .isSameMorphGeometry(StarShapeBorder(corners: 6)),
          isFalse);
      expect(
          ArcShapeBorder()
              .isSameMorphGeometry(ArcShapeBorder(isOutward: false)),
          isTrue);
      expect(
          ArcShapeBorder()
              .isSameMorphGeometry(ArcShapeBorder(edge: ShapeSide.top)),
          isFalse);
      expect(
          ArrowShapeBorder()
              .isSameMorphGeometry(ArrowShapeBorder(edge: ShapeSide.left)),
          isFalse);
      expect(
          BubbleShapeBorder().isSameMorphGeometry(BubbleShapeBorder()), isTrue);
      expect(
          TrapezoidShapeBorder()
              .isSameMorphGeometry(TrapezoidShapeBorder(edge: ShapeSide.left)),
          isTrue);
      expect(TriangleShapeBorder().isSameMorphGeometry(TriangleShapeBorder()),
          isTrue);
      expect(TriangleShapeBorder().isSameMorphGeometry(TrapezoidShapeBorder()),
          isFalse);
    });
  });

  test('shapes of an app are not mixed up if they have no ==', () {
    const rect = Rect.fromLTWH(0, 0, 100, 60);
    for (final top in const [0.1, 0.9]) {
      final shape = _RoofShapeBorder(top);
      expect(shape.getOuterPath(rect).contains(Offset(100 * top, 5)), isTrue);
      expect(shape.getOuterPath(rect).contains(Offset(100 - 100 * top, 5)),
          isFalse);
      final halfway = ShapeBorder.lerp(shape, const CircleShapeBorder(), 0.5)!;
      expect(halfway.getOuterPath(rect).getBounds().isEmpty, isFalse);
    }
  });

  test('a class of an app does not equal the one it extends', () {
    final triangle = DynamicPath(size: const Size(100, 100), nodes: [
      DynamicNode(position: Offset.zero),
      DynamicNode(position: const Offset(100, 0)),
      DynamicNode(position: const Offset(0, 100)),
    ]);
    for (final (mine, original) in [
      (_MyArc(), ArcShapeBorder()),
      (_MyArrow(), ArrowShapeBorder()),
      (_MyBubble(), BubbleShapeBorder()),
      (_MyCircle(), CircleShapeBorder()),
      (
        _MyMorph(begin: CircleShapeBorder(), end: StarShapeBorder(), t: 0.5),
        MorphShapeBorder(
            begin: CircleShapeBorder(), end: StarShapeBorder(), t: 0.5)
      ),
      (_MyPath(path: triangle), PathShapeBorder(path: triangle)),
      (_MyPolygon(), PolygonShapeBorder()),
      (_MyRectangle(), RectangleShapeBorder()),
      (_MyRoundedRectangle(), RoundedRectangleShapeBorder()),
      (_MyStar(), StarShapeBorder()),
      (_MyTrapezoid(), TrapezoidShapeBorder()),
      (_MyTriangle(), TriangleShapeBorder()),
      (_MyCornerStyles(), RectangleCornerStyles.all(CornerStyle.concave)),
      (_MyBorderSides(), RectangleBorderSides.all(solidBorder)),
    ]) {
      expect(mine, mine);
      expect(mine == original, isFalse, reason: '$mine');
      expect(original == mine, isFalse, reason: '$mine');
    }
  });

  group('scale', () {
    test('makes everything that is in pixels larger', () {
      for (final MapEntry(key: name, value: shape) in sampleShapes().entries) {
        const size = Size(120, 80);
        final large = shape.scale(3);
        final nodes = shape.generateOuterDynamicPath(Offset.zero & size).nodes;
        final largeNodes =
            large.generateOuterDynamicPath(Offset.zero & size * 3).nodes;
        expect(largeNodes, hasLength(nodes.length), reason: name);
        for (int i = 0; i < nodes.length; i++) {
          expect(largeNodes[i].position,
              offsetMoreOrLessEquals(nodes[i].position * 3, epsilon: 0.01),
              reason: name);
        }
        expect(large.dimensions, shape.dimensions * 3, reason: name);
      }
    });

    test('keeps everything else', () {
      expect(partialBorder.scale(2), partialBorder.copyWith(width: 6));
      expect(
          StarShapeBorder(
                  corners: 5,
                  insetFraction: 0.3,
                  cornerRadius: 4,
                  insetRadius: 2,
                  side: outsideBorder)
              .scale(0.5),
          StarShapeBorder(
              corners: 5,
              insetFraction: 0.3,
              cornerRadius: 2,
              insetRadius: 1,
              side: outsideBorder.copyWith(width: 2.5)));
    });

    test('to nothing hides the border', () {
      for (final shape in sampleShapes().values) {
        final nothing = shape.scale(0);
        expect(nothing.side.style, BorderStyle.none);
        expect(nothing.dimensions, EdgeInsets.zero);
      }
    });
  });
}

extension on DynamicPath {
  void also(void Function(DynamicPath path) change) => change(this);
}

/// The one from the documentation of [MorphableShapeBorder].
class _HouseShapeBorder extends MorphableShapeBorder {
  const _HouseShapeBorder({super.side});

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    return DynamicPath(size: rect.size, nodes: [
      DynamicNode(position: rect.topCenter),
      DynamicNode(position: rect.centerRight),
      DynamicNode(position: rect.bottomRight),
      DynamicNode(position: rect.bottomLeft),
      DynamicNode(position: rect.centerLeft),
    ]);
  }

  @override
  _HouseShapeBorder copyWith({BorderSide? side}) =>
      _HouseShapeBorder(side: side ?? this.side);

  @override
  Map<String, dynamic> toJson() => {'type': 'House'};

  @override
  bool operator ==(Object other) =>
      other is _HouseShapeBorder && other.side == side;

  @override
  int get hashCode => side.hashCode;
}

/// A shape of an app that has neither `==` nor a way to save it.
class _RoofShapeBorder extends MorphableShapeBorder {
  const _RoofShapeBorder(this.top);

  final double top;

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    return DynamicPath(size: rect.size, nodes: [
      DynamicNode(position: Offset(rect.width * top, 0)),
      DynamicNode(position: rect.size.bottomRight(Offset.zero)),
      DynamicNode(position: rect.size.bottomLeft(Offset.zero)),
    ]);
  }

  @override
  _RoofShapeBorder copyWith({BorderSide? side}) => this;

  @override
  Map<String, dynamic> toJson() => throw UnimplementedError();
}

class _MyArc extends ArcShapeBorder {}

class _MyArrow extends ArrowShapeBorder {}

class _MyBubble extends BubbleShapeBorder {}

class _MyCircle extends CircleShapeBorder {}

class _MyMorph extends MorphShapeBorder {
  _MyMorph({required super.begin, required super.end, required super.t});
}

class _MyPath extends PathShapeBorder {
  _MyPath({required super.path});
}

class _MyPolygon extends PolygonShapeBorder {}

class _MyRectangle extends RectangleShapeBorder {}

class _MyRoundedRectangle extends RoundedRectangleShapeBorder {}

class _MyStar extends StarShapeBorder {}

class _MyTrapezoid extends TrapezoidShapeBorder {}

class _MyTriangle extends TriangleShapeBorder {}

class _MyCornerStyles extends RectangleCornerStyles {
  _MyCornerStyles() : super.all(CornerStyle.concave);
}

class _MyBorderSides extends RectangleBorderSides {
  _MyBorderSides() : super.all(solidBorder);
}
