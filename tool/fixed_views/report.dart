/// Prints what tool/fixed_views.sh measured, beside an earlier run's numbers
/// when it is given one, and how far the pictures of the two are apart.
///
///     dart run tool/fixed_views/report.dart <out dir> [earlier out dir]
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

typedef _Json = Map<String, Object?>;

void main(List<String> args) {
  final now = _read(args[0]);
  final before = args.length > 1 ? _read(args[1]) : null;
  final measured = [
    for (final name in now.keys)
      if (_at(now, name, ['moving']) != null) name,
  ];
  if (before == null) {
    final shown = measured.isEmpty ? [...now.keys] : measured;
    _table(
      ['', ...shown],
      [
        for (final (title, digits, value) in _columns)
          [
            title,
            for (final name in shown)
              value(now, name)?.toStringAsFixed(digits) ?? '',
          ],
      ],
    );
  } else {
    _compare(now, before, measured);
  }
  for (final MapEntry(key: name, :value) in now.entries) {
    for (final error in (value as _Json)['errors'] as List? ?? const []) {
      stdout.writeln('$name: $error');
    }
    final reused = _at(now, name, ['moving', 'reused']) ?? 0;
    if (reused > 0) stdout.writeln('$name: $reused frames were not drawn anew');
  }
  if (args.length < 2) return;
  final rows = <List<String>>[];
  for (final name in now.keys) {
    final a = File('${args[1]}/$name.png'), b = File('${args[0]}/$name.png');
    if (!a.existsSync() || !b.existsSync()) continue;
    final (changed, most) = _difference(
      _Picture.decode(a.readAsBytesSync()),
      _Picture.decode(b.readAsBytesSync()),
    );
    rows.add([name, '${(changed * 100).toStringAsFixed(3)}%', '$most']);
  }
  _table(['picture', 'pixels apart by over 8 of 255', 'most'], rows);
}

void _compare(_Json now, _Json before, List<String> measured) {
  for (final (title, digits, value) in _columns) {
    final rows = <List<String>>[];
    for (final name in measured) {
      final after = value(now, name), was = value(before, name);
      if (after == null || was == null) continue;
      rows.add([
        name,
        was.toStringAsFixed(digits),
        after.toStringAsFixed(digits),
        if (was == 0)
          ''
        else
          '${((after / was - 1) * 100).toStringAsFixed(1)}%',
      ]);
    }
    if (rows.isNotEmpty) _table([title, 'before', 'now', 'change'], rows);
  }
}

final List<(String, int, double? Function(_Json, String))> _columns = [
  ('tiles', 0, (r, v) => _at(r, v, ['tiles'])),
  ('tiles on the GPU, MB', 1, (r, v) => _at(r, v, ['tileBytes'], 1e6)),
  (
    'textures made while loading, MB',
    1,
    (r, v) => _at(r, v, ['load', 'textureBytes'], 1e6),
  ),
  ('GPU buffers, MB', 1, (r, v) => _heldBytes(r, v, _Held.buffers)),
  ('GPU textures, MB', 1, (r, v) => _heldBytes(r, v, _Held.textures)),
  (
    'GPU textures used within a pass, MB',
    1,
    (r, v) => _heldBytes(r, v, _Held.inPasses),
  ),
  ('draws a moving frame', 0, (r, v) => _count(r, v, 'draws')),
  ('uniform binds a moving frame', 0, (r, v) => _count(r, v, 'uniformBinds')),
  (
    'thousand indices a moving frame',
    0,
    (r, v) => _count(r, v, 'indices', 1e3),
  ),
  ('KB written a moving frame', 0, (r, v) => _count(r, v, 'writeBytes', 1e3)),
  (
    'KB of Dart heap a moving frame',
    0,
    (r, v) => _at(r, v, ['heapBytes'], 1e3),
  ),
  (
    'paint of a still frame, ms',
    2,
    (r, v) => _at(r, v, ['still', 'paintMedianMs']),
  ),
  (
    'paint of a moving frame, ms',
    2,
    (r, v) => _at(r, v, ['moving', 'paintMedianMs']),
  ),
  (
    "labels' share of a moving frame, %",
    0,
    (r, v) {
      final all = _at(r, v, ['moving', 'paintMedianMs']);
      final without = _at(r, '$v-nolabels', ['moving', 'paintMedianMs']);
      return all == null || without == null ? null : (1 - without / all) * 100;
    },
  ),
];

