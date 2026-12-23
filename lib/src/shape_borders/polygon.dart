import 'package:morphable_shape/src/common_includes.dart';

///Polygon shape with different number of sides, corner radius and corner style
class PolygonShapeBorder extends OutlinedShapeBorder {
  final int sides;
  final Dimension cornerRadius;
  final CornerStyle cornerStyle;

  const PolygonShapeBorder(
      {this.sides = 5,
      this.cornerStyle = CornerStyle.rounded,
      this.cornerRadius = const Length(0),
      super.border = DynamicBorderSide.none})
      : assert(sides >= 3);

  PolygonShapeBorder.fromJson(Map<String, dynamic> map)
      : cornerStyle =
            parseCornerStyle(map["cornerStyle"]) ?? CornerStyle.rounded,
        cornerRadius = parseDimension(map["cornerRadius"]) ?? const Length(0),
        sides = (map["sides"] as num?)?.toInt() ?? 5,
        super(
            border: parseDynamicBorderSide(map["border"]) ??
                DynamicBorderSide.none);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> rst = {"type": "Polygon"};
    rst.addAll(super.toJson());
    rst["sides"] = sides;
    rst["cornerRadius"] = cornerRadius.toJson();
    rst["cornerStyle"] = cornerStyle.toJson();
    return rst;
  }

  @override
  PolygonShapeBorder copyWith({
    CornerStyle? cornerStyle,
    Dimension? cornerRadius,
    int? sides,
    DynamicBorderSide? border,
  }) {
    return PolygonShapeBorder(
      border: border ?? this.border,
      cornerStyle: cornerStyle ?? this.cornerStyle,
      sides: sides ?? this.sides,
      cornerRadius: cornerRadius ?? this.cornerRadius,
    );
  }

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) {
    return shape is PolygonShapeBorder && sides == shape.sides;
  }

  @override
  DynamicPath generateOuterDynamicPath(Rect rect) {
    List<DynamicNode> nodes = [];

    final double alpha = (2.0 * pi / sides) / 2;
    double scale = min(rect.width, rect.height) / 2;
    final double centerX = scale;
    final double centerY = scale;
    double cornerRadius = this.cornerRadius.toPX(constraint: scale);
    double borderWidth = 0.0;

    borderWidth = borderWidth.clamp(0, scale * cos(alpha));
    cornerRadius = cornerRadius.clamp(0, scale * cos(alpha));

    double arcCenterRadius = 0;

    switch (cornerStyle) {
      case CornerStyle.rounded:
        arcCenterRadius = scale - cornerRadius / sin(pi / 2 - alpha);
        break;
      case CornerStyle.concave:
      case CornerStyle.cutout:
        arcCenterRadius = scale -
            cornerRadius / sin(pi / 2 - alpha) +
            borderWidth / sin(alpha);
        arcCenterRadius = arcCenterRadius.clamp(0.0, scale);
        cornerRadius -= borderWidth / tan(alpha);
        cornerRadius = cornerRadius.clamp(0.0, scale);
        break;

      case CornerStyle.straight:
        cornerRadius -=
            borderWidth * (1 - cos(alpha)) / sin(alpha) / tan(alpha);
        cornerRadius = cornerRadius.clamp(0.0, scale);
        arcCenterRadius = scale - cornerRadius / sin(pi / 2 - alpha);
        arcCenterRadius = arcCenterRadius.clamp(0.0, scale);
        break;
    }

    double startAngle = -pi / 2;

    for (int i = 0; i < sides; i++) {
      double cornerAngle = startAngle + 2 * alpha * i;
      double arcCenterX = (centerX + arcCenterRadius * cos(cornerAngle));
      double arcCenterY = (centerY + arcCenterRadius * sin(cornerAngle));
      Offset start = arcToCubicBezier(
              Rect.fromCircle(
                  center: Offset(arcCenterX, arcCenterY), radius: cornerRadius),
              cornerAngle - alpha,
              2 * alpha,
              splitTimes: 1)
          .first;
      Offset end = arcToCubicBezier(
              Rect.fromCircle(
                  center: Offset(arcCenterX, arcCenterY), radius: cornerRadius),
              cornerAngle - alpha,
              2 * alpha,
              splitTimes: 1)
          .last;

      switch (cornerStyle) {
        case CornerStyle.concave:
          nodes.addStyledCorner(Offset(arcCenterX, arcCenterY), cornerRadius,
              cornerAngle - alpha, 2 * alpha,
              style: CornerStyle.concave, splitTimes: 1);
          break;
        case CornerStyle.rounded:
          nodes.addArc(
              Rect.fromCircle(
                  center: Offset(arcCenterX, arcCenterY), radius: cornerRadius),
              cornerAngle - alpha,
              2 * alpha,
              splitTimes: 1);
          break;

        case CornerStyle.straight:
          nodes.add(DynamicNode(position: start));
          nodes.add(DynamicNode(position: (start + end) / 2));
          nodes.add(DynamicNode(position: end));
          break;
        case CornerStyle.cutout:
          nodes.add(DynamicNode(position: start));
          nodes.add(DynamicNode(position: Offset(arcCenterX, arcCenterY)));
          nodes.add(DynamicNode(position: end));
          break;
      }
      //}
    }

    return DynamicPath(size: Size(2 * scale, 2 * scale), nodes: nodes)
      ..resize(rect.size);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is PolygonShapeBorder &&
        other.border == border &&
        other.sides == sides &&
        other.cornerRadius == cornerRadius &&
        other.cornerStyle == cornerStyle;
  }

  @override
  int get hashCode => Object.hash(border, sides, cornerRadius, cornerStyle);
}
