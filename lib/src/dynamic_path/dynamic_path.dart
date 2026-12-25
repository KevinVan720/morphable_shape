import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_class_parser/flutter_class_parser.dart';
import 'package:morphable_shape/src/morph/outline.dart';
import 'package:morphable_shape/src/utils/geometry.dart';

/// A point of a [DynamicPath], with the control points of the curves next to it.
class DynamicNode {
  /// Creates a node. The line to another node is straight if neither of them has
  /// a control point on that side.
  DynamicNode({required this.position, this.prev, this.next});

  /// Reads what [toJson] has saved.
  DynamicNode.fromJson(Map<dynamic, dynamic> map)
      : position = _offset(map['pos']) ?? Offset.zero,
        prev = _offset(map['prev']),
        next = _offset(map['next']);

  static Offset? _offset(Object? saved) =>
      parseOffset(saved is Map<dynamic, dynamic> ? saved : null);

  /// The node as a map that can be encoded as JSON.
  Map<String, dynamic> toJson() => {
        'pos': position.toJson(),
        if (prev case final prev?) 'prev': prev.toJson(),
        if (next case final next?) 'next': next.toJson(),
      };

  /// Where the node is.
  Offset position;

  /// The control point of the curve that ends here.
  Offset? prev;

  /// The control point of the curve that starts here.
  Offset? next;
}

/// The outline of a shape: a closed line through [nodes], in a box that goes from
/// [Offset.zero] to [size].
///
/// Between two nodes, it is straight or a cubic Bézier curve. Everything has to be
/// inside of the box: what isn't is moved to its edge.
class DynamicPath {
  /// Creates a path through [nodes].
  ///
  /// If a control point is outside of the box, its curve is first split until the
  /// new control points are inside, or close to it.
  DynamicPath({required this.size, required this.nodes}) {
    // There is nothing to fit into an empty box.
    if (!size.isEmpty) {
      final tolerance = max(size.shortestSide * boxBoundingTolerance, 1e-6);
      final box = (Offset.zero & size).inflate(tolerance);
      for (final node in nodes) {
        if (!box.contains(node.position)) {
          _moveTo(node, node.position.clampTo(size));
        }
      }
      bool isOutside(Offset? control) =>
          control != null && !box.contains(control);
      for (int i = 0; i < 20; i++) {
        final outside = nodes
            .indexWhere((node) => isOutside(node.prev) || isOutside(node.next));
        if (outside == -1) break;
        _split(isOutside(nodes[outside].prev)
            ? (outside - 1) % nodes.length
            : outside);
      }
    }
    for (final node in nodes) {
      _moveTo(node, node.position.clampTo(size));
    }
  }

  /// How far a point can be outside of the box, as a share of its shorter side.
  static const double boxBoundingTolerance = 0.001;

  /// The number of decimals of all points.
  static const int defaultPointPrecision = 3;

  /// The size of the box.
  Size size;

  /// The points that the path goes through, clockwise.
  List<DynamicNode> nodes;

  /// The path as a map that can be encoded as JSON. To read it, use
  /// `parseDynamicPath`.
  Map<String, dynamic> toJson() => {
        'size': size.toJson(),
        'nodes': [for (final node in nodes) node.toJson()],
      };

  /// Another path with the same nodes.
  DynamicPath copy() => DynamicPath(size: size, nodes: [])
    ..nodes = [
      for (final node in nodes)
        DynamicNode(position: node.position, prev: node.prev, next: node.next),
    ];

  /// Cuts the curve after a node in half. Straight lines stay as they are.
  void _split(int index) {
    final points = getNextPathControlPointsAt(index);
    if (points.length < 4) return;
    final next = (index + 1) % nodes.length;
    final halves = splitCubicAt(0.5, points);
    nodes[index].next = halves[1];
    nodes[next].prev = halves[5];
    nodes.insert(next,
        DynamicNode(position: halves[3], prev: halves[2], next: halves[4]));
  }

