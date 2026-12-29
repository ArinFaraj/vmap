import 'package:flutter/widgets.dart';

import '../access/app_language.dart';
import '../engine.dart';
import '../engine_options.dart';
import '../errors.dart';
import '../gpu/gpu_shim/shared/page_image.dart' show pageFramesWait;
import '../options.dart';
import 'marker.dart';

/// The engine a map widget draws with: an app's own, or one it makes from
/// [VmapEngineOptions] and keeps in step with the widget. Either is given
/// the widget's markers. It lets memory go when the system runs short,
/// redraws labels when the system's fonts change, and keeps the widget's
/// listener on whichever engine draws. Make one in `initState`, [update]
/// it in `didUpdateWidget` and [dispose] it with the widget.
class VmapEngineOwner with WidgetsBindingObserver {
  VmapEngineOwner({
    required VmapEngineOptions options,
    required this._onError,
    List<VmapMarker> markers = const [],
    VmapEngine? engine,
    this._onChanged,
    Locale? locale,
  }) {
    _use(engine, options, markers, locale);
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  final void Function(VmapError error) _onError;
  final VoidCallback? _onChanged;

  /// The app's language where [context] is, for the `locale` of an owner: the
  /// built in style writes names in it unless the style says otherwise. Read
  /// it from `didChangeDependencies` on, to hear when it changes.
  static Locale? localeOf(BuildContext context) => appLocaleOf(context);

  /// The engine the app gave, if any.
  VmapEngine? _app;

  /// The engine made here when the app gave none, disposed here.
  VmapEngine? _made;

  /// The app's engine when it gave one, otherwise the one made here.
  VmapEngine get engine => _app ?? _made!;

  /// The owners giving each app's engine markers, the latest last. The
  /// engine draws the latest's, and the one before's again once it goes.
  static final _givers = Expando<List<VmapEngineOwner>>();

  /// The markers given here.
  List<VmapMarker> _markers = const [];

  /// What the engine made here was made with.
  VmapConfig? _config;

  /// The app's language last given.
  Locale? _locale;

  void _use(
    VmapEngine? app,
    VmapEngineOptions options,
    List<VmapMarker> markers,
    Locale? locale,
  ) {
    _app = app;
    pageFramesWait = markers.isNotEmpty;
    _config = app == null ? options.config : null;
    _made = app == null
        ? (VmapEngine.withOptions(options, locale: locale)..onError = _onError)
        : null;
    _locale = app == null ? locale : null;
    _giveLocale(locale);
    _giveMarkers(markers);
    if (_onChanged case final listener?) engine.addListener(listener);
  }

  /// Tells the engine the language around the widget, and again only once
  /// that is another, as maps in two languages may draw with one engine.
  void _giveLocale(Locale? locale) {
    if (locale == null || locale == _locale) return;
    _locale = locale;
    engine.locale = locale;
  }

  /// An app's engine is given [markers] only once the widget has some, so
  /// those the app set on it itself stay. Of the maps drawing with one
  /// engine, the one that gave it markers last has them drawn.
  void _giveMarkers(List<VmapMarker> markers) {
    final app = _app;
    if (app == null) {
      engine.markers = markers;
      return;
    }
    final givers = _givers[app] ??= [];
    final wasLatest = identical(givers.lastOrNull, this);
    _markers = markers;
    if (markers.isEmpty) {
      givers.remove(this);
    } else if (!givers.contains(this)) {
      givers.add(this);
    }
    if (wasLatest || identical(givers.lastOrNull, this)) {
      app.markers = givers.lastOrNull?._markers ?? const [];
    }
  }

  void _letGo() {
    if (_onChanged case final listener?) engine.removeListener(listener);
    if (_app != null) _giveMarkers(const []);
    _made?.dispose();
  }

  /// Gives the engine [markers] between updates, as when their sizes turn
  /// out.
  void giveMarkers(List<VmapMarker> markers) => _giveMarkers(markers);

  /// Follows a rebuilt widget. The engine made here goes once the app
  /// gives one, and a new one is made if the app's goes, or when the config
  /// is another.
  void update({
    required VmapEngineOptions options,
    required List<VmapMarker> markers,
    VmapEngine? engine,
    Locale? locale,
  }) {
    if (engine != _app || engine == null && options.config != _config) {
      _letGo();
      _use(engine, options, markers, locale);
      return;
    }
    _giveLocale(locale);
    _made?.update(options);
    _giveMarkers(markers);
  }

  @override
  void didHaveMemoryPressure() => engine.trimMemory();

  /// A font arriving late, as the browser's fallback fonts do, draws the
  /// labels again; those drawn before it keep their boxes otherwise.
  void _fontsChanged() => engine.fontsChanged();

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    _letGo();
  }
}
