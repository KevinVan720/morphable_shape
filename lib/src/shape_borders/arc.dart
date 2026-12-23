import 'package:morphable_shape/src/common_includes.dart';

///A rectangle with one side replaced by an arc with a certain height
class ArcShapeBorder extends OutlinedShapeBorder {
  final ShapeSide side;
  final Dimension arcHeight;
  final bool isOutward;

  const ArcShapeBorder({
    super.border = DynamicBorderSide.none,
    this.side = ShapeSide.bottom,
    this.isOutward = true,
    this.arcHeight = const Length(20),
  });

  ArcShapeBorder.fromJson(Map<String, dynamic> map)
      : side = parseShapeSide(map['side']) ?? ShapeSide.bottom,
        isOutward = map["isOutward"] ?? true,
        arcHeight = parseDimension(map["arcHeight"]) ?? const Length(20),
        super(
            border: parseDynamicBorderSide(map["border"]) ??
                DynamicBorderSide.none);

  @override
  Map<String, dynamic> toJson() {
    Map<String, dynamic> rst = {"type": "Arc"};
    rst.addAll(super.toJson());
    rst["arcHeight"] = arcHeight.toJson();
    rst["isOutward"] = isOutward;
    rst["side"] = side.toJson();

    return rst;
  }

  @override
  ArcShapeBorder copyWith({
    ShapeSide? side,
    bool? isOutward,
    Dimension? arcHeight,
    DynamicBorderSide? border,
  }) {
    return ArcShapeBorder(
      side: side ?? this.side,
      isOutward: isOutward ?? this.isOutward,
      arcHeight: arcHeight ?? this.arcHeight,
      border: border ?? this.border,
    );
  }

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) {
    return shape is ArcShapeBorder && shape.side == side;
  }

  @override
  DynamicPath generateOuterDynamicPath(Rect rect) {
    final size = rect.size;

    double maximumSize = min(size.height, size.height) / 2;

    double arcHeight = 0;
    if (side.isHorizontal) {
      arcHeight =
          this.arcHeight.toPX(constraint: size.height).clamp(0, maximumSize);
    } else {
      arcHeight =
          this.arcHeight.toPX(constraint: size.width).clamp(0, maximumSize);
    }
    double theta1, theta2, theta3, radius;
    if (side.isHorizontal) {
      theta1 = atan(size.width / (2 * arcHeight));
      theta2 = atan((2 * arcHeight) / size.width);
      theta3 = theta1 - theta2;
      radius = size.width / 2 * tan(theta3) + arcHeight;
    } else {
      theta1 = atan(size.height / (2 * arcHeight));
      theta2 = atan((2 * arcHeight) / size.height);
      theta3 = theta1 - theta2;
      radius = size.height / 2 * tan(theta3) + arcHeight;
    }

    // An arc has the same number of nodes in every size, unless it is more than
    // half a circle.
    final splits = theta3 < 0 ? 3 : 2;

    List<DynamicNode> nodes = [];

    if (arcHeight == 0) {
      nodes.add(DynamicNode(position: const Offset(0, 0.0)));
      nodes.add(DynamicNode(position: Offset(size.width, 0.0)));
      nodes.add(DynamicNode(position: Offset(size.width, size.height)));
      nodes.add(DynamicNode(position: Offset(0, size.height)));
      return DynamicPath(nodes: nodes, size: size);
    }

    switch (side) {
      case ShapeSide.top:
        if (isOutward) {
          Rect circleRect = Rect.fromCenter(
              center: Offset(size.width / 2, radius),
              width: 2 * radius,
              height: 2 * radius);
          double startAngle = pi + theta3;
          double sweepAngle = pi - 2 * theta3;

          nodes.addArc(circleRect, startAngle, sweepAngle, splitTimes: splits);
          nodes.add(DynamicNode(position: Offset(size.width, size.height)));
          nodes.add(DynamicNode(position: Offset(0.0, size.height)));
        } else {
          Rect circleRect = Rect.fromCenter(
              center: Offset(size.width / 2, arcHeight - radius),
              width: 2 * radius,
              height: 2 * radius);
          double startAngle = pi - theta3;
          double sweepAngle = pi - 2 * theta3;

          nodes.addArc(circleRect, startAngle, -sweepAngle, splitTimes: splits);
          nodes.add(DynamicNode(position: Offset(size.width, size.height)));
          nodes.add(DynamicNode(position: Offset(0.0, size.height)));
        }
        break;
      case ShapeSide.bottom:
        if (isOutward) {
          Rect circleRect = Rect.fromCenter(
              center: Offset(size.width / 2, size.height - radius),
              width: 2 * radius,
              height: 2 * radius);
          double startAngle = theta3;
          double sweepAngle = pi - 2 * theta3;

          nodes.add(DynamicNode(position: Offset(0.0, 0.0)));
          nodes.add(DynamicNode(position: Offset(size.width, 0.0)));
          nodes.addArc(circleRect, startAngle, sweepAngle, splitTimes: splits);
        } else {
          Rect circleRect = Rect.fromCenter(
              center: Offset(size.width / 2, size.height - arcHeight + radius),
              width: 2 * radius,
              height: 2 * radius);
          double startAngle = -theta3;
          double sweepAngle = pi - 2 * theta3;
          nodes.add(DynamicNode(position: Offset(0.0, 0.0)));
          nodes.add(DynamicNode(position: Offset(size.width, 0.0)));
          nodes.addArc(circleRect, startAngle, -sweepAngle, splitTimes: splits);
        }
        break;
      case ShapeSide.left:
        if (isOutward) {
          Rect circleRect = Rect.fromCenter(
              center: Offset(radius, size.height / 2),
              width: 2 * radius,
              height: 2 * radius);
          double startAngle = pi / 2 + theta3;
          double sweepAngle = pi - 2 * theta3;
          nodes.add(DynamicNode(position: Offset(arcHeight, 0.0)));
          nodes.add(DynamicNode(position: Offset(size.width, 0.0)));
          nodes.add(DynamicNode(position: Offset(size.width, size.height)));
          nodes.addArc(circleRect, startAngle, sweepAngle, splitTimes: splits);
        } else {
          Rect circleRect = Rect.fromCenter(
              center: Offset(arcHeight - radius, size.height / 2),
              width: 2 * radius,
              height: 2 * radius);
          double startAngle = pi / 2 - theta3;
          double sweepAngle = pi - 2 * theta3;
          nodes.add(DynamicNode(position: Offset(0.0, 0.0)));
          nodes.add(DynamicNode(position: Offset(size.width, 0.0)));
          nodes.add(DynamicNode(position: Offset(size.width, size.height)));
          nodes.addArc(circleRect, startAngle, -sweepAngle, splitTimes: splits);
        }
        break;
      case ShapeSide.right: //right
        if (isOutward) {
          Rect circleRect = Rect.fromCenter(
              center: Offset(size.width - radius, size.height / 2),
              width: 2 * radius,
              height: 2 * radius);
          double startAngle = -(pi / 2 - theta3);
          double sweepAngle = pi - 2 * theta3;
          nodes.addArc(circleRect, startAngle, sweepAngle, splitTimes: splits);
          nodes.add(DynamicNode(position: Offset(0.0, size.height)));
          nodes.add(DynamicNode(position: Offset(0.0, 0.0)));
        } else {
          Rect circleRect = Rect.fromCenter(
              center: Offset(size.width - arcHeight + radius, size.height / 2),
              width: 2 * radius,
              height: 2 * radius);
          double startAngle = -(pi / 2 + theta3);
          double sweepAngle = pi - 2 * theta3;
          nodes.addArc(circleRect, startAngle, -sweepAngle, splitTimes: splits);
          nodes.add(DynamicNode(position: Offset(0.0, size.height)));
          nodes.add(DynamicNode(position: Offset(0.0, 0.0)));
        }
        break;
    }
    return DynamicPath(nodes: nodes, size: size);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is ArcShapeBorder &&
        other.border == border &&
        other.side == side &&
        other.isOutward == isOutward &&
        other.arcHeight == arcHeight;
  }

  @override
  int get hashCode => Object.hash(border, side, isOutward, arcHeight);
}
