import 'package:flutter/painting.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'fields.dart';
import 'shape_fields.dart';

/// What can be changed about the nodes of a path. The [selected] one also has
/// fields, and handles for its control points and for new nodes next to it.
(ShapeFields, List<Handle<Shape>>) fieldsOfPath(
    PathShapeBorder shape, Size size, int? selected) {
  final path = shape.path..resize(size);
  final nodes = path.nodes;
  Shape edit(void Function(DynamicPath path) change) {
    final edited = path.copy();
    change(edited);
    // A new path also rounds the numbers.
    return shape.copyWith(path: DynamicPath(size: size, nodes: edited.nodes));
  }

  final handles = [
    for (final (index, node) in nodes.indexed)
      Handle(node.position,
          (point) => edit((path) => path.moveNodeTo(index, point)),
          kind: index == selected ? HandleKind.selectedNode : HandleKind.node,
          node: index),
  ];
  if (selected == null || selected >= nodes.length) return (const [], handles);

  final node = nodes[selected];
  final controls = path.getNodeWithControlPoints(selected);
  return (
    [
      Field<Shape, Offset>('position', node.position,
          (value) => edit((path) => path.moveNodeTo(selected, value)),
          max: size.longestSide,
          removed: nodes.length > 2
              ? edit((path) => path.nodes.removeAt(selected))
              : null),
      for (final (isPrev, control) in [(true, node.prev), (false, node.next)])
        if (control != null)
          Field<Shape, Offset>(
              isPrev ? 'prev' : 'next',
              control,
              (value) => edit(
                  (path) => path.moveNodeControlTo(selected, isPrev, value)),
              max: size.longestSide,
              removed: edit((path) => path.nodes[selected] = DynamicNode(
                  position: node.position,
                  prev: isPrev ? null : node.prev,
                  next: isPrev ? node.next : null))),
    ],
    [
      ...handles,
      for (final (isPrev, control) in [
        (true, controls.prev!),
        (false, controls.next!)
      ])
        Handle(
            control,
            (point) =>
                edit((path) => path.moveNodeControlTo(selected, isPrev, point)),
            kind: HandleKind.control,
            node: selected,
            line: node.position),
      for (final index in [(selected - 1) % nodes.length, selected])
        Handle(
            (path.copy()..splitAfter(index)).nodes[index + 1].position,
            (point) => edit((path) => path
              ..splitAfter(index)
              ..moveNodeTo(index + 1, point)),
            kind: HandleKind.newNode,
            node: index + 1),
    ],
  );
}

extension on DynamicPath {
  /// Adds a node in the middle between a node and the next one.
  void splitAfter(int index) {
    final points = getNextPathControlPointsAt(index);
    if (points case [final start, final end]) {
      nodes.insert(index + 1, DynamicNode(position: (start + end) / 2));
      return;
    }
    final [_, next, middlePrev, middle, middleNext, prev, _] =
        DynamicPath.splitCubicAt(0.5, points);
    nodes[index].next = next;
    nodes[(index + 1) % nodes.length].prev = prev;
    nodes.insert(index + 1,
        DynamicNode(position: middle, prev: middlePrev, next: middleNext));
  }
}
