import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:morphable_shape/src/morph/matcher.dart';
import 'package:morphable_shape/src/morph/outline.dart';

/// Which places of two outlines turn into each other.
///
/// Both outlines are cut into the same number of pieces.
class OutlineMatch {
  const OutlineMatch._(this.begin, this.end);

  /// Each node becomes the node with the same number of the other outline.
  factory OutlineMatch.nodeByNode(int length) {
    final cuts = OutlineCuts.atNodes(length);
    return OutlineMatch._(cuts, cuts);
  }

  /// Finds the match with the least movement, turning and stretching.
  ///
  /// The match from [end] to [begin] is always the same one.
  factory OutlineMatch.find(Outline begin, Outline end, Size size) {
    if (begin.compareTo(end) > 0) {
      final match = OutlineMatch.find(end, begin, size);
      return OutlineMatch._(match.end, match.begin);
    }
    // Both outlines have to run in the same direction.
    final isReversed = begin.signedArea * end.signedArea < 0;
    final (beginCuts, endCuts) =
        Matcher(begin, isReversed ? end.reversed : end, size).match();
    return OutlineMatch._(
        beginCuts, isReversed ? endCuts.ofReversed() : endCuts);
  }

  final OutlineCuts begin, end;

  /// The number of pieces.
  int get length => begin.length;
}

/// Where an outline is cut, in order.
///
/// The places are stored as a segment and a position in it, so they can also be
/// used for the same shape in another size.
class OutlineCuts {
  const OutlineCuts(this.outlineLength, this._segments, this._positions)
      : _isReversed = false;

  const OutlineCuts._reversed(
      this.outlineLength, this._segments, this._positions)
      : _isReversed = true;

  OutlineCuts.atNodes(this.outlineLength)
      : _segments = Int32List.fromList([
          for (int i = 0; i < outlineLength; i++) i,
        ]),
        _positions = Float64List(outlineLength),
        _isReversed = false;

  /// The same cuts, for an outline that has to be reversed first.
  OutlineCuts ofReversed() =>
      OutlineCuts._reversed(outlineLength, _segments, _positions);

  /// The number of segments an outline needs to have.
  final int outlineLength;

  final Int32List _segments;
  final Float64List _positions;
  final bool _isReversed;

  /// The number of pieces.
  int get length => _segments.length;

  /// Cuts an [outline] into pieces.
  Outline cut(Outline outline) =>
      (_isReversed ? outline.reversed : outline).cut(_segments, _positions);

  /// The piece a place of the outline ends up in, and the position in it.
  (int, double) pieceAt(int segment, double position) {
    if (_isReversed) {
      segment = outlineLength - 1 - segment;
      position = 1 - position;
    }
    for (int i = 0; i < length; i++) {
      if (_segments[i] != segment) continue;
      final next = (i + 1) % length;
      final from = _positions[i];
      final to = _segments[next] == segment && _positions[next] >= from
          ? _positions[next]
          : 1.0;
      if (position >= from - 1e-9 && position <= to + 1e-9) {
        return (i, to > from ? (position - from) / (to - from) : 0);
      }
    }
    return (0, 0);
  }

  /// The segment of the outline that a [piece] is a part of.
  int segmentOf(int piece) =>
      _isReversed ? outlineLength - 1 - _segments[piece] : _segments[piece];
}
