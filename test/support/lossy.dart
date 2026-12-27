import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Reads [image] as from a GPU that stores what it draws compressed with a
/// loss: a square of four pixels a side keeps the least and the most of each
/// channel, and for every pixel one of eight steps between them.
Future<ByteData?> readWithLoss(ui.Image image) async {
  const side = 4, steps = 7;
  final read = (await image.toByteData())!;
  final width = image.width, height = image.height;
  for (var top = 0; top < height; top += side) {
    for (var left = 0; left < width; left += side) {
      for (var c = 0; c < 4; c++) {
        final at = [
          for (var y = top; y < math.min(top + side, height); y++)
            for (var x = left; x < math.min(left + side, width); x++)
              (y * width + x) * 4 + c,
        ];
        final values = at.map(read.getUint8);
        final least = values.reduce(math.min), most = values.reduce(math.max);
        if (least == most) continue;
        for (final i in at) {
          final share = (read.getUint8(i) - least) / (most - least);
          final kept = (share * steps).round() / steps;
          read.setUint8(i, (least + kept * (most - least)).round());
        }
      }
    }
  }
  return read;
}
