import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../store/session_store.dart';
import 'translations.dart';

export 'translations.dart' show translations;

/// Looks up [key] for [lang]; falls back to English, then to the raw key.
/// `{name}` placeholders are replaced from [vars]
/// (port of `useTranslation().t` in `src/i18n/useTranslation.ts`).
String translate(
  AppLanguage lang,
  String key, [
  Map<String, Object?> vars = const {},
]) {
  var str = translations[lang]?[key] ?? translations[AppLanguage.en]![key] ?? key;
  vars.forEach((k, v) {
    str = str.split('{$k}').join(v.toString());
  });
  return str;
}

extension TranslateContext on BuildContext {
  /// Current language, *subscribing* this widget to language changes.
  /// Only valid inside `build` (Provider's `select` asserts anywhere else).
  AppLanguage get language =>
      select<SessionStore, AppLanguage>((s) => s.settings.language);

  /// `context.t('home.start')` — for use inside `build`: the widget rebuilds
  /// when the language changes.
  String t(String key, [Map<String, Object?> vars = const {}]) =>
      translate(language, key, vars);

  /// Same lookup without subscribing — use it in event handlers and async
  /// callbacks (button presses, dialogs), where `t` would throw in debug mode.
  String tr(String key, [Map<String, Object?> vars = const {}]) => translate(
        read<SessionStore>().settings.language,
        key,
        vars,
      );
}
