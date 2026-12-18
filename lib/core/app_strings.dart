import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app_strings_ko.dart';
import 'app_strings_ko2.dart';
import 'app_strings_ko3.dart';

/// Lightweight English/Korean localization.
///
/// English text is the key, so `context.tr('Find Jobs')` shows "Find Jobs" in
/// English and the Korean entry from [koStrings] in Korean. Placeholders use
/// `{name}` and are filled from [params]. If a Korean entry is missing the
/// English text is shown instead of an empty label.
///
/// This is registered as a real [LocalizationsDelegate], so every widget that
/// calls `context.tr` rebuilds immediately when the language changes.
class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  static const supportedLocales = <Locale>[Locale('en'), Locale('ko')];
  static const LocalizationsDelegate<AppStrings> delegate = _AppStringsDelegate();

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ?? const AppStrings(Locale('en'));

  bool get isKorean => locale.languageCode == 'ko';

  String t(String text, [Map<String, Object?> params = const {}]) {
    var out = isKorean ? (koStrings[text] ?? koStrings2[text] ?? koStrings3[text] ?? text) : text;
    params.forEach((key, value) => out = out.replaceAll('{$key}', '${value ?? ''}'));
    return out;
  }
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => const ['en', 'ko'].contains(locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) => SynchronousFuture<AppStrings>(AppStrings(locale));

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}

extension AppStringsContext on BuildContext {
  String tr(String text, [Map<String, Object?> params = const {}]) => AppStrings.of(this).t(text, params);
}
