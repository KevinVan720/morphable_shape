import 'package:flutter/material.dart';
import 'package:flutter_shape_editor/editor/dart_code.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

const border = BorderSide(color: Color(0xFF3F51B5), width: 8);

void main() {
  test('a shape with the default values has none in its code', () {
    expect(dartCodeOf(const CircleShapeBorder()), 'CircleShapeBorder()');
    expect(dartCodeOf(const StarShapeBorder(corners: 4)), 'StarShapeBorder()');
  });

  test('the code has the values that are not the default', () {
    expect(dartCodeOf(const StarShapeBorder(corners: 6)),
        'StarShapeBorder(corners: 6)');
    expect(
      dartCodeOf(const BubbleShapeBorder(
          edge: ShapeSide.left, arrowCenterFraction: 0.25, side: border)),
      '''
BubbleShapeBorder(
  edge: ShapeSide.left,
  arrowCenterFraction: 0.25,
  side: BorderSide(
    color: Color(0xFF3F51B5),
    width: 8,
  ),
)''',
    );
    expect(
      dartCodeOf(const BubbleShapeBorder(
          arrowCenterFraction: 1, arrowHeadFraction: 0.5, arrowOffset: -24)),
      '''
BubbleShapeBorder(
  arrowCenterFraction: 1,
  arrowHeadFraction: 0.5,
  arrowOffset: -24,
)''',
    );
    expect(
      dartCodeOf(const TriangleShapeBorder(
          point1: Alignment(-0.5, 1), point2: Alignment.centerRight)),
      '''
TriangleShapeBorder(
  point1: Alignment(-0.5, 1),
  point2: Alignment.centerRight,
)''',
    );
  });

  test('corners and sides that are the same are written only once', () {
    expect(
      dartCodeOf(RectangleShapeBorder(
          borderRadius: BorderRadius.circular(24),
          cornerStyles:
              const RectangleCornerStyles.only(topRight: CornerStyle.concave))),
      '''
RectangleShapeBorder(
  borderRadius: BorderRadius.all(Radius.circular(24)),
  cornerStyles: RectangleCornerStyles.only(
    topRight: CornerStyle.concave,
  ),
)''',
    );
    expect(
      dartCodeOf(const RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.only(topLeft: Radius.elliptical(20, 10.5)),
          borderSides: RectangleBorderSides.only(
              left: border,
              bottom: DynamicBorderSide(
                  width: 2,
                  gradient:
                      LinearGradient(colors: [Colors.white, Colors.black]))))),
      '''
RoundedRectangleShapeBorder(
  borderRadius: BorderRadius.only(
    topLeft: Radius.elliptical(20, 10.5),
  ),
  borderSides: RectangleBorderSides.only(
    bottom: DynamicBorderSide(
      width: 2,
      gradient: LinearGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFF000000)],
      ),
    ),
    left: BorderSide(
      color: Color(0xFF3F51B5),
      width: 8,
    ),
  ),
)''',
    );
  });

  test('the code of a path has all of its points', () {
    final path = DynamicPath(size: const Size(100, 50), nodes: [
      DynamicNode(position: Offset.zero),
      DynamicNode(position: const Offset(100, 0), next: const Offset(100, 20)),
      DynamicNode(position: const Offset(50, 50), prev: const Offset(70.5, 50)),
    ]);
    expect(dartCodeOf(PathShapeBorder(path: path)), '''
PathShapeBorder(
  path: DynamicPath(
    size: Size(100, 50),
    nodes: [
      DynamicNode(position: Offset(0, 0)),
      DynamicNode(
        position: Offset(100, 0),
        next: Offset(100, 20),
      ),
      DynamicNode(
        position: Offset(50, 50),
        prev: Offset(70.5, 50),
      ),
    ],
  ),
)''');
  });
}
