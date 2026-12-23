import 'dart:math';

import 'package:flutter/material.dart';

import 'fields.dart';
import 'shape_fields.dart';

/// Shows a shape with its handles. They can be dragged, and so can the squares
/// at the corners of the box.
class ShapeCanvas extends StatefulWidget {
  const ShapeCanvas({
    super.key,
    required this.shape,
    required this.size,
    required this.grid,
    required this.handles,
    required this.onChanged,
    required this.onResized,
    required this.onNodeSelected,
  });

  final Shape shape;
  final Size size;

  /// The handles only move in steps of this number of pixels.
  final double grid;

  final List<Handle<Shape>> handles;
  final ValueChanged<Shape> onChanged;
  final ValueChanged<Size> onResized;
  final ValueChanged<int?> onNodeSelected;

  @override
  State<ShapeCanvas> createState() => _ShapeCanvasState();
}

/// Something that can be dragged by a way, given in pixels of the shape.
/// Without a [handle], it changes the size of the box.
typedef _Target = ({
  Offset position,
  Handle<Shape>? handle,
  ValueChanged<Offset> dragBy
});

class _ShapeCanvasState extends State<ShapeCanvas> {
  ({Offset start, double zoom, ValueChanged<Offset> dragBy})? _drag;

  /// Small boxes are magnified, and large ones are scaled down until they fit.
  /// During a drag this only changes if there is no space left.
  double _zoomIn(Size canvas) {
    final Size(:width, :height, :longestSide) = widget.size;
    final fitting =
        min((canvas.width - 72) / width, (canvas.height - 88) / height);
    final zoom = min(fitting, _drag?.zoom ?? max(1, 200 / longestSide));
    // GridPaper only draws even lines if it can add up their distance exactly.
    return max(1, (zoom * 256).floor()) / 256;
  }

  List<_Target> _targetsOn(Rect box, double zoom) {
    final ShapeCanvas(:size, :grid, :handles, :onChanged, :onResized) = widget;
    double snap(double value) => (value / grid).roundToDouble() * grid;
    return [
      for (final handle in handles)
        (
          position: box.topLeft + handle.position * zoom,
          handle: handle,
          dragBy: (way) {
            final Offset(:dx, :dy) = handle.position + way;
            onChanged(handle.moveTo(Offset(snap(dx), snap(dy))));
          },
        ),
      for (final (x, y) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)])
        (
          position: Alignment(x * 1.0, y * 1.0).withinRect(box.inflate(16)),
          handle: null,
          // The box stays in the middle, so the other side moves too.
          dragBy: (way) => onResized(
              Size(size.width + 2 * way.dx * x, size.height + 2 * way.dy * y)),
        ),
    ];
  }

  void _startDrag(Offset pointer, List<_Target> targets, double zoom) {
    double distance(_Target target) => (target.position - pointer).distance;
    final nearest = targets.reduce((a, b) => distance(b) < distance(a) ? b : a);
    if (distance(nearest) > 32) return widget.onNodeSelected(null);
    final (:handle, :dragBy, position: _) = nearest;
    setState(() => _drag = (start: pointer, zoom: zoom, dragBy: dragBy));
    if (handle?.kind == HandleKind.newNode) dragBy(Offset.zero);
    widget.onNodeSelected(handle?.node);
  }

  void _endDrag() => setState(() => _drag = null);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ShapeCanvas(:shape, :size, :grid) = widget;
    return LayoutBuilder(builder: (context, constraints) {
      final canvas = constraints.biggest, zoom = _zoomIn(canvas);
      final box = Alignment.center.inscribe(size * zoom, Offset.zero & canvas);
      final targets = _targetsOn(box, zoom);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanDown: (details) =>
            _startDrag(details.localPosition, targets, zoom),
        onPanUpdate: (details) {
          if (_drag case (:final start, :final zoom, :final dragBy)) {
            dragBy((details.localPosition - start) / zoom);
          }
        },
        onPanEnd: (_) => _endDrag(),
        onPanCancel: _endDrag,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fromRect(
              rect: box,
              child: FittedBox(
                child: SizedBox.fromSize(
                  size: size,
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: _drag == null ? 300 : 0),
                    curve: Curves.easeOut,
                    decoration: ShapeDecoration(
                        color: colors.primaryContainer, shape: shape),
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: box,
              child: DecoratedBox(
                decoration: BoxDecoration(
                    border: Border.all(color: colors.outlineVariant)),
                child: grid > 1 && grid * zoom > 3
                    ? GridPaper(
                        color: colors.outlineVariant,
                        interval: grid * zoom,
                        divisions: 1,
                        subdivisions: 1)
                    : null,
              ),
            ),
            for (final (:position, :handle, dragBy: _) in targets) ...[
              if (handle?.line case final start?)
                _buildLine(box.topLeft + start * zoom, position, colors),
              Positioned.fromRect(
                rect: Rect.fromCircle(center: position, radius: 8),
                child: _buildMark(handle, colors),
              ),
            ],
            Positioned(
              top: box.bottom + 24,
              left: 0,
              right: 0,
              child: Text(
                  '${numberText(size.width)} x ${numberText(size.height)}',
                  textAlign: TextAlign.center),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildLine(Offset start, Offset end, ColorScheme colors) {
    final Offset(:distance, :direction) = end - start;
    return Positioned(
      left: start.dx,
      top: start.dy,
      child: Transform.rotate(
        alignment: Alignment.topLeft,
        angle: direction,
        child: Container(width: distance, height: 1, color: colors.tertiary),
      ),
    );
  }

  Widget _buildMark(Handle<Shape>? handle, ColorScheme colors) {
    final kind = handle?.kind;
    final isNew = kind == HandleKind.newNode;
    final color =
        isNew || kind == HandleKind.control ? colors.tertiary : colors.primary;
    return MouseRegion(
      cursor: SystemMouseCursors.move,
      child: Container(
        decoration: BoxDecoration(
          color:
              isNew || kind == HandleKind.selectedNode ? color : colors.surface,
          border: Border.all(color: color, width: 3),
          shape: handle == null ? BoxShape.rectangle : BoxShape.circle,
        ),
        child: isNew ? Icon(Icons.add, size: 10, color: colors.surface) : null,
      ),
    );
  }
}
