import 'package:flutter/painting.dart';

extension ScaledSide on BorderSide {
  /// The same side, [t] times as wide.
  ///
  /// Unlike with [scale], a side of Flutter keeps its alignment.
  BorderSide scaled(double t) => scale(t).copyWith(strokeAlign: strokeAlign);
}
