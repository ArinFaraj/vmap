import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';

/// The words the map and its controls say to screen readers and write on the
/// scale bar, and their digits.
///
/// They follow the app's locale in English, Kurdish (Sorani and Kurmanji),
/// Arabic, Persian and Turkish, and are English in any other. An app in
/// another language, or with other words, adds a [delegate]:
///
/// ```dart
/// MaterialApp(
///   localizationsDelegates: [
///     VmapWords.delegate((locale) => const VmapWords(map: 'Karte')),
///   ],
/// )
/// ```
@immutable
class VmapWords {
  /// English, but for the words given.
  const VmapWords({
    this.map = 'Map',
    this.zoom = 'Zoom',
    this.zoomIn = 'Zoom in',
    this.zoomOut = 'Zoom out',
    this.moveNorth = 'Move north',
    this.moveSouth = 'Move south',
    this.moveEast = 'Move east',
    this.moveWest = 'Move west',
    this.turnNorth = 'Turn the map north',
    this.location = 'Your location',
    this.lastLocation = 'Your last known location',
    this.cluster = 'Group',
    this.metres = 'm',
    this.kilometres = 'km',
    this.feet = 'ft',
    this.miles = 'mi',
    this.nauticalMiles = 'nm',
    this.comma = ', ',
    this.digits = '0123456789',
  }) : assert(digits.length == 10);

  /// What the map is called.
  final String map;

  /// Said before the zoom level, as in `Zoom 12`.
  final String zoom;

  /// What the zoom buttons do.
  final String zoomIn;
  final String zoomOut;

  /// The moves a screen reader offers on the map.
  final String moveNorth;
  final String moveSouth;
  final String moveEast;
  final String moveWest;

  /// What the compass does.
  final String turnNorth;

  /// The user's place, and the same once no position has come for a while.
  final String location;
  final String lastLocation;

  /// Said before the number of points in a cluster, as in `Group, 12`.
  final String cluster;

  /// The units of the scale bar.
  final String metres;
  final String kilometres;
  final String feet;
  final String miles;
  final String nauticalMiles;

  /// Between names said one after another.
  final String comma;

  /// The ten digits from zero, for distances, zoom levels and counts.
  final String digits;

  /// [text] with its digits written as [digits].
  String number(String text) => digits == '0123456789'
      ? text
      : text.replaceAllMapped(_digit, (m) => digits[int.parse(m[0]!)]);

  static final _digit = RegExp('[0-9]');

  VmapWords _withDigits(String digits) => VmapWords(
    map: map,
    zoom: zoom,
    zoomIn: zoomIn,
    zoomOut: zoomOut,
    moveNorth: moveNorth,
    moveSouth: moveSouth,
    moveEast: moveEast,
    moveWest: moveWest,
    turnNorth: turnNorth,
    location: location,
    lastLocation: lastLocation,
    cluster: cluster,
    metres: metres,
    kilometres: kilometres,
    feet: feet,
    miles: miles,
    nauticalMiles: nauticalMiles,
    comma: comma,
    digits: digits,
  );

  /// The words where [context] is: those of a [delegate], or vmap's own.
  static VmapWords of(BuildContext context) =>
      Localizations.of<VmapWords>(context, VmapWords) ??
      forLocale(
        Localizations.maybeLocaleOf(context),
        rightToLeft: Directionality.maybeOf(context) == TextDirection.rtl,
      );

  /// vmap's own words in the language of [locale]. `ku` names Sorani as well
  /// as Kurmanji: it is taken for Sorani in the Arabic script, in Iraq and
  /// Iran, and in an app that runs [rightToLeft].
  static VmapWords forLocale(Locale? locale, {bool rightToLeft = false}) =>
      switch (locale?.languageCode) {
        'ckb' => _sorani,
        'kmr' => _kurmanji,
        'ku' =>
          rightToLeft ||
                  locale!.scriptCode == 'Arab' ||
                  const {'IQ', 'IR'}.contains(locale.countryCode)
              ? _sorani
              : _kurmanji,
        'ar' =>
          _easternDigits.contains(locale!.countryCode)
              ? _arabicEastern
              : _arabic,
        'fa' => _persian,
        'tr' => _turkish,
        _ => const VmapWords(),
      };

  /// Gives the app's own words, for the map and all its controls.
  static LocalizationsDelegate<VmapWords> delegate(
    VmapWords Function(Locale locale) words,
  ) => _Delegate(words);

  static const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