enum _Held { buffers, textures, inPasses }

/// The MB held after the moving frames, or without them after loading.
double? _heldBytes(_Json results, String view, _Held what) {
  final one = results[view] as _Json?;
  final held = (one?['heldMoving'] ?? one?['held']) as _Json?;
  if (held == null) return null;
  var sum = 0;
  for (final MapEntry(:key, :value) in held.entries) {
    final kind = key == 'buffers'
        ? _Held.buffers
        : key.endsWith(' in passes')
        ? _Held.inPasses
        : _Held.textures;
    if (kind == what) sum += value! as int;
  }
  return sum / 1e6;
}

double? _count(_Json results, String view, String what, [double unit = 1]) =>
    _at(results, view, ['moving', 'counts', what], unit);

double? _at(_Json results, String view, List<String> path, [double unit = 1]) {
  Object? value = results[view];
  for (final key in path) {
    value = (value as _Json?)?[key];
  }
  return switch (value) {
    final num n => n / unit,
    null => null,
    _ => 0,
  };
}

_Json _read(String dir) =>
    jsonDecode(File('$dir/results.json').readAsStringSync()) as _Json;

void _table(List<String> head, List<List<String>> rows) {
  String line(List<String> cells) => '| ${cells.join(' | ')} |';
  stdout
    ..writeln(line(head))
    ..writeln(line([for (final _ in head) '---']))
    ..writeAll(rows.map(line), '\n')
    ..writeln('\n');
}

/// The share of pixels with a channel more than 8 apart, and the most any is.
(double, int) _difference(_Picture a, _Picture b) {
  if (a.width != b.width || a.height != b.height) return (1, 255);
  var changed = 0, most = 0;
  for (var i = 0; i < a.rgba.length; i += 4) {
    var apart = 0;
    for (var c = i; c < i + 4; c++) {
      apart = math.max(apart, (a.rgba[c] - b.rgba[c]).abs());
    }
    if (apart > 8) changed++;
    most = math.max(most, apart);
  }
  return (changed / (a.width * a.height), most);
}

/// The pixels of a PNG as Flutter writes them: RGBA, eight bits, one pass.
class _Picture {
  _Picture(this.width, this.height, this.rgba);

  factory _Picture.decode(Uint8List png) {
    final data = ByteData.sublistView(png);
    final width = data.getUint32(16), height = data.getUint32(20);
    if (png[24] != 8 || png[25] != 6 || png[28] != 0) {
      throw const FormatException('not a PNG of plain RGBA');
    }
    final packed = BytesBuilder();
    for (var at = 8; at < png.length; at += data.getUint32(at) + 12) {
      if (String.fromCharCodes(png, at + 4, at + 8) == 'IDAT') {
        packed.add(
          Uint8List.sublistView(png, at + 8, at + 8 + data.getUint32(at)),
        );
      }
    }
    final rows = zlib.decode(packed.takeBytes());
    final stride = width * 4;
    final out = Uint8List(stride * height);
    for (var y = 0, from = 0, at = 0; y < height; y++) {
      final filter = rows[from++];
      for (var x = 0; x < stride; x++, at++) {
        final left = x < 4 ? 0 : out[at - 4];
        final up = y == 0 ? 0 : out[at - stride];
        final corner = x < 4 || y == 0 ? 0 : out[at - stride - 4];
        out[at] =
            rows[from++] +
            switch (filter) {
              1 => left,
              2 => up,
              3 => (left + up) >> 1,
              4 => _paeth(left, up, corner),
              _ => 0,
            };
      }
    }
    return _Picture(width, height, out);
  }

  final int width, height;
  final Uint8List rgba;

  static int _paeth(int left, int up, int corner) {
    final p = left + up - corner;
    final a = (p - left).abs(), b = (p - up).abs(), c = (p - corner).abs();
    return a <= b && a <= c
        ? left
        : b <= c
        ? up
        : corner;
  }
}
