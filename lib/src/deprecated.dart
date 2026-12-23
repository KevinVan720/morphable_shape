import 'package:flutter/painting.dart';

// The names that version 2 had for sizes in pixels. They let an app move to
// plain numbers and the classes of Flutter step by step.

/// The corners of a box.
@Deprecated('Use BorderRadius. This will be removed in 4.0.0.')
typedef DynamicBorderRadius = BorderRadius;

/// The radius of a corner.
@Deprecated('Use Radius. This will be removed in 4.0.0.')
typedef DynamicRadius = Radius;

/// A number of pixels.
@Deprecated('Use a plain number. This will be removed in 4.0.0.')
extension type const Length(double value) implements double {}

/// The way version 2 turned numbers into sizes.
extension PixelLength on num {
  /// This number.
  @Deprecated('Use a plain number. This will be removed in 4.0.0.')
  double get toPXLength => toDouble();
}
