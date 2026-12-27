import 'package:flutter/services.dart';

const _channel = MethodChannel('phone');

/// What the phone says of itself.
class Phone {
  Phone._(this.about);

  final Map<String, Object?> about;

  static Future<Phone> read() async => Phone._(await _ask('about'));

  static Future<Map<String, Object?>> _ask(String what) async =>
      await _channel.invokeMapMethod<String, Object?>(what) ?? const {};

  String get folder => about['folder']! as String;

  /// The app's memory in words. Android tells the graphics part to some apps
  /// only through a figure that may be five minutes old.
  static Future<String> memory() async {
    final m = await _ask('memory');
    final now = m['graphics'] as int? ?? 0;
    final before = m['graphicsBefore'] as int? ?? 0;
    return '${m['all']} MB${switch ((now, before)) {
      (> 0, _) => ', $now for graphics',
      (_, > 0) => ', lately $before for graphics',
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

  /// Why the app ended the last time it ran.
  static Future<String?> ended() => _channel.invokeMethod<String>('ended');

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
