import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/i18n/i18n.dart';
import 'package:driverguard/models/enums.dart';

void main() {
  final en = translations[AppLanguage.en]!;
  final fr = translations[AppLanguage.fr]!;

  test('English and French define exactly the same keys', () {
    expect(fr.keys.toSet().difference(en.keys.toSet()), isEmpty,
        reason: 'keys only in FR');
    expect(en.keys.toSet().difference(fr.keys.toSet()), isEmpty,
        reason: 'keys only in EN');
  });

  test('no translation is empty and placeholders match across languages', () {
    final placeholder = RegExp(r'\{(\w+)\}');
    for (final key in en.keys) {
      expect(en[key], isNotEmpty, reason: 'EN $key');
      expect(fr[key], isNotEmpty, reason: 'FR $key');
      final enVars = placeholder.allMatches(en[key]!).map((m) => m[1]).toSet();
      final frVars = placeholder.allMatches(fr[key]!).map((m) => m[1]).toSet();
      expect(frVars, enVars, reason: 'placeholders of $key');
    }
  });

  test('every alert level has a label and a message', () {
    for (final level in AlertLevel.values) {
      expect(en.containsKey('alert.${level.wire}.label'), isTrue);
      expect(en.containsKey('alert.${level.wire}.msg'), isTrue);
    }
  });

  group('translate', () {
    test('looks up per language', () {
      expect(translate(AppLanguage.en, 'tab.home'), 'Home');
      expect(translate(AppLanguage.fr, 'tab.home'), 'Accueil');
    });

    test('replaces {placeholders}', () {
      expect(translate(AppLanguage.en, 'stats.risk', {'score': 72}), 'Risk 72 / 100');
      expect(
        translate(AppLanguage.fr, 'stats.previous', {'n': 3}),
        'Sessions précédentes · 3',
      );
    });

    test('replaces every occurrence and leaves unknown placeholders alone', () {
      expect(
        translate(AppLanguage.en, 'settings.signedInAs', {'phone': '+212600'}),
        startsWith('Signed in as +212600.'),
      );
      expect(translate(AppLanguage.en, 'stats.risk'), 'Risk {score} / 100');
    });

    test('unknown keys fall back to the key itself', () {
      expect(translate(AppLanguage.fr, 'no.such.key'), 'no.such.key');
    });
  });
}
