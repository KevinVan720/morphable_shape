import 'package:morphable_shape/src/common_includes.dart';

///get third angle or side length in a triangle
double getThirdSideLength(double a, double b, double angle) {
  double c2 = a * a + b * b - 2 * a * b * cos(angle);
  return sqrt(c2);
}

double getThirdAngle(double a, double b, double c) {
  double cosA = (a * a + b * b - c * c) / (2 * a * b);
  return acos(cosA);
}

///get point coordinate/first derivative at parameter t on an arc
Offset getPointOnArc(Rect rect, double t) {
  double xc = rect.center.dx,
      yc = rect.center.dy,
      rx = rect.width / 2,
      ry = rect.height / 2;
  return Offset(xc + rx * cos(t), yc + ry * sin(t));
}

Offset getDerivativeOnArc(Rect rect, double t) {
  double rx = rect.width / 2, ry = rect.height / 2;
  return Offset(-rx * sin(t), ry * cos(t));
}

///recursively split an arc into multiple cubic Bezier
List<Offset> arcToCubicBezier(Rect rect, double startAngle, double sweepAngle,
    {double limit = pi / 4, int? splitTimes}) {
  // An angle of 0 is split as well, so that a shape always has as many nodes.
  if (splitTimes == null ? sweepAngle.abs() > limit : splitTimes > 0) {
    final half = sweepAngle / 2.0;
    final times = splitTimes == null ? null : splitTimes - 1;
    return [
      ...arcToCubicBezier(rect, startAngle, half,
          limit: limit, splitTimes: times),
      ...arcToCubicBezier(rect, startAngle + half, half,
          limit: limit, splitTimes: times),
    ];
  }

  double alpha = sin(sweepAngle) *
      (sqrt(4.0 + 3.0 * tan(sweepAngle / 2.0) * tan(sweepAngle / 2.0)) - 1.0) /
      3.0;

  List<Offset> rst = [];
  Offset p1, p2, p3, p4;
  p1 = getPointOnArc(rect, startAngle);
  p4 = getPointOnArc(rect, startAngle + sweepAngle);
  p2 = p1 + getDerivativeOnArc(rect, startAngle) * alpha;
  p3 = p4 - getDerivativeOnArc(rect, startAngle + sweepAngle) * alpha;
  rst.add(p1);
  rst.add(p2);
  rst.add(p3);
  rst.add(p4);

  return rst;
}
