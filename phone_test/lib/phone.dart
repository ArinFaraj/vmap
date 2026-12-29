import 'package:flutter/services.dart';

const _channel = MethodChannel('phone');

/// What the phone says of itself.
class Phone {
  Phone._(this.about);

  final Map<String, Object?> about;

  static Future<Phone> read() async => Phone._(await _ask('about'));

  /// How often the app was opened in this process, this time with it. Android
  /// may keep the process of an app that was left, with what it holds.
  int get opened => about['opened'] as int? ?? 1;

  static Future<Map<String, Object?>> _ask(String what) async =>
      await _channel.invokeMapMethod<String, Object?>(what) ?? const {};

  String get folder => about['folder']! as String;

  /// The app's memory in words. Android tells the graphics part to some apps
  /// only through a figure that may be five minutes old. [held] is what vmap
  /// holds of it, in megabytes.
  static Future<String> memory(int held) async {
    final m = await _ask('memory');
    final now = m['graphics'] as int? ?? 0;
    final before = m['graphicsBefore'] as int? ?? 0;
    return '${m['all']} MB${switch ((now, before)) {
      (> 0, _) => ', $now for graphics, ${now - held} beside vmap',
      (_, > 0) => ', lately $before for graphics, ${before - held} beside vmap',
      _ => '',
    }}';
  }

  static Future<Heat> heat() async {
    final h = await _ask('heat');
    return Heat(
      battery: h['battery'] as double?,
      charge: h['charge'] as int?,
      status: h['status'] as int?,
      plugged: h['plugged'] == true,
      saving: h['saving'] == true,
    );
  }

  /// The last times the app ended, the newest first: when, why, and for a
  /// crash what Android kept of it, a line each.
  static Future<List<List<String>>> ended() async => [
    for (final end
        in await _channel.invokeListMethod<Object?>('ended') ?? const [])
      (end! as List).cast<String>(),
  ];

  /// What the system and the graphics driver logged of this app as a warning
  /// or worse, the last [lines] of it.
  static Future<List<String>> log({int lines = 25}) async =>
      await _channel.invokeListMethod<String>('log', lines) ?? const [];

  /// Ends the app and its process.
  static Future<void> close() => _channel.invokeMethod('close');

  static Future<void> share(String text) =>
      _channel.invokeMethod('share', text);
}

class Heat {
  const Heat({
    this.battery,
    this.charge,
    this.status,
    this.plugged = false,
    this.saving = false,
  });

  final double? battery;
  final int? charge, status;
  final bool plugged, saving;

  static const _names = [
    'none',
    'light',
    'moderate',
    'severe',
    'critical',
    'emergency',
    'shutdown',
  ];

  @override
  String toString() => [
    if (battery case final t?) 'battery $t C',
    if (charge case final c?) '$c%${plugged ? ' charging' : ''}',
    if (status case final s?) 'throttling ${_names.elementAtOrNull(s) ?? s}',
    if (saving) 'power saving on',
  ].join(', ');
}
