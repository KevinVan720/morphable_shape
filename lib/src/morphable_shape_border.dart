import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morph/shape_outline.dart';
import 'package:morphable_shape/src/shape_borders/morph.dart';
import 'package:morphable_shape/src/ui_data_classes/dynamic_border_side.dart';
import 'package:morphable_shape/src/utils/scaled_side.dart';

/// The base class of all shapes of this package.
///
/// They fit wherever Flutter takes a [ShapeBorder] or an [OutlinedBorder], and
/// morph into any other shape: when a widget of Flutter animates its shape, with
/// [ShapeBorder.lerp], or with a `MorphableShapeBorderTween`.
///
/// Sizes are in pixels. What goes from 0 to 1 instead has a name that ends in
/// "Fraction".
///
/// To write a shape of your own, extend this class and describe the outline:
///
/// ```dart
/// class HouseShapeBorder extends MorphableShapeBorder {
///   const HouseShapeBorder({super.side});
///
///   @override
///   DynamicPath generateOuterDynamicPath(Rect rect,
///       {TextDirection? textDirection}) {
///     return DynamicPath(size: rect.size, nodes: [
///       DynamicNode(position: rect.topCenter),
///       DynamicNode(position: rect.centerRight),
///       DynamicNode(position: rect.bottomRight),
///       DynamicNode(position: rect.bottomLeft),
///       DynamicNode(position: rect.centerLeft),
///     ]);
///   }
///
///   @override
///   HouseShapeBorder copyWith({BorderSide? side}) =>
///       HouseShapeBorder(side: side ?? this.side);
///
///   @override
///   Map<String, dynamic> toJson() => {'type': 'House'};
///
///   @override
///   bool operator ==(Object other) =>
///       other is HouseShapeBorder && other.side == side;
///
///   @override
///   int get hashCode => side.hashCode;
/// }
/// ```
///
/// With `==`, a widget knows that a new shape is the same as the one before, and
/// doesn't start an animation. So it has to compare everything that the shape
/// has. The outline must not depend on anything else, because it is kept.
///
/// If a shape draws something that isn't a border, extend [OutlinedBorder]
/// instead. It still morphs into the shapes of this package, but what it draws
/// fades.
abstract class MorphableShapeBorder extends OutlinedBorder {
  /// Creates a shape with a border along its outline. This can also be a
  /// [DynamicBorderSide].
  const MorphableShapeBorder({super.side});

  /// The shape as a map that can be encoded as JSON. To read it, use
  /// `parseMorphableShapeBorder`.
  Map<String, dynamic> toJson();

  /// The outline of the shape in a [rect] that has its top left corner at
  /// [Offset.zero].
  ///
  /// The nodes should go around clockwise. A border that is only drawn partly
  /// starts at the first one.
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection});

  /// Whether each node of this shape can simply move to the node of another
  /// [shape] that has the same number.
  ///
  /// If not, or if they don't have as many, a morph looks for the places that
  /// match best.
  bool isSameMorphGeometry(MorphableShapeBorder shape) => false;

  @override
  MorphableShapeBorder copyWith({BorderSide? side});

  @override
  MorphableShapeBorder scale(double t) => copyWith(side: side.scaled(t));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection).toPath(rect.topLeft);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection).toInnerPath(rect.topLeft);

  @override
  @nonVirtual
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      ShapeOutline.of(this, rect.size, textDirection)
          .paintBorder(canvas, rect, textDirection: textDirection);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a == null ? super.lerpFrom(a, t) : MorphShapeBorder.lerp(a, this, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b == null ? super.lerpTo(b, t) : MorphShapeBorder.lerp(this, b, t);

  @override
  String toString() =>
      '${objectRuntimeType(this, 'MorphableShapeBorder')}(${toJson()})';
}
