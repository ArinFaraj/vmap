import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/platform.dart';
import 'package:vmap/src/style/style_model.dart' show TileCover;
import 'package:vmap/src/tiles/built_tile.dart';
import 'package:vmap/src/tiles/protocol.dart';
import 'package:vmap/src/tiles/tile_id.dart';

void main() {
  test('a worker asks the page for an address and is told its bytes', () {
    final wanted = WorkerReply.fromWire(
      const FetchWanted('https://glyphs/a/0-255.pbf').toWire(),
    );
    expect((wanted as FetchWanted).url, 'https://glyphs/a/0-255.pbf');

    final bytes = Uint8List.fromList([1, 2, 3]);
    final fetched = WorkerRequest.fromWire(Fetched('u', bytes).toWire());
    expect((fetched as Fetched).bytes, [1, 2, 3]);
    expect(
      (WorkerRequest.fromWire(
        const Fetched('u', null).toWire(),
      ) as Fetched).bytes,
      isNull,
    );
  });

  test('a worker started early is told its tile address', () {
    final use = WorkerRequest.fromWire(
      const UseTemplate(
        'https://tiles/{z}/{x}/{y}.pbf',
        TileCover(minZoom: 3, bounds: [1, 2, 3, 4.5], tms: true),
      ).toWire(),
    );
    expect((use as UseTemplate).template, 'https://tiles/{z}/{x}/{y}.pbf');
    expect(use.cover.signature, '3|1.0,2.0,3.0,4.5|true');
  });

  test('a worker tells whether it read the data at an address', () {
    Object? told(Object? failure) =>
        (WorkerReply.fromWire(DataRead(failure).toWire()) as DataRead).failure;
    expect(told(null), isNull);
    expect(
      told(const HttpFailure(404, 'https://data')),
      isA<HttpFailure>()
          .having((f) => f.status, 'status', 404)
          .having((f) => f.url, 'url', 'https://data'),
    );
    expect('${told(const FormatException('no map'))}', contains('no map'));
  });

  test('a worker is told to build for the canvas', () {
    final told = WorkerRequest.fromWire(const BuildForCanvas().toWire());
    expect(told, isA<BuildForCanvas>());
  });

  test('labels sent after their tile name the tile they belong to', () {
    final reply = WorkerReply.fromWire(
      TileRelabeled(
        const TileId(14, 10194, 6422).at(15),
        BuiltTile(const [], const []),
      ).toWire(),
    );
    final relabeled = reply as TileRelabeled;
    expect(relabeled.tile, const TileId(14, 10194, 6422).at(15));
    expect(relabeled.labels.labels, isEmpty);
  });
}
