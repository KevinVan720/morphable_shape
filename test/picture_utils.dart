import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Draws something into a box with the given size.
typedef Drawing = void Function(Canvas canvas, Size size);

/// Compares [drawings] with a picture in the folder `test/pictures`.
///
/// Each of them is compared on its own, and the names of those that have changed
/// are in the message. Edges may be a little smoother or harder than in the
/// picture, because this depends on the computer and the version of Flutter. But
/// if a shape has moved by half a pixel, it is noticed.
///
/// If something has to look different, run `flutter test --update-goldens`, and
/// look at the pictures before you commit them.
Future<void> expectPicture(
  String name,
  Map<String, Drawing> drawings, {
  int columns = 7,
  Size size = const Size(100, 80),
  double padding = 10,
}) async {
  final cell = Size(size.width + 2 * padding, size.height + 2 * padding);
  final rows = (drawings.length / columns).ceil();
  Offset placeOf(int i) =>
      Offset(i % columns * cell.width, i ~/ columns * cell.height);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xFFFFFFFF), BlendMode.src);
  for (final (i, draw) in drawings.values.indexed) {
    canvas
      ..save()
      ..translate(placeOf(i).dx + padding, placeOf(i).dy + padding);
    draw(canvas, size);
    canvas.restore();
  }
  final width = (columns * cell.width).ceil();
  final image = await recorder
      .endRecording()
      .toImage(width, max(1, (rows * cell.height).ceil()));
  addTearDown(image.dispose);

  final file = File('test/pictures/$name.png');
  Future<void> save(File file) async {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    file
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  }

  if (autoUpdateGoldenFiles) return save(file);
  expect(file.existsSync(), isTrue, reason: '${file.path} is missing.');
  final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
  final expected = (await codec.getNextFrame()).image;
  codec.dispose();
  addTearDown(expected.dispose);
  expect((image.width, image.height), (expected.width, expected.height),
      reason: 'The number of drawings in ${file.path} has changed.');
  final a = (await image.toByteData())!, b = (await expected.toByteData())!;
  final changed = [
    for (final (i, name) in drawings.keys.indexed)
      if (_changedPixels(a, b, width, placeOf(i) & cell) case final pixels
          when pixels > 10)
        '$name ($pixels pixels)',
  ];
  if (changed.isEmpty) return;
  final now = File('test/failures/$name.png');
  await save(now);
  fail('These look different in ${now.path} than in ${file.path}:\n'
      '${changed.join('\n')}');
}

/// How many pixels in an [area] have changed by more than a quarter.
int _changedPixels(ByteData a, ByteData b, int width, Rect area) {
  int count = 0;
  for (int y = area.top.round(); y < area.bottom.round(); y++) {
    for (int x = area.left.round(); x < area.right.round(); x++) {
      for (int i = (y * width + x) * 4, k = 0; k < 3; k++) {
        if ((a.getUint8(i + k) - b.getUint8(i + k)).abs() > 64) {
          count++;
          break;
        }
      }
    }
  }
  return count;
}