  /// Moves a node to a [position], and its control points with it.
  void _moveTo(DynamicNode node, Offset position) {
    final way = position - node.position;
    Offset? moved(Offset? control) => control == null
        ? null
        : (control + way).clampTo(size).round(defaultPointPrecision);
    node.position = position.round(defaultPointPrecision);
    node.prev = moved(node.prev);
    node.next = moved(node.next);
  }

  /// Joins nodes that are in the same place.
  void removeOverlappingNodes() {
    final tolerance = boxBoundingTolerance * size.shortestSide;
    bool areJoined(DynamicNode a, DynamicNode b) =>
        (a.position - b.position).distance < tolerance;
    final left = <DynamicNode>[];
    for (final node in nodes) {
      if (left.isEmpty || !areJoined(left.last, node)) {
        left.add(node);
      } else {
        left.last.next = node.next;
      }
    }
    // The path is closed, so the first node comes after the last one.
    if (left.length > 1 && areJoined(left.last, left.first)) {
      left.first.prev = left.removeLast().prev;
    }
    nodes = left;
  }

  /// Stretches the path to a [newSize].
  void resize(Size newSize) {
    // A path without a width has nothing to stretch.
    final x = size.width == 0 ? 1.0 : newSize.width / size.width;
    final y = size.height == 0 ? 1.0 : newSize.height / size.height;
    for (final node in nodes) {
      node.position = node.position.scale(x, y).round(defaultPointPrecision);
      node.prev = node.prev?.scale(x, y).round(defaultPointPrecision);
      node.next = node.next?.scale(x, y).round(defaultPointPrecision);
    }
    size = newSize;
  }

  /// A copy of a node that always has both control points. Those of straight lines
  /// are on the line.
  DynamicNode getNodeWithControlPoints(int index) {
    final DynamicNode(:position, :prev, :next) = nodes[index];
    Offset towards(int other) =>
        position + (nodes[other % nodes.length].position - position) / 3;
    return DynamicNode(
      position: position,
      prev: prev ?? towards(index - 1),
      next: next ?? towards(index + 1),
    );
  }

  /// Moves a node with its control points, as far as the box allows.
  void moveNodeTo(int index, Offset offset) =>
      _moveTo(nodes[index], offset.clampTo(size));

  /// Moves a node by an [offset], see [moveNodeTo].
  void moveNodeBy(int index, Offset offset) =>
      moveNodeTo(index, nodes[index].position + offset);

  /// Moves one control point of a node, as far as the box allows.
  void moveNodeControlTo(int index, bool prev, Offset offset) {
    final control = offset.clampTo(size).round(defaultPointPrecision);
    prev ? nodes[index].prev = control : nodes[index].next = control;
  }

  /// The start and the end of the line after a node. A curve also has two control
  /// points between them.
  List<Offset> getNextPathControlPointsAt(int index) {
    final node = nodes[index], next = nodes[(index + 1) % nodes.length];
    final start = node.position, end = next.position;
    if (node.next == null && next.prev == null) return [start, end];
    return [
      start,
      node.next ?? start + (end - start) / 3,
      next.prev ?? end + (start - end) / 3,
      end,
    ];
  }

  /// This path, stretched to a [newSize].
  Path getPath(Size newSize) =>
      Outline.fromDynamicPath(copy()..resize(newSize)).toPathFromStart();

  /// Splits a curve at [t], from 0 to 1. The result has the points of both parts,
  /// with the one between them only once.
  static List<Offset> splitCubicAt(double t, List<Offset> controlPoints) {
    final [a, b, c, d] = controlPoints;
    Offset between(Offset from, Offset to) => from + (to - from) * t;
    final ab = between(a, b), bc = between(b, c), cd = between(c, d);
    final abc = between(ab, bc), bcd = between(bc, cd);
    return [a, ab, abc, between(abc, bcd), bcd, cd, d];
  }
}
