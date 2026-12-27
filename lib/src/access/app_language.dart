import 'package:flutter/widgets.dart';

/// The app's locale where [context] is, with `ku` told apart: `ckb` for
/// Sorani and `kmr` for Kurmanji. Null outside of any [Localizations].
Locale? appLocaleOf(BuildContext context) {
  final locale = Localizations.maybeLocaleOf(context);
  if (locale?.languageCode != 'ku') return locale;
  final rightToLeft = Directionality.maybeOf(context) == TextDirection.rtl;
  return Locale(isSorani(locale!, rightToLeft: rightToLeft) ? 'ckb' : 'kmr');
}

/// Whether [locale], which is `ku`, means Sorani: in the Arabic script, in
/// Iraq and Iran, and in an app that runs [rightToLeft].
bool isSorani(Locale locale, {bool rightToLeft = false}) =>
    rightToLeft ||
    locale.scriptCode == 'Arab' ||
    const {'IQ', 'IR'}.contains(locale.countryCode);

/// The languages of the names on a map for a reader of [locale], as
/// OpenStreetMap tags them. A variant in another script comes before the
/// plain language, or in its place where its readers cannot read that.
List<String> nameLanguages(Locale? locale) {
  if (locale == null) return const [];
  final Locale(:languageCode, :scriptCode, :countryCode) = locale;
  switch (languageCode) {
    case 'ku':
      return isSorani(locale) ? const ['ckb'] : const ['kmr', 'ku'];
    case 'kmr':
      // `name:ku` is Kurmanji.
      return const ['kmr', 'ku'];
    case 'zh' || 'yue':
      final traditional = scriptCode == null
          ? languageCode == 'yue' ||
                const {'TW', 'HK', 'MO'}.contains(countryCode)
          : scriptCode == 'Hant';
      return [
        if (languageCode == 'yue') 'yue',
        traditional ? 'zh-Hant' : 'zh-Hans',
        'zh',
      ];
    case 'sr' when scriptCode == 'Latn' || countryCode == 'ME':
      return const ['sr-Latn', 'sr'];
    case 'nb' || 'nn':
      return [languageCode, 'no'];
    case 'pa' when scriptCode == 'Arab' || countryCode == 'PK':
      return const ['pnb'];
    default:
      return [languageCode];
  }
}
