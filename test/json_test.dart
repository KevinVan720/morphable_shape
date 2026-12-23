import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphable_shape/morphable_shape.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';

import 'preset_shapes.dart';
import 'test_utils.dart';

/// Whether 1.0 is printed as 1. That is not so in a browser with WebAssembly.
const isJavaScript = identical(1, 1.0);

/// What a [source] looks like if it was saved in a browser, where whole numbers
/// don't have decimals. Percentages have them everywhere.
String inBrowser(String source) =>
    source.replaceAll(RegExp(r'\.0(?![\d%])'), '');

/// What version 2.0.0 has saved.
const Map<String, String> oldFiles = {
  'rectangle':
      r'{"type":"Rectangle","border":{"color":"ffff0000","width":4.0,"style":"solid","strokeCap":"round","strokeJoin":"round"},"borderRadius":{"topLeft":{"x":"10.0px","y":"10.0px"},"topRight":{"x":"0.0px","y":"0.0px"},"bottomLeft":{"x":"0.0px","y":"0.0px"},"bottomRight":{"x":"60.0px","y":"10.0%"}},"cornerStyles":{"topLeft":"concave","bottomLeft":"rounded","topRight":"rounded","bottomRight":"cutout"}}',
  'roundedRectangle':
      r'{"type":"RoundedRectangle","borderRadius":{"topLeft":{"x":"25.0%","y":"25.0%"},"topRight":{"x":"25.0%","y":"25.0%"},"bottomLeft":{"x":"25.0%","y":"25.0%"},"bottomRight":{"x":"25.0%","y":"25.0%"}},"borderSides":{"top":{"color":"ff2196f3","width":5.0,"style":"solid","strokeCap":"butt","strokeJoin":"miter"},"bottom":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"left":{"color":"ff000000","gradient":{"colors":["ffff0000","ff00ff00"],"type":"LinearGradient","begin":"centerLeft","end":"centerRight","tileMode":"clamp"},"width":8.0,"style":"solid","strokeCap":"butt","strokeJoin":"miter"},"right":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"}}}',
  'circle':
      r'{"type":"Circle","border":{"color":"80123456","width":2.0,"style":"solid","strokeCap":"butt","strokeJoin":"miter"}}',
  'polygon':
      r'{"type":"Polygon","border":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"sides":6,"cornerRadius":"20.0%","cornerStyle":"straight"}',
  'star':
      r'{"type":"Star","border":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"corners":5,"inset":"40.0%","cornerRadius":"10.0px","insetRadius":"5.0px","cornerStyle":"concave","insetStyle":"cutout"}',
  'arc':
      r'{"type":"Arc","border":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"arcHeight":"30.0%","isOutward":false,"side":"top"}',
  'arrow':
      r'{"type":"Arrow","border":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"side":"left","arrowHeight":"30.0px","tailWidth":"50.0%"}',
  'bubble':
      r'{"type":"Bubble","border":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"side":"right","borderRadius":"12.0px","arrowHeight":"15.0%","arrowWidth":"20.0%","arrowCenterPosition":"30.0%","arrowHeadPosition":"40.0%"}',
  'trapezoid':
      r'{"type":"Trapezoid","border":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"inset":"15.0%","side":"top"}',
  'triangle':
      r'{"type":"Triangle","border":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"point1":{"dx":"10.0px","dy":"0.0%"},"point2":{"dx":"100.0%","dy":"50.0%"},"point3":{"dx":"0.0px","dy":"100.0%"}}',
  'path':
      r'{"type":"Path","border":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"path":{"size":{"width":100.0,"height":100.0},"nodes":[{"pos":{"dx":0.0,"dy":0.0}},{"pos":{"dx":100.0,"dy":0.0},"next":{"dx":100.0,"dy":50.0}},{"pos":{"dx":50.0,"dy":100.0},"prev":{"dx":90.0,"dy":100.0}}]}}',
  'defaultRectangle':
      r'{"type":"Rectangle","border":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"borderRadius":{"topLeft":{"x":"0.0px","y":"0.0px"},"topRight":{"x":"0.0px","y":"0.0px"},"bottomLeft":{"x":"0.0px","y":"0.0px"},"bottomRight":{"x":"0.0px","y":"0.0px"}},"cornerStyles":{"topLeft":"rounded","bottomLeft":"rounded","topRight":"rounded","bottomRight":"rounded"}}',
  'defaultRoundedRectangle':
      r'{"type":"RoundedRectangle","borderRadius":{"topLeft":{"x":"0.0px","y":"0.0px"},"topRight":{"x":"0.0px","y":"0.0px"},"bottomLeft":{"x":"0.0px","y":"0.0px"},"bottomRight":{"x":"0.0px","y":"0.0px"}},"borderSides":{"top":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"bottom":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"left":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"},"right":{"color":"ff000000","width":0.0,"style":"none","strokeCap":"butt","strokeJoin":"miter"}}}',
};

