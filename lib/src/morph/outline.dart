import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morph/path_reader.dart';
import 'package:morphable_shape/src/morph/side_mover.dart';

/// A closed outline made of lines and cubic Bézier curves.
///
/// This is what shapes are turned into to morph them. It never changes, so it
/// can be kept and shared.
class Outline {
  Outline._(this._points, this._lines);

  /// The outline that follows the nodes of [path].
  factory Outline.fromDynamicPath(DynamicPath path) {
    final nodes = path.nodes, n = nodes.length;
    final outline = Outline._(Float64List(n * 6), Uint8List(n));
    for (int i = 0; i < n; i++) {
      final node = nodes[i], next = nodes[i + 1 == n ? 0 : i + 1];
      outline._set(i, node.position, node.next, next.prev, next.position);
    }
    return outline;
  }

  /// Reads the outlines of any [path], for shapes that are not from this
  /// package. The longest one comes first.
  ///
  /// Corners stay exact, the curves between them are within [tolerance] pixels.
  static List<Outline> allFromPath(Path path, {double tolerance = 0.1}) => [
        for (final contour in PathReader.contoursOf(path))
          () {
            final builder = OutlineBuilder();
            PathReader(contour, tolerance).addTo(builder);
            return builder.build();
          }(),
      ];

  /// This outline, or a single point at [center] if there is nothing to follow.
  Outline orPoint(Offset center) => length > 0
      ? this
      : (OutlineBuilder()..add(center, null, null, center)).build();

  /// The start and the two control points of each segment. A segment ends where
  /// the next one starts.
  final Float64List _points;

  /// 1 for each segment that is a line.
  final Uint8List _lines;

  /// Writes a segment. It is a line if it has no control points, or if they are
  /// on the way from its [start] to its [end].
  void _set(int segment, Offset start, Offset? control1, Offset? control2,
      Offset end) {
    final way = end - start;
    final isLine =
        _isOnTheWay(start, way, control1) && _isOnTheWay(start, way, control2);
    final first = isLine || control1 == null ? start + way / 3 : control1;
    final second = isLine || control2 == null ? end - way / 3 : control2;
    final i = segment * 6;
    _points[i] = start.dx;
    _points[i + 1] = start.dy;
    _points[i + 2] = first.dx;
    _points[i + 3] = first.dy;
    _points[i + 4] = second.dx;
    _points[i + 5] = second.dy;
    _lines[segment] = isLine ? 1 : 0;
  }

  static bool _isOnTheWay(Offset start, Offset way, Offset? control) {
    if (control == null) return true;
    final x = control.dx - start.dx, y = control.dy - start.dy;
    final along = x * way.dx + y * way.dy, across = x * way.dy - y * way.dx;
    final whole = way.distanceSquared;
    return across.abs() <= 1e-5 * whole &&
        along >= -1e-9 &&
        along <= whole + 1e-9;
  }

  /// The number of segments.
  int get length => _lines.length;

  bool isLine(int segment) => _lines[segment] == 1;

  /// The start, the two control points and the end of a [segment].
  List<Offset> controlsOf(int segment) => [
        for (int k = 0; k < 8; k += 2)
          Offset(_points[(segment * 6 + k) % _points.length],
              _points[(segment * 6 + k + 1) % _points.length]),
      ];

  /// The point of a [segment] at [t], from 0 to 1.
  Offset pointAt(int segment, double t) {
    final i = segment * 6;
    final end = (i + 6) % _points.length;
    final u = 1 - t;
    final a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t;
    return Offset(
      a * _points[i] +
          b * _points[i + 2] +
          c * _points[i + 4] +
          d * _points[end],
      a * _points[i + 1] +
          b * _points[i + 3] +
          c * _points[i + 5] +
          d * _points[end + 1],
    );
  }

  /// The direction in which the outline runs at a point of a [segment].
  Offset directionAt(int segment, double t) {
    final i = segment * 6, end = (i + 6) % _points.length;
    if (isLine(segment)) {
      return _unit(
          _points[end] - _points[i], _points[end + 1] - _points[i + 1]);
    }
    final dx = _slope(i, end, t), dy = _slope(i + 1, end + 1, t);
    if (dx * dx + dy * dy > 1e-12) return _unit(dx, dy);
    // A control point is on the node.
    final way =
        pointAt(segment, min(1, t + 0.01)) - pointAt(segment, max(0, t - 0.01));
    return _unit(way.dx, way.dy);
  }

