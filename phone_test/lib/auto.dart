import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A tour that plays by itself. It leaves its pictures, its result and a line
/// on where it is in a folder that `play.py` reads.
class Auto {
  Auto._(this._folder, this.tour);

  /// The tour asked for: `short`, `full`, steps of the full one such as `7,14`,
  /// or `resume` to go on after the app ended.
  final String tour;
  final Directory _folder;

  /// What the pictures show.
  final GlobalKey shown = GlobalKey();

  bool get resumes => tour == 'resume';

  /// The step to play from [step] on, both counted from 0. All are played
  /// where none was named.
  int next(int step) {
    final picked = [
      for (final part in _steps.split(',')) ?int.tryParse(part.trim()),
    ]..sort();
    if (picked.isEmpty) return step;
    final later = picked.where((n) => n > step);
    return later.isEmpty ? 1 << 20 : later.first - 1;
  }

  /// Kept on disk for when the app ends on the way.
  String get _steps {
    final file = File('${_folder.path}/steps.txt');
    return file.existsSync() ? file.readAsStringSync() : '';
  }

  static Auto? of(String? tour, String folder) {
    if (tour == null) return null;
    final auto = Auto._(Directory('$folder/auto'), tour);
    if (!auto.resumes && auto._folder.existsSync()) {
      auto._folder.deleteSync(recursive: true);
    }
    auto._folder.createSync(recursive: true);
    if (!auto.resumes) auto._write('steps.txt', tour);
    return auto;
  }

  /// Says where the tour is, or what somebody has to do: `leave` or
  /// `no network`.
  void tell(String now) => _write('now.txt', now);

  void result(String text) => _write('result.txt', text);

  /// In one go, as another program reads it at any time.
  void _write(String name, String text) {
    final file = File('${_folder.path}/$name.new')
      ..writeAsStringSync('$text\n', flush: true);
    file.renameSync('${_folder.path}/$name');
  }

  Future<void> picture(String name) async {
    final context = shown.currentContext;
    if (context == null || !context.mounted) return;
    final boundary = context.findRenderObject()! as RenderRepaintBoundary;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final image = await boundary.toImage(pixelRatio: ratio);
    try {
      final png = await image.toByteData(format: ImageByteFormat.png);
      File('${_folder.path}/$name.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  }
}
