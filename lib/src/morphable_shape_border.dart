import 'dart:ui' show PathMetric;

import 'package:morphable_shape/src/common_includes.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/morph/shape_outline.dart';

///The base class for various shape borders implemented in this package
///should be serializable/deserializable
///generate a DynamicPath instance with all the control points, then convert to a Path
///
///The dynamic paths are generated in the local coordinate space of the shape,
///i.e. [generateOuterDynamicPath] and [generateInnerDynamicPath] are called
///with a rect located at the origin. The paths are shifted to the final rect
///when they are converted to [Path]s.
///
///A shape that you write yourself can extend [OutlinedShapeBorder] or
///[FilledBorderShapeBorder]. Their borders morph, without calling [paint]. If it
///needs its own [paint], extend this class instead, and the border will fade.
abstract class MorphableShapeBorder extends ShapeBorder {
  const MorphableShapeBorder();

  Map<String, dynamic> toJson();

  MorphableShapeBorder copyWith();

  @override
  EdgeInsetsGeometry get dimensions;

  ///TODO: implement this,
  ///not a top priority as there is no use case I can think of...
  @override
  ShapeBorder scale(double t) {
    return this;
  }

  bool isSameMorphGeometry(MorphableShapeBorder shape);

  DynamicPath generateOuterDynamicPath(Rect rect);

  DynamicPath generateInnerDynamicPath(Rect rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection).toPath(rect.topLeft);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Outline.fromDynamicPath(generateInnerDynamicPath(Offset.zero & rect.size))
          .toPath(rect.topLeft);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection});

  ///Morphs from any other shape, so that Flutter's animations do it as well.
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a == null ? super.lerpFrom(a, t) : MorphShapeBorder.lerp(a, this, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b == null ? super.lerpTo(b, t) : MorphShapeBorder.lerp(this, b, t);
}

///Shape with a single border color and width, use PaintingStyle.stroke
///to paint the border
abstract class OutlinedShapeBorder extends MorphableShapeBorder {
  final DynamicBorderSide border;

  const OutlinedShapeBorder({this.border = DynamicBorderSide.none});

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(border.width);

  @override
  Map<String, dynamic> toJson() {
    return {"border": border.toJson()};
  }

  ///Every subclass needs to override this method.
  @override
  OutlinedShapeBorder copyWith({
    DynamicBorderSide? border,
  }) {
    return copyWith(border: border);
  }

  @override
  DynamicPath generateInnerDynamicPath(Rect rect) {
    return generateOuterDynamicPath(rect);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection)
          .paintBorder(canvas, rect, textDirection: textDirection);

  ///draw the border with a optional begin, end, and offset
  static void drawBorderPath(Canvas canvas, Rect rect, Paint borderPaint,
      Path path, DynamicBorderSide border) {
    if (border.begin != null || border.end != null) {
      ///an empty path (e.g. for an empty rect) has nothing to draw
      PathMetric? metric = path.computeMetrics().firstOrNull;
      if (metric == null) return;

      double beginPX = border.begin?.toPX(constraint: metric.length) ?? 0.0;
      double endPX =
          border.end?.toPX(constraint: metric.length) ?? metric.length;
      double shiftPX = border.shift?.toPX(constraint: metric.length) ?? 0.0;
      double temp = beginPX;
      beginPX = beginPX > endPX ? endPX : beginPX;
      endPX = beginPX == endPX ? temp : endPX;
      beginPX = beginPX.clamp(0, metric.length);
      endPX = endPX.clamp(0, metric.length);
      shiftPX = shiftPX.clamp(0, metric.length);

      path = extractPartialPath(
        metric,
        beginPX + shiftPX,
        endPX + shiftPX,
      );
      if (beginPX + shiftPX < metric.length) {
        canvas.drawPath(path, borderPaint);
        if (endPX + shiftPX > metric.length) {
          path = extractPartialPath(
            metric,
            0.0,
            endPX + shiftPX - metric.length,
          );
          canvas.drawPath(path, borderPaint);
        }
      } else {
        path = extractPartialPath(
          metric,
          beginPX + shiftPX - metric.length,
          endPX + shiftPX - metric.length,
        );
        canvas.drawPath(path, borderPaint);
      }
    } else {
      canvas.drawPath(path, borderPaint);
    }
  }

  static Path extractPartialPath(PathMetric metric, double begin, double end) {
    if (begin <= 0.0 && end >= metric.length) {
      return metric.extractPath(
        begin,
        end,
      )..close();
    }
    return metric.extractPath(
      begin,
      end,
    );
  }
}

///Shape with multiple border color and width, use PaintingStyle.fill
///to paint the border
abstract class FilledBorderShapeBorder extends MorphableShapeBorder {
  const FilledBorderShapeBorder();

  /// What is drawn between each segment of the outer and the inner outline, or
  /// null for nothing.
  List<DynamicBorderSide?> segmentSides();

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection)
          .paintBorder(canvas, rect, textDirection: textDirection);
}