  /// How fast one coordinate changes at a point of a segment. [start] and [end]
  /// say where that coordinate of its nodes is.
  double _slope(int start, int end, double t) {
    final p0 = _points[start], p1 = _points[start + 2];
    final p2 = _points[start + 4], p3 = _points[end], u = 1 - t;
    return u * u * (p1 - p0) + 2 * u * t * (p2 - p1) + t * t * (p3 - p2);
  }

  static Offset _unit(double dx, double dy) {
    final length = sqrt(dx * dx + dy * dy);
    return length > 0 ? Offset(dx / length, dy / length) : const Offset(1, 0);
  }

  /// The area inside, negative if the outline runs counterclockwise.
  double get signedArea {
    if (length == 0) return 0;
    double area = 0, lastX = 0, lastY = 0;
    for (int i = 0; i < length; i++) {
      final k = i * 6, end = k + 6 == _points.length ? 0 : k + 6;
      final steps = _lines[i] == 1 ? 1 : 4;
      for (int step = 0; step < steps; step++) {
        final x = step == 0 ? _points[k] : _coordinate(k, end, step);
        final y =
            step == 0 ? _points[k + 1] : _coordinate(k + 1, end + 1, step);
        area += lastX * y - x * lastY;
        lastX = x;
        lastY = y;
      }
    }
    return (area + (lastX * _points[1] - _points[0] * lastY)) / 2;
  }

