import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';

const Color red = Color(0xFFFF0000);
const Color green = Color(0xFF00FF00);
const Color blue = Color(0xFF0000FF);
const Color translucent = Color(0x80123456);

const LinearGradient linearGradient = LinearGradient(colors: [red, blue]);
const RadialGradient radialGradient = RadialGradient(colors: [green, red]);
const SweepGradient sweepGradient = SweepGradient(colors: [blue, green]);

const DynamicBorderSide solidBorder = DynamicBorderSide(width: 4, color: red);
const DynamicBorderSide gradientBorder = DynamicBorderSide(
    width: 6,
    gradient: linearGradient,
    strokeAlign: BorderSide.strokeAlignCenter);
const DynamicBorderSide partialBorder = DynamicBorderSide(
  width: 3,
  color: blue,
  beginFraction: 0.1,
  endFraction: 0.6,
  shiftFraction: 0.2,
  strokeCap: StrokeCap.round,
  strokeJoin: StrokeJoin.round,
);
const BorderSide outsideBorder = BorderSide(
    width: 5, color: translucent, strokeAlign: BorderSide.strokeAlignOutside);

/// The sizes every shape gets checked with.
const List<Size> sampleSizes = [Size(100, 100), Size(240, 80), Size(60, 150)];

DynamicPath samplePath() => DynamicPath(size: const Size(100, 100), nodes: [
      DynamicNode(position: const Offset(0, 0)),
      DynamicNode(position: const Offset(100, 0), next: const Offset(100, 50)),
      DynamicNode(position: const Offset(50, 100), prev: const Offset(90, 100)),
    ]);

/// One representative of every shape border type with its default values.
Map<String, MorphableShapeBorder> defaultShapes() => {
      'Rectangle': const RectangleShapeBorder(),
      'RoundedRectangle': const RoundedRectangleShapeBorder(),
      'Circle': const CircleShapeBorder(),
      'Polygon': const PolygonShapeBorder(),
      'Star': const StarShapeBorder(),
      'Arc': const ArcShapeBorder(),
      'Arrow': const ArrowShapeBorder(),
      'Bubble': const BubbleShapeBorder(),
      'Trapezoid': const TrapezoidShapeBorder(),
      'Triangle': const TriangleShapeBorder(),
      'Path': PathShapeBorder(path: samplePath()),
    };

/// A wide selection of configured shapes (every type, edge, corner style and
/// kind of border).
Map<String, MorphableShapeBorder> sampleShapes() {
  final shapes = <String, MorphableShapeBorder>{...defaultShapes()};
  for (final style in CornerStyle.values) {
    shapes['Rectangle.${style.name}'] = RectangleShapeBorder(
      borderRadius: const BorderRadius.all(Radius.elliptical(24, 16)),
      cornerStyles: RectangleCornerStyles.all(style),
      side: solidBorder,
    );
    shapes['Polygon.${style.name}'] = PolygonShapeBorder(
      sides: 6,
      cornerStyle: style,
      cornerRadius: 12,
      side: gradientBorder,
    );
    shapes['Star.${style.name}'] = StarShapeBorder(
      corners: 5,
      cornerStyle: style,
      insetStyle: style,
      cornerRadius: 4,
      insetRadius: 4,
      side: partialBorder,
    );
  }
  for (final edge in ShapeSide.values) {
    shapes['Arc.${edge.name}.out'] =
        ArcShapeBorder(edge: edge, side: solidBorder);
    shapes['Arc.${edge.name}.in'] = ArcShapeBorder(
        edge: edge, isOutward: false, arcHeight: 28, side: outsideBorder);
    shapes['Arrow.${edge.name}'] =
        ArrowShapeBorder(edge: edge, side: gradientBorder);
    shapes['Bubble.${edge.name}'] =
        BubbleShapeBorder(edge: edge, side: partialBorder);
    shapes['Trapezoid.${edge.name}'] =
        TrapezoidShapeBorder(edge: edge, side: solidBorder);
  }
  shapes['RoundedRectangle.side'] = const RoundedRectangleShapeBorder(
      borderRadius: BorderRadius.all(Radius.circular(20)), side: outsideBorder);
  shapes['RoundedRectangle.borders'] = const RoundedRectangleShapeBorder(
    borderRadius: BorderRadius.only(
      topLeft: Radius.elliptical(30, 24),
      bottomRight: Radius.elliptical(60, 8),
    ),
    borderSides: RectangleBorderSides.only(
      top: DynamicBorderSide(width: 5, color: red),
      right: DynamicBorderSide(width: 10, gradient: radialGradient),
      bottom: BorderSide(width: 2, color: translucent),
      left: DynamicBorderSide(width: 8, gradient: sweepGradient),
    ),
  );
  shapes['RoundedRectangle.circular100'] = const RoundedRectangleShapeBorder(
    borderRadius: BorderRadius.all(Radius.circular(100)),
    borderSides: RectangleBorderSides.all(solidBorder),
  );
  shapes['RoundedRectangle.hugeBorder'] = const RoundedRectangleShapeBorder(
    borderSides: RectangleBorderSides.symmetric(
        horizontal: BorderSide(width: 200, color: red),
        vertical: BorderSide(width: 30, color: blue)),
  );
  shapes['Circle.border'] = const CircleShapeBorder(side: gradientBorder);
  shapes['Triangle.custom'] = const TriangleShapeBorder(
    point1: Alignment(-0.8, -1),
    point2: Alignment.centerRight,
    point3: Alignment.bottomLeft,
    side: partialBorder,
  );
  shapes['Path.border'] =
      PathShapeBorder(path: samplePath(), side: solidBorder);
  return shapes;
}

