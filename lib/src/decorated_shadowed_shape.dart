import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:morphable_shape/src/shape_borders/rectangle.dart';
import 'package:morphable_shape/src/ui_data_classes/shape_shadow.dart';

/// A box with a [shape], which clips its [decoration] and its [child].
///
/// Unlike a [ShapeDecoration], it can also have [insetShadows], and all shadows
/// can have gradients.
///
/// Taps outside of the shape go to what is behind it. Inside they are for the
/// [child], or for the [decoration] and the shadows if there are any.
class DecoratedShadowedShape extends StatelessWidget {
  /// Creates a box with a shape. Without a [shape], it is a rectangle.
  const DecoratedShadowedShape({
    super.key,
    this.shape,
    this.shadows,
    this.insetShadows,
    this.decoration,
    this.child,
  });

  /// The shape. Its border is drawn on top of the [child].
  final ShapeBorder? shape;

  /// The shadows behind the shape. A [ShapeShadow] can have a gradient.
  final List<BoxShadow>? shadows;

  /// The shadows on the inside of the shape, below the [child]. A [ShapeShadow]
  /// can have a gradient.
  final List<BoxShadow>? insetShadows;

  /// What is drawn inside of the shape, below the [insetShadows].
  final Decoration? decoration;

  /// What is inside of the shape.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final shape = this.shape ?? const RectangleShapeBorder();
    final shadows = this.shadows ?? const [];
    final insetShadows = this.insetShadows ?? const [];
    final hasShadows = shadows.isNotEmpty || insetShadows.isNotEmpty;
    final textDirection = Directionality.maybeOf(context);
    return CustomPaint(
      painter: _ShadowPainter(shape, textDirection, shadows),
      foregroundPainter: _BorderPainter(shape, textDirection),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape, textDirection: textDirection),
        // Nothing here may depend on what there is to draw, or the state of the
        // child would get lost.
        child: DecoratedBox(
          // An empty box takes all taps, like one of Flutter with a shadow.
          decoration: decoration ??
              (hasShadows ? const BoxDecoration() : const _NoDecoration()),
          child: CustomPaint(
            painter: _InsetShadowPainter(shape, textDirection, insetShadows),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Draws nothing, and lets taps through.
class _NoDecoration extends Decoration {
  const _NoDecoration();

  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) =>
      false;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _NoPainter();
}

class _NoPainter extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {}
}

abstract class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.shape, this.textDirection);

  final ShapeBorder shape;
  final TextDirection? textDirection;

  @override
  bool hitTest(Offset position) => false;

  Path pathIn(Rect rect) =>
      shape.getOuterPath(rect, textDirection: textDirection);

  Paint paintOf(BoxShadow shadow, Rect rect) => shadow.toPaint()
    ..shader = shadow is ShapeShadow
        ? shadow.gradient?.createShader(rect, textDirection: textDirection)
        : null;

  @override
  bool shouldRepaint(_ShapePainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.textDirection != textDirection;
}

class _BorderPainter extends _ShapePainter {
  const _BorderPainter(super.shape, super.textDirection);

  @override
  void paint(Canvas canvas, Size size) =>
      shape.paint(canvas, Offset.zero & size, textDirection: textDirection);
}

class _ShadowPainter extends _ShapePainter {
  const _ShadowPainter(super.shape, super.textDirection, this.shadows);

  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    for (final shadow in shadows) {
      final rect = (Offset.zero & size).inflate(shadow.spreadRadius);
      canvas.drawPath(pathIn(rect).shift(shadow.offset), paintOf(shadow, rect));
    }
  }

  @override
  bool shouldRepaint(_ShadowPainter oldDelegate) =>
      super.shouldRepaint(oldDelegate) ||
      !listEquals(oldDelegate.shadows, shadows);
}

class _InsetShadowPainter extends _ShapePainter {
  const _InsetShadowPainter(super.shape, super.textDirection, this.shadows);

  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    for (final shadow in shadows) {
      // What the shadow leaves free. A large one leaves nothing.
      final rect = box.deflate(shadow.spreadRadius);
      final hole = rect.isEmpty ? Path() : pathIn(rect).shift(shadow.offset);
      final frame = Path()..addRect(box.inflate(2 * shadow.blurRadius));
      canvas.drawPath(
          _difference(frame, hole), paintOf(shadow, rect.isEmpty ? box : rect));
    }
  }

  static Path _difference(Path frame, Path hole) {
    Path path;
    try {
      path = Path.combine(PathOperation.difference, frame, hole)
        // In a browser, it only fails when the path is used.
        ..getBounds();
    } catch (_) {
      // Flutter can't do this with every outline. This looks the same, unless a
      // hole overlaps itself.
      path = frame..addPath(hole, Offset.zero);
    }
    // On the web, combined paths have the wrong type.
    return path..fillType = PathFillType.evenOdd;
  }

  @override
  bool shouldRepaint(_InsetShadowPainter oldDelegate) =>
      super.shouldRepaint(oldDelegate) ||
      !listEquals(oldDelegate.shadows, shadows);
}