  /// The box around all nodes.
  Rect get nodeBounds {
    double left = double.infinity, top = double.infinity;
    double right = -double.infinity, bottom = -double.infinity;
    for (int i = 0; i < _points.length; i += 6) {
      left = min(left, _points[i]);
      right = max(right, _points[i]);
      top = min(top, _points[i + 1]);
      bottom = max(bottom, _points[i + 1]);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// A point right beside this outline, on the inside.
  Offset get innerPoint {
    double lengthOf(int i) => (pointAt(i, 1) - pointAt(i, 0)).distanceSquared;
    int longest = 0;
    for (int i = 1; i < length; i++) {
      if (lengthOf(i) > lengthOf(longest)) longest = i;
    }
    final way = directionAt(longest, 0.5) * (signedArea > 0 ? 0.05 : -0.05);
    return pointAt(longest, 0.5) + Offset(-way.dy, way.dx);
  }

  /// Puts outlines into an order that only depends on their points.
  int compareTo(Outline other) {
    if (length != other.length) return length.compareTo(other.length);
    for (int i = 0; i < _points.length; i++) {
      final order = _points[i].compareTo(other._points[i]);
      if (order != 0) return order;
    }
    return 0;
  }

  /// The same outline, followed in the other direction.
  Outline get reversed {
    final n = length;
    final points = Float64List(n * 6);
    final lines = Uint8List(n);
    for (int i = 0; i < n; i++) {
      final from = (n - 1 - i) * 6, end = (from + 6) % (n * 6), to = i * 6;
      points[to] = _points[end];
      points[to + 1] = _points[end + 1];
      points[to + 2] = _points[from + 4];
      points[to + 3] = _points[from + 5];
      points[to + 4] = _points[from + 2];
      points[to + 5] = _points[from + 3];
      lines[i] = _lines[n - 1 - i];
    }
    return Outline._(points, lines);
  }

  /// This outline, [x] times as wide and [y] times as high, moved by [dx], [dy].
  Outline transform(double x, double y, double dx, double dy) {
    final points = Float64List(_points.length);
    for (int i = 0; i < points.length; i += 2) {
      points[i] = _points[i] * x + dx;
      points[i + 1] = _points[i + 1] * y + dy;
    }
    return Outline._(points, _lines);
  }

  /// This outline in another size, with its middle in the same place.
  Outline shrink(double scale) {
    final middle = nodeBounds.center * (1 - scale);
    return transform(scale, scale, middle.dx, middle.dy);
  }

  /// This outline with its sides moved to the outside by a [distance], or to the
  /// inside if it is negative.
  ///
  /// A side that has no room left, such as the ones of a small round corner on the
  /// inside of a wide border, vanishes. Corners stay sharp, up to the limit that a
  /// [Canvas] has for them.
  Outline moveSides(double distance) => SideMover(this, distance).move();

  /// The same outline, cut at the given places only.
  ///
  /// Every node has to be one of them, and they have to be in order.
  Outline cut(List<int> segments, List<double> ts) {
    final n = segments.length;
    final points = Float64List(n * 6);
    final lines = Uint8List(n);
    for (int z = 0; z < n; z++) {
      final segment = segments[z], t = ts[z];
      final next = z + 1 == n ? 0 : z + 1;
      final bool isPoint, isEnd;
      if (segments[next] == segment) {
        isPoint = (ts[next] - t).abs() < 1e-9;
        isEnd = ts[next] < t;
      } else {
        isPoint = false;
        isEnd = true;
      }
      if (isPoint) {
        final point = pointAt(segment, t);
        for (int k = 0; k < 6; k += 2) {
          points[z * 6 + k] = point.dx;
          points[z * 6 + k + 1] = point.dy;
        }
        lines[z] = 1;
      } else {
        _copyPart(segment, t, isEnd ? 1 : ts[next], points, z * 6);
        lines[z] = _lines[segment];
      }
    }
    return Outline._(points, lines);
  }

  /// The same outline with more segments, to [moveSides] more exactly: each curve
  /// is cut into four pieces, and sharp tips get a side that can cut them off.
  Outline toMove() {
    bool isSharp(int node) {
      final a = directionAround(node, -1), b = directionAround(node, 1);
      return !_isPoint(node) && a.dx * b.dx + a.dy * b.dy < -0.85;
    }

    final places = [
      for (int i = 0; i < length; i++) ...[
        if (isSharp(i)) (i, 0.0),
        for (int k = 0; k < (isLine(i) ? 1 : 4); k++) (i, k / 4),
      ],
    ];
    return cut([for (final (segment, _) in places) segment],
        [for (final (_, position) in places) position]);
  }

  /// The part of this outline between two places, each of them a segment and the
  /// position in it. Its last segment is a line that goes back to its start.
  Outline part((int, double) from, (int, double) to) {
    final n = length;
    final (first, start) = from;
    final (last, end) = to;
    final nodes = first == last && end < start ? n : (last - first) % n;
    final result = cut([
      first,
      for (int i = 1; i <= nodes; i++) (first + i) % n,
      last,
    ], [
      start,
      for (int i = 1; i <= nodes; i++) 0,
      end,
    ]);
    result._lines[result.length - 1] = 1;
    return result;
  }

  /// Writes the start and the control points of a part of a segment to [to].
  void _copyPart(int segment, double t0, double t1, Float64List to, int at) {
    final i = segment * 6;
    final end = (i + 6) % _points.length;
    for (int k = 0; k < 2; k++) {
      final p0 = _points[i + k], p1 = _points[i + 2 + k];
      final p2 = _points[i + 4 + k], p3 = _points[end + k];
      // The polar form of the curve gives the control points of any part.
      double at3(double a, double b, double c) {
        final x = p0 + (p1 - p0) * a,
            y = p1 + (p2 - p1) * a,
            z = p2 + (p3 - p2) * a;
        final v = x + (y - x) * b, w = y + (z - y) * b;
        return v + (w - v) * c;
      }

      to[at + k] = at3(t0, t0, t0);
      to[at + 2 + k] = at3(t0, t0, t1);
      to[at + 4 + k] = at3(t0, t1, t1);
    }
  }

  /// The outline on the way from [begin] to [end], which need to have the same
  /// number of segments. [smooth] is 1 where a segment has to continue in the
  /// direction of the one before it.
  static Outline lerp(Outline begin, Outline end, double t, Uint8List smooth) {
    final a = begin._points, b = end._points;
    final n = begin.length;
    final points = Float64List(a.length);
    for (int i = 0; i < points.length; i++) {
      points[i] = a[i] + (b[i] - a[i]) * t;
    }
    final lines = Uint8List(n);
    for (int i = 0; i < n; i++) {
      lines[i] = begin._lines[i] & end._lines[i];
    }
    final result = Outline._(points, lines);
    for (int i = 0; i < n; i++) {
      if (smooth[i] == 1) result._straighten(i);
    }
    return result;
  }

  /// Moves the control points next to a node onto one line through it.
  void _straighten(int node) {
    final n = length, i = node * 6;
    final before = node == 0 ? n - 1 : node - 1, k = before * 6;
    final x = _points[i], y = _points[i + 1];
    final inX = x - _points[k + 4], inY = y - _points[k + 5];
    final outX = _points[i + 2] - x, outY = _points[i + 3] - y;
    final inLength = sqrt(inX * inX + inY * inY);
    final outLength = sqrt(outX * outX + outY * outY);
    if (inLength < 1e-9 || outLength < 1e-9) return;
    // How much of its direction the outline gets from the side before the node.
    // A curve has to follow a line next to it. But if that can hardly be seen, it
    // must not turn the curve, or this would jump when the line has no length.
    final double share;
    if (_lines[before] == 1) {
      if (_lines[node] == 1) return;
      share = min(1, inLength / 4);
    } else if (_lines[node] == 1) {
      share = 1 - min(1, outLength / 4);
    } else {
      // The longer side says more about the direction of the outline.
      share = inLength / (inLength + outLength);
    }
    final dx = inX / inLength * share + outX / outLength * (1 - share);
    final dy = inY / inLength * share + outY / outLength * (1 - share);
    final d = sqrt(dx * dx + dy * dy);
    if (d < 1e-9) return;
    if (_lines[before] == 0) {
      _points[k + 4] = x - dx / d * inLength;
      _points[k + 5] = y - dy / d * inLength;
    }
    if (_lines[node] == 0) {
      _points[i + 2] = x + dx / d * outLength;
      _points[i + 3] = y + dy / d * outLength;
    }
  }

  /// Which nodes are smooth in all outlines between two outlines with the same
  /// number of segments: 1 for those that are smooth in both of them.
  static Uint8List smoothNodes(Outline begin, Outline end) {
    final smooth = Uint8List(begin.length);
    for (int i = 0; i < smooth.length; i++) {
      if (begin._isSmooth(i, end) && end._isSmooth(i, begin)) smooth[i] = 1;
    }
    return smooth;
  }

  bool _isSmooth(int node, Outline other) {
    final before = node == 0 ? length - 1 : node - 1;
    final isLineBefore = isLine(before) && other.isLine(before);
    final isLineAfter = isLine(node) && other.isLine(node);
    if (isLineBefore && isLineAfter) return false;
    // A curve that grows out of a point can take any direction.
    if (_isPoint(before) && !isLineBefore || _isPoint(node) && !isLineAfter) {
      return true;
    }
    final arriving = directionAround(node, -1);
    final leaving = directionAround(node, 1);
    return arriving.dx * leaving.dx + arriving.dy * leaving.dy > 0.9998;
  }

  /// The direction in which the outline leaves a [node], or arrives there if the
  /// [step] is -1. Segments without a length don't have one.
  Offset directionAround(int node, int step) {
    int segment = step > 0 ? node : (node - 1) % length;
    for (int i = 0; i < length && _isPoint(segment); i++) {
      segment = (segment + step) % length;
    }
    return directionAt(segment, step > 0 ? 0 : 1);
  }

  /// Whether a segment has no length.
  bool _isPoint(int segment) {
    final i = segment * 6, end = (i + 6) % _points.length;
    return _areTogether(i, end) &&
        _areTogether(i, i + 2) &&
        _areTogether(i, i + 4);
  }

  /// Whether two points are in the same place.
  bool _areTogether(int a, int b) =>
      (_points[a] - _points[b]).abs() <= 1e-6 &&
      (_points[a + 1] - _points[b + 1]).abs() <= 1e-6;

  /// This outline as the nodes of a shape with the given [size].
  DynamicPath toDynamicPath(Size size) {
    final n = length;
    Offset at(int i) => Offset(_points[i], _points[i + 1]);
    // The constructor would move points that are outside of the box into it.
    return DynamicPath(size: size, nodes: [])
      ..nodes = [
        for (int i = 0; i < n; i++)
          DynamicNode(
            position: at(i * 6),
            prev: isLine((i - 1) % n) ? null : at((i - 1) % n * 6 + 4),
            next: isLine(i) ? null : at(i * 6 + 2),
          ),
      ];
  }

  /// This outline as a path that is as fast as possible to draw. It can start at
  /// any point.
  Path toPath([Offset offset = Offset.zero]) => switch (rrect) {
        final rrect? => Path()..addRRect(rrect.shift(offset)),
        null => toPathFromStart(offset),
      };

  /// The rounded box or the oval that this outline is, if it is one.
  ///
  /// Flutter draws these faster than other paths, above all if they are blurred.
  late final RRect? rrect = _findRRect();

  /// Most outlines are not one, so this finds that out as early as possible. It
  /// uses numbers instead of offsets, because a morph needs it in every frame.
  RRect? _findRRect() {
    final p = _points;
    if (length < 4) return null;
    final Rect(:left, :top, :right, :bottom) = nodeBounds;
    if (right - left < 1 || bottom - top < 1) return null;
    // The nodes on the sides show how large the corners are, from the top left
    // one on clockwise.
    double x1 = double.infinity, y1 = double.infinity;
    double x2 = double.infinity, y2 = double.infinity;
    double x3 = double.infinity, y3 = double.infinity;
    double x4 = double.infinity, y4 = double.infinity;
    for (int i = 0; i < p.length; i += 6) {
      final toLeft = p[i] - left, toTop = p[i + 1] - top;
      final toRight = right - p[i], toBottom = bottom - p[i + 1];
      if (toTop < _nearby) {
        if (toLeft < x1) x1 = toLeft;
        if (toRight < x2) x2 = toRight;
      }
      if (toRight < _nearby) {
        if (toTop < y2) y2 = toTop;
        if (toBottom < y3) y3 = toBottom;
      }
      if (toBottom < _nearby) {
        if (toRight < x3) x3 = toRight;
        if (toLeft < x4) x4 = toLeft;
      }
      if (toLeft < _nearby) {
        if (toBottom < y4) y4 = toBottom;
        if (toTop < y1) y1 = toTop;
      }
    }
    final box = RRect.fromLTRBAndCorners(left, top, right, bottom,
        topLeft: Radius.elliptical(x1, y1),
        topRight: Radius.elliptical(x2, y2),
        bottomRight: Radius.elliptical(x3, y3),
        bottomLeft: Radius.elliptical(x4, y4));
    for (int i = 0; i < p.length; i += 6) {
      if (!_isOnEdgeOf(box, p[i], p[i + 1])) return null;
    }
    for (int i = 0; i < length; i++) {
      final k = i * 6, end = k + 6 == p.length ? 0 : k + 6;
      final isLine = _lines[i] == 1;
      for (int part = isLine ? 2 : 1; part < 4; part += isLine ? 2 : 1) {
        if (!_isOnEdgeOf(box, _coordinate(k, end, part),
            _coordinate(k + 1, end + 1, part))) {
          return null;
        }
      }
    }
    // Whether it goes around once, and clockwise. The area is not exact.
    final corners = x1 * y1 + x2 * y2 + x3 * y3 + x4 * y4;
    final area = (right - left) * (bottom - top) - corners * (1 - pi / 4);
    return (signedArea / area - 1).abs() > 0.05 ? null : box;
  }

  /// How many pixels a point can be away from where it should be.
  static const _nearby = 0.05;

  /// Whether a point is on the edge of a [box].
  static bool _isOnEdgeOf(RRect box, double x, double y) {
    final toLeft = x - box.left, toTop = y - box.top;
    final toRight = box.right - x, toBottom = box.bottom - y;
    if (toLeft < box.tlRadiusX && toTop < box.tlRadiusY) {
      return _isOnArc(toLeft, toTop, box.tlRadiusX, box.tlRadiusY);
    }
    if (toRight < box.trRadiusX && toTop < box.trRadiusY) {
      return _isOnArc(toRight, toTop, box.trRadiusX, box.trRadiusY);
    }
    if (toRight < box.brRadiusX && toBottom < box.brRadiusY) {
      return _isOnArc(toRight, toBottom, box.brRadiusX, box.brRadiusY);
    }
    if (toLeft < box.blRadiusX && toBottom < box.blRadiusY) {
      return _isOnArc(toLeft, toBottom, box.blRadiusX, box.blRadiusY);
    }
    return toLeft < _nearby ||
        toTop < _nearby ||
        toRight < _nearby ||
        toBottom < _nearby;
  }

  /// Whether a point is on a round corner that is [width] wide and [height] high.
  /// It is [x] and [y] away from the sides that meet there.
  static bool _isOnArc(double x, double y, double width, double height) {
    final dx = 1 - x / width, dy = 1 - y / height;
    final radius = min(width, height);
    // A curve isn't exactly as round as an ellipse.
    return (sqrt(dx * dx + dy * dy) - 1).abs() * radius <
        _nearby + radius / 2000;
  }

  /// One coordinate of a point of a segment, after one, two or three quarters of
  /// it. [start] and [end] say where that coordinate of its nodes is.
  double _coordinate(int start, int end, int quarters) {
    final p = _points;
    final a = p[start], b = p[start + 2], c = p[start + 4], d = p[end];
    return switch (quarters) {
      1 => 0.421875 * a + 0.421875 * b + 0.140625 * c + 0.015625 * d,
      2 => 0.125 * a + 0.375 * b + 0.375 * c + 0.125 * d,
      _ => 0.015625 * a + 0.140625 * b + 0.421875 * c + 0.421875 * d,
    };
  }

  /// This outline as a path that starts where the outline does.
  Path toPathFromStart([Offset offset = Offset.zero]) =>
      _follow(length, offset)..close();

  /// This outline as a path without its last segment.
  Path toOpenPath([Offset offset = Offset.zero]) => _follow(length - 1, offset);

  Path _follow(int segments, Offset offset) {
    final path = Path();
    if (length == 0) return path;
    final pen = OutlinePen(path, offset)..moveTo(this, 0);
    for (int i = 0; i < segments; i++) {
      pen.follow(this, i);
    }
    return path;
  }
}

/// Draws segments of outlines into a [Path].
///
/// It leaves out segments without a length, which would spoil the corners of a
/// border.
class OutlinePen {
  OutlinePen(this._path, Offset offset)
      : _dx = offset.dx,
        _dy = offset.dy;

  final Path _path;
  final double _dx, _dy;
  double _x = 0, _y = 0;

  /// Starts at the start of a segment.
  void moveTo(Outline outline, int segment) {
    _x = outline._points[segment * 6];
    _y = outline._points[segment * 6 + 1];
    _path.moveTo(_x + _dx, _y + _dy);
  }

  /// Draws a line to the end of a segment.
  void lineToEndOf(Outline outline, int segment) {
    final end = (segment + 1) % outline.length * 6;
    _lineTo(outline._points[end], outline._points[end + 1]);
  }

  /// Follows a segment from its start to its end.
  void follow(Outline outline, int segment) {
    final p = outline._points, i = segment * 6, end = (i + 6) % p.length;
    if (outline.isLine(segment)) {
      _lineTo(p[end], p[end + 1]);
    } else {
      _curveTo(p, i + 2, i + 4, end);
    }
  }

  /// Follows a segment from its end to its start.
  void followBack(Outline outline, int segment) {
    final p = outline._points, i = segment * 6;
    if (outline.isLine(segment)) {
      _lineTo(p[i], p[i + 1]);
    } else {
      _curveTo(p, i + 4, i + 2, i);
    }
  }

  bool _isHere(double x, double y) =>
      (x - _x).abs() < 0.01 && (y - _y).abs() < 0.01;

  void _lineTo(double x, double y) {
    if (_isHere(x, y)) return;
    _path.lineTo(x + _dx, y + _dy);
    _x = x;
    _y = y;
  }

  void _curveTo(Float64List p, int control1, int control2, int end) {
    if (_isHere(p[end], p[end + 1]) &&
        _isHere(p[control1], p[control1 + 1]) &&
        _isHere(p[control2], p[control2 + 1])) {
      return;
    }
    _path.cubicTo(
      p[control1] + _dx,
      p[control1 + 1] + _dy,
      p[control2] + _dx,
      p[control2 + 1] + _dy,
      p[end] + _dx,
      p[end + 1] + _dy,
    );
    _x = p[end];
    _y = p[end + 1];
  }
}

/// Collects the segments of an [Outline].
class OutlineBuilder {
  final List<(Offset, Offset?, Offset?, Offset)> _segments = [];

  /// Adds a segment. It is a line if it has no control points, or if they are on
  /// the way from [start] to [end].
  void add(Offset start, Offset? control1, Offset? control2, Offset end) =>
      _segments.add((start, control1, control2, end));

  Outline build() {
    final n = _segments.length;
    final outline = Outline._(Float64List(n * 6), Uint8List(n));
    for (int i = 0; i < n; i++) {
      final (start, control1, control2, end) = _segments[i];
      outline._set(i, start, control1, control2, end);
    }
    return outline;
  }
}