/// The same shapes, in a box of 200x100 pixels.
final Map<String, MorphableShapeBorder> oldShapes = {
  'rectangle': const RectangleShapeBorder(
    borderRadius: BorderRadius.only(
        topLeft: Radius.circular(10), bottomRight: Radius.elliptical(60, 10)),
    cornerStyles: RectangleCornerStyles.only(
        topLeft: CornerStyle.concave, bottomRight: CornerStyle.cutout),
    side: DynamicBorderSide(
        width: 4,
        color: Color(0xFFFF0000),
        strokeAlign: BorderSide.strokeAlignCenter,
        strokeJoin: StrokeJoin.round,
        strokeCap: StrokeCap.round),
  ),
  'roundedRectangle': const RoundedRectangleShapeBorder(
    borderRadius: BorderRadius.all(Radius.elliptical(50, 25)),
    borderSides: RectangleBorderSides.only(
      top: DynamicBorderSide(width: 5, color: Color(0xFF2196F3)),
      left: DynamicBorderSide(
          width: 8,
          gradient:
              LinearGradient(colors: [Color(0xFFFF0000), Color(0xFF00FF00)])),
    ),
  ),
  'circle': const CircleShapeBorder(
      side: DynamicBorderSide(
          width: 2,
          color: Color(0x80123456),
          strokeAlign: BorderSide.strokeAlignCenter)),
  'polygon': const PolygonShapeBorder(
      sides: 6, cornerRadius: 10, cornerStyle: CornerStyle.straight),
  'star': const StarShapeBorder(
      corners: 5,
      insetFraction: 0.4,
      cornerRadius: 10,
      insetRadius: 5,
      cornerStyle: CornerStyle.concave,
      insetStyle: CornerStyle.cutout),
  'arc': const ArcShapeBorder(
      edge: ShapeSide.top, isOutward: false, arcHeight: 30),
  'arrow': const ArrowShapeBorder(
      edge: ShapeSide.left, arrowHeightFraction: 0.15, tailWidthFraction: 0.5),
  'bubble': const BubbleShapeBorder(
      edge: ShapeSide.right,
      cornerRadius: 12,
      arrowHeight: 30,
      arrowWidth: 20,
      arrowCenterFraction: 0.3,
      arrowHeadFraction: 0.4),
  'trapezoid':
      const TrapezoidShapeBorder(edge: ShapeSide.top, insetFraction: 0.15),
  'triangle': const TriangleShapeBorder(
      point1: Alignment(-0.9, -1),
      point2: Alignment.centerRight,
      point3: Alignment.bottomLeft),
  'path': PathShapeBorder(path: samplePath()),
  'defaultRectangle': const RectangleShapeBorder(),
  'defaultRoundedRectangle': const RoundedRectangleShapeBorder(
      borderSides: RectangleBorderSides.only()),
};

