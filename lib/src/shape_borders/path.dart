import 'package:flutter/painting.dart';
import 'package:morphable_shape/src/dynamic_path/dynamic_path.dart';
import 'package:morphable_shape/src/morphable_shape_border.dart';
import 'package:morphable_shape/src/parse_json.dart';
import 'package:morphable_shape/src/utils/saved_shape.dart';

/// Any shape that lines and curves can describe.
class PathShapeBorder extends MorphableShapeBorder {
  /// Creates a shape with the outline of a [path], which is stretched to the size
  /// of the box.
  PathShapeBorder({
    BorderSide side = BorderSide.none,
    required DynamicPath path,
    @Deprecated('Use side. This will be removed in 4.0.0.') BorderSide? border,
  })  : _path = path.copy(),
        super(side: border ?? side);

  /// Reads what [toJson] has saved.
  ///
  /// The [size] of the box is only needed for a file of version 2 with a border
  /// that begins or ends after a number of pixels.
  factory PathShapeBorder.fromJson(Map<dynamic, dynamic> map, {Size? size}) {
    final saved = SavedShape(map, size);
    final shape = PathShapeBorder(
        path: parseDynamicPath(saved.read('path')) ??
            DynamicPath(size: Size.zero, nodes: []));
    return shape.copyWith(side: saved.borderOf(shape));
  }

  final DynamicPath _path;

  /// A copy of the outline. Changing it doesn't change this shape, use
  /// [copyWith] for that.
  DynamicPath get path => _path.copy();

  @override
  Map<String, dynamic> toJson() =>
      {'type': 'Path', 'border': sideToJson(side), 'path': _path.toJson()};

  @override
  PathShapeBorder copyWith({BorderSide? side, DynamicPath? path}) =>
      PathShapeBorder(side: side ?? this.side, path: path ?? _path);

  @override
  bool isSameMorphGeometry(MorphableShapeBorder shape) =>
      shape is PathShapeBorder && _hasSamePath(shape);

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
          {TextDirection? textDirection}) =>
      path..resize(rect.size);

  bool _hasSamePath(PathShapeBorder other) {
    final a = _path.nodes, b = other._path.nodes;
    if (a.length != b.length || _path.size != other._path.size) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].position != b[i].position ||
          a[i].prev != b[i].prev ||
          a[i].next != b[i].next) {
        return false;
      }
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PathShapeBorder &&
          other.runtimeType == runtimeType &&
          other.side == side &&
          _hasSamePath(other);

  @override
  int get hashCode => Object.hash(side, _path.size,
      Object.hashAll([for (final node in _path.nodes) node.position]));
}