/// A shape that is not from this package, and that it knows nothing about.
class UnknownShape extends ShapeBorder {
  const UnknownShape(this._pathOf, {void Function(Canvas, Rect)? paint})
      : _paint = paint;

  final Path Function(Rect rect) _pathOf;
  final void Function(Canvas canvas, Rect rect)? _paint;

  @override
  EdgeInsetsGeometry get dimensions => const EdgeInsets.all(1);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _pathOf(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _pathOf(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      _paint?.call(canvas, rect);

  @override
  ShapeBorder scale(double t) => this;
}

/// A box with half a circle cut out of the left and the right side.
Path ticketPath(Rect rect) => Path()
  ..moveTo(rect.left, rect.top)
  ..lineTo(rect.right, rect.top)
  ..arcToPoint(Offset(rect.right, rect.bottom),
      radius: Radius.elliptical(rect.width / 8, rect.height / 2),
      clockwise: false)
  ..lineTo(rect.left, rect.bottom)
  ..arcToPoint(Offset(rect.left, rect.top),
      radius: Radius.elliptical(rect.width / 8, rect.height / 2),
      clockwise: false)
  ..close();

/// Paints [shape] into a throw-away picture, surfacing any exception or
/// failed assertion.
void paintShape(ShapeBorder shape, Rect rect, {TextDirection? textDirection}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  shape.paint(canvas, rect, textDirection: textDirection);
  recorder.endRecording().dispose();
}

/// What the only [RepaintBoundary] with a [key] looks like.
Future<ui.Image> imageOf(WidgetTester tester, Key key) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  return (await tester.runAsync(boundary.toImage))!;
}

/// Whether a color looks like the [expected] one. Nobody can see the hue of one that
/// is almost transparent.
Matcher looksLike(Color expected, {int tolerance = 6}) => predicate<Color>(
      (color) =>
          // ignore: deprecated_member_use
          (color.alpha - expected.alpha).abs() <= tolerance &&
          // ignore: deprecated_member_use
          (color.alpha < 8 ||
              // ignore: deprecated_member_use
              (color.red - expected.red).abs() <= 2 * tolerance &&
                  // ignore: deprecated_member_use
                  (color.green - expected.green).abs() <= 2 * tolerance &&
                  // ignore: deprecated_member_use
                  (color.blue - expected.blue).abs() <= 2 * tolerance),
      'looks like $expected',
    );

bool isFiniteOffset(Offset offset) => offset.dx.isFinite && offset.dy.isFinite;

/// Every node and control point of [path] is finite and within [rect]
/// (allowing for a small numerical tolerance).
void expectNodesWithin(DynamicPath path, Rect rect, {double tolerance = 0.01}) {
  final bounds = rect.inflate(tolerance);
  for (final node in path.nodes) {
    for (final point in [node.position, node.prev, node.next]) {
      if (point == null) continue;
      expect(isFiniteOffset(point), isTrue, reason: 'non finite point $point');
      expect(
        point.dx >= bounds.left &&
            point.dx <= bounds.right &&
            point.dy >= bounds.top &&
            point.dy <= bounds.bottom,
        isTrue,
        reason: '$point is outside of $rect',
      );
    }
  }
}

/// Matches a [Rect] whose edges are all within [epsilon] of [expected].
Matcher rectCloseTo(Rect expected, {double epsilon = 0.5}) =>
    _RectCloseTo(expected, epsilon);

class _RectCloseTo extends Matcher {
  const _RectCloseTo(this.expected, this.epsilon);

  final Rect expected;
  final double epsilon;

  @override
  bool matches(Object? item, Map<dynamic, dynamic> matchState) {
    if (item is! Rect) return false;
    return (item.left - expected.left).abs() <= epsilon &&
        (item.top - expected.top).abs() <= epsilon &&
        (item.right - expected.right).abs() <= epsilon &&
        (item.bottom - expected.bottom).abs() <= epsilon;
  }

  @override
  Description describe(Description description) =>
      description.add('a Rect within $epsilon of $expected');
}

/// Pumps [child] centered in a large surface so that the painted rect does not
/// start at the origin of the canvas.
Future<void> pumpCentered(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: const Alignment(0.3, 0.2),
        child: child,
      ),
    ),
  );
}
