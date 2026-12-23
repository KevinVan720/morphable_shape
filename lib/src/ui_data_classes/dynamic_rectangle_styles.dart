import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/ui_data_classes/corner_style.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';
import 'package:morphable_shape/src/utils/scaled_side.dart';

/// The styles of the four corners of a box.
@immutable
class RectangleCornerStyles {
  /// Corners with different styles. Those that are left out are rounded.
  const RectangleCornerStyles.only({
    this.topLeft = CornerStyle.rounded,
    this.bottomLeft = CornerStyle.rounded,
    this.topRight = CornerStyle.rounded,
    this.bottomRight = CornerStyle.rounded,
  });

  /// Four corners with the same [style].
  const RectangleCornerStyles.all(CornerStyle style)
      : topLeft = style,
        bottomLeft = style,
        topRight = style,
        bottomRight = style;

  /// Reads what [toJson] has saved.
  factory RectangleCornerStyles.fromJson(Map<dynamic, dynamic> map) {
    final saved = SavedShape(map);
    return const RectangleCornerStyles.all(CornerStyle.rounded).copyWith(
      topLeft: saved.cornerStyle('topLeft'),
      bottomLeft: saved.cornerStyle('bottomLeft'),
      topRight: saved.cornerStyle('topRight'),
      bottomRight: saved.cornerStyle('bottomRight'),
    );
  }

  /// The styles as a map that can be encoded as JSON.
  Map<String, dynamic> toJson() => {
        'topLeft': topLeft.name,
        'bottomLeft': bottomLeft.name,
        'topRight': topRight.name,
        'bottomRight': bottomRight.name,
      };

  /// The style of this corner.
  final CornerStyle topLeft, bottomLeft, topRight, bottomRight;

  /// The same styles, except for those that are given.
  RectangleCornerStyles copyWith({
    CornerStyle? topLeft,
    CornerStyle? bottomLeft,
    CornerStyle? topRight,
    CornerStyle? bottomRight,
  }) {
    return RectangleCornerStyles.only(
      topLeft: topLeft ?? this.topLeft,
      topRight: topRight ?? this.topRight,
      bottomLeft: bottomLeft ?? this.bottomLeft,
      bottomRight: bottomRight ?? this.bottomRight,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RectangleCornerStyles &&
          other.runtimeType == runtimeType &&
          other.topLeft == topLeft &&
          other.bottomLeft == bottomLeft &&
          other.topRight == topRight &&
          other.bottomRight == bottomRight;

  @override
  int get hashCode => Object.hash(topLeft, bottomLeft, topRight, bottomRight);
}

/// Four different borders, one for each side of a box.
///
/// They are always drawn inside of the box and all the way along their side, no
/// matter what their `strokeAlign` is. Those that are a [DynamicBorderSide] can
/// have a gradient. A border with a width of 0 is not drawn.
@immutable
class RectangleBorderSides {
  /// Sides with different borders. Those that are left out have none.
  const RectangleBorderSides.only({
    this.top = BorderSide.none,
    this.bottom = BorderSide.none,
    this.left = BorderSide.none,
    this.right = BorderSide.none,
  });

  /// Four sides with the same [border].
  const RectangleBorderSides.all(BorderSide border)
      : top = border,
        bottom = border,
        left = border,
        right = border;

  /// The top and the bottom have the [horizontal] border, the left and the right
  /// side have the [vertical] one.
  const RectangleBorderSides.symmetric({
    BorderSide horizontal = BorderSide.none,
    BorderSide vertical = BorderSide.none,
  })  : top = horizontal,
        bottom = horizontal,
        left = vertical,
        right = vertical;

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a border
  /// that begins or ends after a number of pixels.
  factory RectangleBorderSides.fromJson(Map<dynamic, dynamic> map,
      {Size? size}) {
    BorderSide? side(String key) => SavedShape(map, size)
        .side(key, strokeAlign: BorderSide.strokeAlignInside);
    return const RectangleBorderSides.only().copyWith(
      top: side('top'),
      bottom: side('bottom'),
      left: side('left'),
      right: side('right'),
    );
  }

  /// The borders as a map that can be encoded as JSON.
  Map<String, dynamic> toJson() => {
        'top': sideToJson(top),
        'bottom': sideToJson(bottom),
        'left': sideToJson(left),
        'right': sideToJson(right),
      };

  /// The border of this side.
  final BorderSide top, bottom, left, right;

  /// The same borders, except for those that are given.
  RectangleBorderSides copyWith({
    BorderSide? top,
    BorderSide? bottom,
    BorderSide? left,
    BorderSide? right,
  }) {
    return RectangleBorderSides.only(
      top: top ?? this.top,
      bottom: bottom ?? this.bottom,
      left: left ?? this.left,
      right: right ?? this.right,
    );
  }

  /// The same borders, [t] times as wide.
  RectangleBorderSides scale(double t) => RectangleBorderSides.only(
        top: top.scaled(t),
        bottom: bottom.scaled(t),
        left: left.scaled(t),
        right: right.scaled(t),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RectangleBorderSides &&
          other.runtimeType == runtimeType &&
          other.top == top &&
          other.bottom == bottom &&
          other.left == left &&
          other.right == right;

  @override
  int get hashCode => Object.hash(top, bottom, left, right);
}