  /// Where Arabic is written with its own digits, by the CLDR.
  static const _easternDigits = {
    'BH', 'EG', 'IQ', 'JO', 'KW', 'LB', 'OM', 'PS', 'QA', 'SA', 'SD', //
    'SY', 'YE',
  };

  static const _sorani = VmapWords(
    map: 'نەخشە',
    zoom: 'ئاستی زووم',
    zoomIn: 'نزیککردنەوە',
    zoomOut: 'دوورخستنەوە',
    moveNorth: 'بڕۆ بۆ باکوور',
    moveSouth: 'بڕۆ بۆ باشوور',
    moveEast: 'بڕۆ بۆ ڕۆژهەڵات',
    moveWest: 'بڕۆ بۆ ڕۆژئاوا',
    turnNorth: 'نەخشەکە ڕوو لە باکوور بکە',
    location: 'شوێنی تۆ',
    lastLocation: 'دوایین شوێنی زانراوی تۆ',
    cluster: 'کۆمەڵە',
    metres: 'م',
    kilometres: 'کم',
    feet: 'پێ',
    miles: 'میل',
    nauticalMiles: 'میلی دەریایی',
    comma: '، ',
    digits: _arabicDigits,
  );

  static const _kurmanji = VmapWords(
    map: 'Nexşe',
    zoom: 'Asta zoomê',
    zoomIn: 'Nêzîk bike',
    zoomOut: 'Dûr bixe',
    moveNorth: 'Here bakur',
    moveSouth: 'Here başûr',
    moveEast: 'Here rojhilat',
    moveWest: 'Here rojava',
    turnNorth: 'Nexşeyê ber bi bakur ve bizivirîne',
    location: 'Cihê te',
    lastLocation: 'Cihê te yê dawî yê zanîn',
    cluster: 'Kom',
  );

  static const _arabic = VmapWords(
    map: 'خريطة',
    zoom: 'مستوى التكبير',
    zoomIn: 'تكبير',
    zoomOut: 'تصغير',
    moveNorth: 'التحرك شمالاً',
    moveSouth: 'التحرك جنوباً',
    moveEast: 'التحرك شرقاً',
    moveWest: 'التحرك غرباً',
    turnNorth: 'توجيه الخريطة نحو الشمال',
    location: 'موقعك',
    lastLocation: 'آخر موقع معروف لك',
    cluster: 'مجموعة',
    metres: 'م',
    kilometres: 'كم',
    feet: 'قدم',
    miles: 'ميل',
    nauticalMiles: 'ميل بحري',
    comma: '، ',
  );

  static final _arabicEastern = _arabic._withDigits(_arabicDigits);

  static const _persian = VmapWords(
    map: 'نقشه',
    zoom: 'سطح بزرگ‌نمایی',
    zoomIn: 'بزرگ‌نمایی',
    zoomOut: 'کوچک‌نمایی',
    moveNorth: 'حرکت به شمال',
    moveSouth: 'حرکت به جنوب',
    moveEast: 'حرکت به شرق',
    moveWest: 'حرکت به غرب',
    turnNorth: 'چرخاندن نقشه رو به شمال',
    location: 'موقعیت شما',
    lastLocation: 'آخرین موقعیت شما',
    cluster: 'گروه',
    metres: 'متر',
    kilometres: 'کیلومتر',
    feet: 'فوت',
    miles: 'مایل',
    nauticalMiles: 'مایل دریایی',
    comma: '، ',
    digits: '۰۱۲۳۴۵۶۷۸۹',
  );

  static const _turkish = VmapWords(
    map: 'Harita',
    zoom: 'Yakınlaştırma düzeyi',
    zoomIn: 'Yakınlaştır',
    zoomOut: 'Uzaklaştır',
    moveNorth: 'Kuzeye git',
    moveSouth: 'Güneye git',
    moveEast: 'Doğuya git',
    moveWest: 'Batıya git',
    turnNorth: 'Haritayı kuzeye çevir',
    location: 'Konumunuz',
    lastLocation: 'Bilinen son konumunuz',
    cluster: 'Küme',
    miles: 'mil',
    nauticalMiles: 'deniz mili',
  );
}

class _Delegate extends LocalizationsDelegate<VmapWords> {
  const _Delegate(this.words);

  final VmapWords Function(Locale locale) words;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<VmapWords> load(Locale locale) =>
      SynchronousFuture<VmapWords>(words(locale));

  @override
  bool shouldReload(_Delegate old) => old.words != words;
}