/// What this version saves.
final Map<MorphableShapeBorder, String> files = {
  const RectangleShapeBorder(
    borderRadius: BorderRadius.only(
        topLeft: Radius.circular(10), bottomRight: Radius.elliptical(60, 7.5)),
    cornerStyles: RectangleCornerStyles.only(topLeft: CornerStyle.concave),
    side: BorderSide(width: 4, color: Color(0xFFFF0000)),
  ): r'{"type":"Rectangle","border":{"color":"ffff0000","width":4.0,"style":"solid","strokeAlign":-1.0},"borderRadius":{"topLeft":{"x":"10.0px","y":"10.0px"},"topRight":{"x":"0.0px","y":"0.0px"},"bottomLeft":{"x":"0.0px","y":"0.0px"},"bottomRight":{"x":"60.0px","y":"7.5px"}},"cornerStyles":{"topLeft":"concave","bottomLeft":"rounded","topRight":"rounded","bottomRight":"rounded"}}',
  const RectangleShapeBorder(
          borderRadius:
              BorderRadiusDirectional.only(topStart: Radius.circular(10))):
      r'{"type":"Rectangle","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"borderRadius":{"topStart":{"x":"10.0px","y":"10.0px"},"topEnd":{"x":"0.0px","y":"0.0px"},"bottomStart":{"x":"0.0px","y":"0.0px"},"bottomEnd":{"x":"0.0px","y":"0.0px"},"topLeft":{"x":"10.0px","y":"10.0px"},"topRight":{"x":"0.0px","y":"0.0px"},"bottomLeft":{"x":"0.0px","y":"0.0px"},"bottomRight":{"x":"0.0px","y":"0.0px"}},"cornerStyles":{"topLeft":"rounded","bottomLeft":"rounded","topRight":"rounded","bottomRight":"rounded"}}',
  const RoundedRectangleShapeBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
    borderSides: RectangleBorderSides.only(
        top: DynamicBorderSide(width: 5, strokeCap: StrokeCap.round)),
  ): r'{"type":"RoundedRectangle","borderSides":{"top":{"color":"ff000000","width":5.0,"style":"solid","strokeAlign":-1.0,"strokeCap":"round","strokeJoin":"miter"},"bottom":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"left":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"right":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0}},"borderRadius":{"topLeft":{"x":"8.0px","y":"8.0px"},"topRight":{"x":"8.0px","y":"8.0px"},"bottomLeft":{"x":"8.0px","y":"8.0px"},"bottomRight":{"x":"8.0px","y":"8.0px"}}}',
  // Version 2 only reads the four sides.
  const RoundedRectangleShapeBorder(side: BorderSide(strokeAlign: 1)):
      r'{"type":"RoundedRectangle","border":{"color":"ff000000","width":1.0,"style":"solid","strokeAlign":1.0},"borderSides":{"top":{"color":"ff000000","width":1.0,"style":"solid","strokeAlign":1.0},"bottom":{"color":"ff000000","width":1.0,"style":"solid","strokeAlign":1.0},"left":{"color":"ff000000","width":1.0,"style":"solid","strokeAlign":1.0},"right":{"color":"ff000000","width":1.0,"style":"solid","strokeAlign":1.0}},"borderRadius":{"topLeft":{"x":"0.0px","y":"0.0px"},"topRight":{"x":"0.0px","y":"0.0px"},"bottomLeft":{"x":"0.0px","y":"0.0px"},"bottomRight":{"x":"0.0px","y":"0.0px"}}}',
  const CircleShapeBorder(
    side: DynamicBorderSide(
        width: 2,
        gradient:
            LinearGradient(colors: [Color(0xFFFF0000), Color(0xFF00FF00)]),
        strokeAlign: 0,
        beginFraction: 0.05,
        endFraction: 0.875,
        shiftFraction: 0.07),
  ): r'{"type":"Circle","border":{"color":"ff000000","width":2.0,"style":"solid","strokeAlign":0.0,"gradient":{"colors":["ffff0000","ff00ff00"],"type":"LinearGradient","begin":"centerLeft","end":"centerRight","tileMode":"clamp"},"begin":"5.0%","end":"87.5%","shift":"7.0%","strokeCap":"butt","strokeJoin":"miter"}}',
  const PolygonShapeBorder(
          sides: 6, cornerRadius: 10, cornerStyle: CornerStyle.straight):
      r'{"type":"Polygon","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"sides":6,"cornerRadius":"10.0px","cornerStyle":"straight"}',
  const StarShapeBorder(
          corners: 5,
          insetFraction: 0.4,
          cornerRadius: 10,
          insetRadius: 5,
          cornerStyle: CornerStyle.concave,
          insetStyle: CornerStyle.cutout):
      r'{"type":"Star","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"corners":5,"inset":"40.0%","cornerRadius":"10.0px","insetRadius":"5.0px","cornerStyle":"concave","insetStyle":"cutout"}',
  const ArcShapeBorder(edge: ShapeSide.top, isOutward: false, arcHeight: 30):
      r'{"type":"Arc","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"side":"top","arcHeight":"30.0px","isOutward":false}',
  const ArrowShapeBorder(
          edge: ShapeSide.left, arrowHeightFraction: 0.3, tailWidthFraction: 1):
      r'{"type":"Arrow","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"side":"left","arrowHeight":"30.0%","tailWidth":"100.0%"}',
  const BubbleShapeBorder(
          edge: ShapeSide.right,
          cornerRadius: 12,
          arrowHeight: 15,
          arrowCenterFraction: 0.29,
          arrowHeadFraction: 0):
      r'{"type":"Bubble","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"side":"right","borderRadius":"12.0px","arrowHeight":"15.0px","arrowWidth":"20.0px","arrowCenterPosition":"29.0%","arrowHeadPosition":"0.0%"}',
  const BubbleShapeBorder(arrowCenterFraction: 0, arrowOffset: 24):
      r'{"type":"Bubble","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"side":"bottom","borderRadius":"6.0px","arrowHeight":"12.0px","arrowWidth":"20.0px","arrowCenterPosition":["0.0%","24.0px"],"arrowHeadPosition":["0.0%","24.0px"]}',
  const TrapezoidShapeBorder(edge: ShapeSide.top, insetFraction: 0.15):
      r'{"type":"Trapezoid","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"side":"top","inset":"15.0%"}',
  const TriangleShapeBorder(
          point1: Alignment(-0.9, -1),
          point2: AlignmentDirectional.centerEnd,
          point3: Alignment.bottomCenter):
      r'{"type":"Triangle","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"point1":{"dx":"5.0%","dy":"0.0%"},"point2":{"start":"100.0%","dx":"100.0%","dy":"50.0%"},"point3":{"dx":"50.0%","dy":"100.0%"}}',
  PathShapeBorder(path: samplePath()):
      r'{"type":"Path","border":{"color":"ff000000","width":0.0,"style":"none","strokeAlign":-1.0},"path":{"size":{"width":100.0,"height":100.0},"nodes":[{"pos":{"dx":0.0,"dy":0.0}},{"pos":{"dx":100.0,"dy":0.0},"next":{"dx":100.0,"dy":50.0}},{"pos":{"dx":50.0,"dy":100.0},"prev":{"dx":90.0,"dy":100.0}}]}}',
};

MorphableShapeBorder? roundTrip(MorphableShapeBorder shape) =>
    parseString(json.encode(shape.toJson()));

MorphableShapeBorder? parseString(String source, {Size? size}) =>
    parseMorphableShapeBorder(json.decode(source) as Map<String, dynamic>,
        size: size);

void main() {
  group('files of version 2', () {
    test('give the same outlines', () {
      final file = File('test/saved_by_2.0.1.json').readAsStringSync();
      final entries = (json.decode(file) as List).cast<Map<String, dynamic>>();
      expect(entries, hasLength(111));
      for (final {
            'name': String name,
            'size': List<dynamic> box,
            'shape': Map<String, dynamic> saved,
            'length': num length,
            'points': List<dynamic> points,
          } in entries) {
        final [width, height] = box.cast<double>();
        final size = Size(width, height);
        final shape = parseMorphableShapeBorder(saved, size: size)!;
        // This path starts where the one of version 2 did.
        final outline = shape
            .generateOuterDynamicPath(Offset.zero & size)
            .getPath(size)
            .computeMetrics()
            .single;
        expect(outline.length, closeTo(length, 0.02), reason: name);
        final count = points.length ~/ 2;
        for (int i = 0; i < count; i++) {
          final point =
              outline.getTangentForOffset(outline.length * i / count)!.position;
          final before = Offset((points[2 * i] as num).toDouble(),
              (points[2 * i + 1] as num).toDouble());
          expect(point, offsetMoreOrLessEquals(before, epsilon: 0.02),
              reason: '$name, point $i');
        }
      }
    }, testOn: 'vm');

    for (final MapEntry(key: name, value: source) in oldFiles.entries) {
      test('$name in a box of 200x100', () {
        expect(
            parseString(source, size: const Size(200, 100)), oldShapes[name]);
      });
    }

    test('need the size of the box if there is a percentage of pixels', () {
      for (final MapEntry(key: name, value: source) in oldFiles.entries) {
        const needSize = {
          'rectangle', 'roundedRectangle', 'polygon', 'arc', 'arrow', //
          'bubble', 'triangle',
        };
        expect(
            () => parseString(source),
            needSize.contains(name)
                ? throwsA(isA<AssertionError>().having((error) => error.message,
                    'message', contains('size: const Size(')))
                : returnsNormally,
            reason: name);
      }
    });

    test('have borders that are half outside of the shape', () {
      BorderSide side(String border) =>
          parseString('{"type":"Circle","border":$border}')!.side;
      const centered =
          BorderSide(width: 3, strokeAlign: BorderSide.strokeAlignCenter);
      expect(side('{"width":3}'), centered);
      expect(
          side('{"width":3,"strokeCap":"round"}'),
          DynamicBorderSide.fromBorderSide(centered)
              .copyWith(strokeCap: StrokeCap.round));
      expect(side('{"width":3,"strokeAlign":1}'),
          centered.copyWith(strokeAlign: 1));
      expect(side('{"width":3,"style":"none"}'), BorderSide.none);
      expect(DynamicBorderSide.fromJson(const {'width': 3}),
          DynamicBorderSide.fromBorderSide(centered));
      // Those of the four sides of a box never were.
      final box = parseString('{"type":"RoundedRectangle",'
          '"borderSides":{"top":{"width":3}}}') as RoundedRectangleShapeBorder;
      expect(box.borderSides,
          const RectangleBorderSides.only(top: BorderSide(width: 3)));
    });

    test('can begin and end a border after a number of pixels', () {
      const saved = '{"width":1,"begin":"60px","end":"150px","shift":"50%"}';
      final sides = [
        parseString('{"type":"Rectangle","border":$saved}',
                size: const Size(200, 100))!
            .side,
        (parseString('{"type":"RoundedRectangle","borderSides":{"top":$saved}}',
                size: const Size(200, 100))! as RoundedRectangleShapeBorder)
            .borderSides!
            .top,
      ];
      for (final side in sides.cast<DynamicBorderSide>()) {
        expect(side.beginFraction, closeTo(0.1, 1e-9));
        expect(side.endFraction, closeTo(0.25, 1e-9));
        expect(side.shiftFraction, 0.5);
      }
    });

    test('can have an arrow after a number of pixels', () {
      BubbleShapeBorder bubble(Object center, Object head, {Size? size}) =>
          parseMorphableShapeBorder({
            'type': 'Bubble',
            'arrowCenterPosition': center,
            'arrowHeadPosition': head,
          }, size: size)! as BubbleShapeBorder;
      // This works in every size.
      expect(bubble('24px', '24.0px'),
          const BubbleShapeBorder(arrowCenterFraction: 0, arrowOffset: 24));
      expect(bubble(['100%', '-24px'], ['100%', '-24px']),
          const BubbleShapeBorder(arrowCenterFraction: 1, arrowOffset: -24));
      expect(
          bubble(['20%', 3, '2px'], ['30%', '5px']),
          const BubbleShapeBorder(
              arrowCenterFraction: 0.2,
              arrowHeadFraction: 0.3,
              arrowOffset: 5));
      // And this in only one.
      const size = Size(200, 100);
      for (final (center, head) in <(Object, Object)>[
        ('50px', '80px'),
        ('25%', '80px'),
        ('50px', '40%'),
        (['100%', '-150px'], ['150%', '-220px']),
        ({'method': 'min', 'value1': '25%', 'value2': '90px'}, '40%'),
      ]) {
        final BubbleShapeBorder(
          :arrowCenterFraction,
          :arrowHeadFraction,
          :arrowOffset
        ) = bubble(center, head, size: size);
        expect(arrowCenterFraction, closeTo(0.25, 1e-9));
        expect(arrowHeadFraction, closeTo(0.4, 1e-9));
        expect(arrowOffset, 0);
      }
      // An arrow that is straight stays like that when it is moved.
      expect(bubble('25%', '25%').arrowHeadFraction, isNull);
      expect(bubble('25%', '26%').arrowHeadFraction, 0.26);
    });

    test('can have sizes that are calculated', () {
      double radius(Object size) =>
          (parseMorphableShapeBorder({'type': 'Polygon', 'cornerRadius': size},
                  size: const Size(200, 100))! as PolygonShapeBorder)
              .cornerRadius;
      // A percentage is one of half of the shorter side.
      expect(radius('30%'), 15);
      expect(radius('30.0px'), 30);
      expect(radius(12), 12);
      expect(radius('12'), 12);
      expect(radius(['10%', '3px', 2]), 10);
      expect(radius({'method': 'min', 'value1': '20px', 'value2': '10%'}), 5);
      expect(
          radius({
            'method': 'max',
            'value1': {'method': 'min', 'value1': '20px', 'value2': '10%'},
            'value2': ['3px', '4px'],
          }),
          7);
      expect(radius({'method': 'max', 'value1': '4px', 'value2': null}), 4);
      // Shapes never knew the size of the screen.
      expect(radius('5vw'), 5);
      // What makes no sense.
      expect(radius('-5px'), 0);
      expect(radius('wide'), 0);
      expect(radius('%'), 0);
      expect(radius({'method': 'average'}), 0);
    });

    test('from the web have whole numbers without a point', () {
      // Such as 4 instead of 4.0, and "10px" instead of "10.0px".
      final whole = RegExp(r'\.0(?=\D)');
      for (final MapEntry(key: name, value: source) in oldFiles.entries) {
        expect(
            parseString(source.replaceAll(whole, ''),
                size: const Size(200, 100)),
            oldShapes[name]);
      }
      for (final MapEntry(key: shape, value: source) in files.entries) {
        expect(parseString(source.replaceAll(whole, '')), shape);
      }
      expect(parseString('{"type":"Polygon","sides":6.0}'),
          const PolygonShapeBorder(sides: 6));
      expect(parseString('{"type":"Star","corners":5.0}'),
          const StarShapeBorder(corners: 5));
    });
  });

  test('can be read by version 2 if they go from the left to the right', () {
    final box = const RectangleShapeBorder(
            borderRadius: BorderRadiusDirectional.only(
                topStart: Radius.circular(9), bottomEnd: Radius.circular(4)))
        .toJson()['borderRadius'] as Map<String, dynamic>;
    expect(box['topLeft'], box['topStart']);
    expect(box['bottomRight'], box['bottomEnd']);
    // On the web, whole numbers have no point.
    Object? withoutPoint(Object? json) =>
        jsonDecode(jsonEncode(json).replaceAll('.0', ''));
    expect(withoutPoint(box['topRight']), {'x': '0px', 'y': '0px'});
    final point =
        const TriangleShapeBorder(point1: AlignmentDirectional.centerStart)
            .toJson()['point1'];
    expect(withoutPoint(point), {'start': '0%', 'dx': '0%', 'dy': '50%'});
  });

  group('files of this version', () {
    test('stay the same', () {
      for (final MapEntry(key: shape, value: source) in files.entries) {
        expect(json.encode(shape.toJson()),
            isJavaScript ? inBrowser(source) : source);
        expect(parseString(source), shape);
        expect(parseString(inBrowser(source).replaceAll('.0%', '%')), shape);
      }
    });

    test('have a border on each side of a rounded rectangle for version 2', () {
      final file =
          const RoundedRectangleShapeBorder(side: gradientBorder).toJson();
      expect(RectangleBorderSides.fromJson(file['borderSides'] as Map),
          const RectangleBorderSides.all(gradientBorder));
    });

    for (final MapEntry(key: name, value: shape) in {
      ...sampleShapes(),
      ...presetShapes(const Size(100, 80)),
    }.entries) {
      test('$name comes back', () {
        final parsed = roundTrip(shape);
        expect(parsed, shape);
        expect(parsed.hashCode, shape.hashCode);
        expect(parsed!.toJson(), shape.toJson());
      });
    }

    test('fractions keep all of their digits', () {
      for (int i = 0; i <= 2000; i++) {
        final fraction = i / 2000;
        final saved = SavedShape({'key': fractionToJson(fraction)});
        expect(saved.fraction('key', (_) => 1), fraction);
      }
      for (final fraction in const [1 / 3, 0.1 + 0.2, 0.07, 1e-7, 1 - 1e-16]) {
        final saved = SavedShape({'key': fractionToJson(fraction)});
        expect(saved.fraction('key', (_) => 1), closeTo(fraction, 1e-6));
      }
      expect(fractionToJson(0.07), '7.0%');
      expect(fractionToJson(0.125), '12.5%');
      expect(fractionToJson(0), '0.0%');
      expect(fractionToJson(1), '100.0%');
    });
  });

  group('lenient parsing', () {
    test('null, unknown or missing types give null', () {
      expect(parseMorphableShapeBorder(null), isNull);
      expect(parseMorphableShapeBorder(<String, dynamic>{}), isNull);
      expect(parseMorphableShapeBorder({'type': 'Hexagon'}), isNull);
      expect(parseMorphableShapeBorder({'type': 'Morph'}), isNull);
    });

    test('every type parses with only its type key', () {
      for (final shape in const [
        RectangleShapeBorder(),
        RoundedRectangleShapeBorder(),
        CircleShapeBorder(),
        PolygonShapeBorder(),
        StarShapeBorder(),
        ArcShapeBorder(),
        ArrowShapeBorder(),
        BubbleShapeBorder(),
        TrapezoidShapeBorder(),
        TriangleShapeBorder(),
      ]) {
        final type = shape.toJson()['type'];
        expect(parseMorphableShapeBorder({'type': type}), shape);
      }
      final path = parseMorphableShapeBorder({'type': 'Path'});
      expect(path, isA<PathShapeBorder>());
      expect((path as PathShapeBorder).path.nodes, isEmpty);
      // an empty path shape can still be measured and painted
      path.getOuterPath(const Rect.fromLTWH(0, 0, 10, 10));
      paintShape(path, const Rect.fromLTWH(0, 0, 10, 10));
    });

    test('nested objects with missing keys use defaults', () {
      final rectangle = parseString(
          '{"type":"Rectangle","border":{},"borderRadius":{},"cornerStyles":{}}');
      expect(
          rectangle,
          const RectangleShapeBorder(
              side: BorderSide(strokeAlign: BorderSide.strokeAlignCenter)));

      final rounded = parseString(
          '{"type":"RoundedRectangle","borderRadius":{"topLeft":{"x":"5px"}},"borderSides":{"top":{"width":3}}}');
      expect(
          rounded,
          const RoundedRectangleShapeBorder(
              borderRadius: BorderRadius.only(topLeft: Radius.elliptical(5, 0)),
              borderSides:
                  RectangleBorderSides.only(top: BorderSide(width: 3))));

      final triangle = parseString('{"type":"Triangle","point1":{"dx":"5%"}}');
      expect(
          (triangle as TriangleShapeBorder).point1, const Alignment(-0.9, -1));

      final path = parseString(
          '{"type":"Path","path":{"size":{"width":10,"height":10},"nodes":[{},{"pos":{"dx":10,"dy":0}},{"pos":{"dx":10,"dy":10}}]}}');
      expect((path as PathShapeBorder).path.nodes.first.position, Offset.zero);
    });

    test('values of the wrong type or with an unknown name use defaults', () {
      for (final shape in <MorphableShapeBorder>[
        const RectangleShapeBorder(),
        const RoundedRectangleShapeBorder(),
        const CircleShapeBorder(),
        const PolygonShapeBorder(),
        const StarShapeBorder(),
        const ArcShapeBorder(),
        const ArrowShapeBorder(),
        const BubbleShapeBorder(),
        const TrapezoidShapeBorder(),
        const TriangleShapeBorder(),
      ]) {
        final file = shape.toJson();
        for (final wrong in const [true, 'wobbly', '1\n2px']) {
          expect(
              parseMorphableShapeBorder({
                for (final key in file.keys) key: wrong,
                'type': file['type'],
                // This one can be true or false.
                if (shape is ArcShapeBorder) 'isOutward': 'wobbly',
              }),
              shape);
        }
      }
    });

    test('shapes that nobody can draw get their default', () {
      for (final count in const [
        -5, 0, 2, 2.9, double.infinity, double.nan, 'five', //
      ]) {
        expect(parseMorphableShapeBorder({'type': 'Polygon', 'sides': count}),
            const PolygonShapeBorder());
        expect(parseMorphableShapeBorder({'type': 'Star', 'corners': count}),
            const StarShapeBorder());
      }
      // This would take forever.
      expect(parseMorphableShapeBorder({'type': 'Polygon', 'sides': 1e9}),
          const PolygonShapeBorder(sides: 1000));
    });

    test('very small and very large numbers', () {
      double inset(String size) =>
          (parseMorphableShapeBorder({'type': 'Star', 'inset': size})!
                  as StarShapeBorder)
              .insetFraction;
      expect(inset('5.5e-15%'), closeTo(0, 1e-9));
      expect(inset('2.5e1%'), 0.25);
      expect(inset('1e300%'), 1);
      expect(inset('1e999%'), const StarShapeBorder().insetFraction);
    });

    test('any kind of map', () {
      Object? loosened(Object? value) => switch (value) {
            Map() => <dynamic, dynamic>{
                for (final MapEntry(:key, :value) in value.entries)
                  key: loosened(value),
              },
            List() => <dynamic>[...value.map(loosened)],
            _ => value,
          };
      for (final MapEntry(key: name, value: shape) in sampleShapes().entries) {
        final file = loosened(shape.toJson())! as Map<dynamic, dynamic>;
        expect(parseMorphableShapeBorder(file), shape, reason: name);
      }
    });

    test('paths', () {
      expect(parseDynamicPath(null), isNull);
      expect(parseDynamicPath({'nodes': <dynamic>[]}), isNull);
      expect(parseDynamicPath({'size': 'large', 'nodes': <dynamic>[]}), isNull);
      expect(
          parseDynamicPath({
            'size': {'width': 9, 'height': 9},
            'nodes': 3,
          }),
          isNull);
      final broken = parseDynamicPath({
        'size': {'width': 9, 'height': 9},
        'nodes': [
          'here',
          {'pos': 5, 'prev': true, 'next': 'there'},
        ],
      })!;
      expect(broken.nodes.single.position, Offset.zero);
      expect(broken.nodes.single.prev, isNull);
      final path = parseDynamicPath(samplePath().toJson())!;
      expect(path.size, const Size(100, 100));
      expect(path.nodes.length, 3);
      expect(path.nodes[1].next, const Offset(100, 50));
      expect(path.nodes[2].prev, const Offset(90, 100));
    });
  });

  group('ShapeShadow json', () {
    test('output is unchanged', () {
      const source =
          '{"color":"ff00ff00","offset":{"dx":1.0,"dy":2.0},"blurRadius":3.0,"spreadRadius":4.0}';
      const shadow = ShapeShadow(
          color: Color(0xFF00FF00),
          offset: Offset(1, 2),
          blurRadius: 3,
          spreadRadius: 4);
      expect(json.encode(shadow.toJson()),
          isJavaScript ? inBrowser(source) : source);
      expect(parseShapeShadow(json.decode(inBrowser(source))), shadow);
    });

    test('round trips', () {
      for (final shadow in const [
        ShapeShadow(),
        ShapeShadow(
            color: red,
            offset: Offset(-3, 5),
            blurRadius: 8,
            spreadRadius: -2,
            gradient: radialGradient),
        ShapeShadow(blurRadius: 4, blurStyle: BlurStyle.outer),
      ]) {
        expect(parseShapeShadow(json.decode(json.encode(shadow.toJson()))),
            shadow);
      }
    });

    test('ignores values of the wrong type', () {
      expect(
          parseShapeShadow({
            'color': 5,
            'offset': 'far',
            'blurRadius': 'much',
            'spreadRadius': true,
            'gradient': 'red',
            'blurStyle': 'strong',
          }),
          const ShapeShadow(color: Color(0x00000000)));
    });

    test('parses old and web json', () {
      expect(parseShapeShadow(null), isNull);
      expect(parseShapeShadow(<String, dynamic>{}),
          const ShapeShadow(color: Color(0x00000000)));
      expect(
          parseShapeShadow(json.decode(
              '{"color":"ff00ff00","offset":{"dx":1,"dy":2},"blurRadius":3,"spreadRadius":4}')),
          const ShapeShadow(
              color: Color(0xFF00FF00),
              offset: Offset(1, 2),
              blurRadius: 3,
              spreadRadius: 4));
    });
  });
}
