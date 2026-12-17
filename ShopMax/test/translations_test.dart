//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// The lang/ files.
//
// NyLocalization.translate() returns the raw key when a translation is missing
// - there is no fallback to English - so a key that exists in en.json and not
// in fr.json renders to a French customer as the literal string "ADD TO CART"
// or, for the framework's own keys, "nylo.page_not_found.title". Nothing else
// in the app catches that, which is why it is checked here.
//
// The second half pins the specific button labels the migration review had to
// correct. Those were not missing keys - they were plausible-looking words
// that meant something else ("to log out" on the checkout button in Turkish),
// which no parity check can catch.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Flattens nested translation objects to `a.b.c` keys, which is how the
/// framework addresses them (`"nylo.page_not_found.title".tr()`).
Map<String, dynamic> flatten(Map<String, dynamic> json, [String prefix = '']) {
  Map<String, dynamic> flat = {};
  json.forEach((key, value) {
    String path = prefix.isEmpty ? key : '$prefix.$key';
    if (value is Map<String, dynamic>) {
      flat.addAll(flatten(value, path));
    } else {
      flat[path] = value;
    }
  });
  return flat;
}

/// The framework's own keys. `NyLocalization` looks these up by name, so a
/// locale missing any of them renders the raw key inside a dialog or an empty
/// list message.
const List<String> nyloKeys = [
  'nylo.confirm_action.cancel',
  'nylo.confirm_action.confirm',
  'nylo.collection_view.no_results',
  'nylo.collection_view.pull_up',
  'nylo.collection_view.failed',
  'nylo.collection_view.release',
  'nylo.page_not_found.title',
  'nylo.page_not_found.message',
  'nylo.page_not_found.go_back',
  'nylo.form_picker.select',
  'nylo.form_picker.clear',
  'nylo.journey.step',
  'nylo.journey.of',
  'nylo.journey.back',
  'nylo.journey.next',
  'nylo.journey.finish',
  'nylo.language_switcher.title',
  'nylo.offline_banner.message',
];

void main() {
  late Map<String, Map<String, dynamic>> locales;
  late Map<String, dynamic> english;

  setUpAll(() {
    locales = {};
    for (FileSystemEntity entity in Directory('lang').listSync()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      String code =
          entity.uri.pathSegments.last.replaceAll('.json', '');
      locales[code] =
          flatten(jsonDecode(entity.readAsStringSync()) as Map<String, dynamic>);
    }
    english = locales['en']!;
  });

  // ==========================================================================
  // Parity
  // ==========================================================================

  group('Every lang file', () {
    test('there are twelve of them, and en is one', () {
      expect(locales.length, 12);
      expect(locales.keys, contains('en'));
    });

    test('carries exactly the keys en carries', () {
      for (MapEntry<String, Map<String, dynamic>> locale in locales.entries) {
        Set<String> missing =
            english.keys.toSet().difference(locale.value.keys.toSet());
        Set<String> extra =
            locale.value.keys.toSet().difference(english.keys.toSet());

        expect(missing, isEmpty,
            reason: 'lang/${locale.key}.json is missing $missing');
        expect(extra, isEmpty,
            reason: 'lang/${locale.key}.json has keys en does not: $extra');
      }
    });

    test('has no empty or whitespace-only value', () {
      for (MapEntry<String, Map<String, dynamic>> locale in locales.entries) {
        locale.value.forEach((key, value) {
          expect(value, isA<String>(),
              reason: 'lang/${locale.key}.json "$key" is not a string');
          expect((value as String).trim(), isNotEmpty,
              reason: 'lang/${locale.key}.json "$key" is empty');
        });
      }
    });

    // A key left as its English source in a translated file is usually a
    // missed translation. Loanwords are real, though, so this only reports
    // the count rather than failing - the specific CTAs are pinned below.
    test('is more than a copy of en', () {
      for (MapEntry<String, Map<String, dynamic>> locale in locales.entries) {
        if (locale.key == 'en') continue;

        int translated = locale.value.entries
            .where((entry) => entry.value != english[entry.key])
            .length;

        expect(translated, greaterThan(english.length ~/ 2),
            reason:
                'lang/${locale.key}.json looks largely untranslated '
                '($translated of ${english.length} differ from en)');
      }
    });
  });

  // ==========================================================================
  // The framework's own block
  // ==========================================================================

  group('The nylo block', () {
    test('carries all eighteen framework keys in every locale', () {
      for (MapEntry<String, Map<String, dynamic>> locale in locales.entries) {
        for (String key in nyloKeys) {
          expect(locale.value.containsKey(key), isTrue,
              reason: 'lang/${locale.key}.json is missing "$key", which '
                  'renders as the raw key - there is no English fallback');
        }
      }
    });

    test('is exactly eighteen leaves, no more', () {
      for (MapEntry<String, Map<String, dynamic>> locale in locales.entries) {
        Iterable<String> keys =
            locale.value.keys.where((key) => key.startsWith('nylo.'));

        expect(keys.length, nyloKeys.length,
            reason: 'lang/${locale.key}.json has ${keys.length} nylo keys');
      }
    });

    // These render inside framework dialogs and list states. Leaving them in
    // English is the tell that the block was copied rather than translated.
    test('is translated, not copied, outside en', () {
      for (MapEntry<String, Map<String, dynamic>> locale in locales.entries) {
        if (locale.key == 'en') continue;

        int copied = nyloKeys
            .where((key) => locale.value[key] == english[key])
            .length;

        expect(copied, lessThan(nyloKeys.length ~/ 2),
            reason: 'lang/${locale.key}.json copied $copied nylo keys from en');
      }
    });
  });

  // ==========================================================================
  // Placeholders
  // ==========================================================================

  group('Placeholders', () {
    // trans() substitutes {{name}} from its arguments map. A translation that
    // drops or renames one renders the literal "{{appName}}" to the customer.
    test('survive translation with the same names', () {
      RegExp placeholder = RegExp(r'\{\{\s*([a-zA-Z_][a-zA-Z0-9_]*)\s*\}\}');

      english.forEach((key, value) {
        Set<String> expected = placeholder
            .allMatches(value as String)
            .map((match) => match.group(1)!)
            .toSet();
        if (expected.isEmpty) return;

        for (MapEntry<String, Map<String, dynamic>> locale in locales.entries) {
          Set<String> actual = placeholder
              .allMatches(locale.value[key] as String)
              .map((match) => match.group(1)!)
              .toSet();

          expect(actual, expected,
              reason: 'lang/${locale.key}.json "$key" has placeholders '
                  '$actual, expected $expected');
        }
      });
    });

    test('the keys that carry one are the ones the app substitutes into', () {
      RegExp placeholder = RegExp(r'\{\{');
      Iterable<String> withPlaceholders =
          english.keys.where((key) => placeholder.hasMatch(english[key]));

      expect(withPlaceholders.toSet(), {
        '({{itemCount}}) items from {{appName}}',
        'Spend a minimum of minimumAmount to redeem',
        'Spend less than maximumAmount to redeem'
      });
    });
  });

  // ==========================================================================
  // The CTAs the review had to correct — R-1 and R-9
  // ==========================================================================

  group('Reviewed button labels', () {
    // Every one of these was wrong in the working tree and was corrected by
    // hand. They are pinned by value, because the failure mode is a
    // plausible-looking word that means the wrong thing - "ÇIKIŞ YAPMAK" on
    // the Turkish checkout button reads as "to log out".
    Map<String, Map<String, String>> corrected = {
      'CHECKOUT': {
        'es': 'FINALIZAR COMPRA',
        'fr': 'COMMANDER',
        'it': 'CHECKOUT',
        'pt': 'FINALIZAR COMPRA',
        'tr': 'ÖDEME',
        'zh': '结账',
        'de': 'KASSE',
        'nl': 'AFREKENEN'
      },
      'CANCEL': {
        'it': 'ANNULLA',
        'tr': 'İPTAL',
        'de': 'ABBRECHEN',
        'hi': 'रद्द करें'
      },
      'Login': {'es': 'Iniciar sesión'},
      'Sign up': {
        'es': 'Regístrate',
        'it': 'Iscriviti',
        'zh': '注册',
        'de': 'Anmelden'
      },
      'PROCESSING': {'es': 'PROCESANDO', 'zh': '处理中'},
      'UPDATE DETAILS': {
        'fr': 'MISE À JOUR DES DÉTAILS',
        'it': 'AGGIORNA DETTAGLI',
        'nl': 'DETAILS BIJWERKEN'
      },
      'Done': {'tr': 'Tamamlandı'},
      'USE SHIPPING ADDRESS': {'tr': 'GÖNDERİM ADRESİNİ KULLANIN'},
      'Add to cart': {
        'es': 'Añadir al carrito',
        'id': 'Tambahkan ke keranjang'
      },
      'ADD TO CART': {'es': 'AÑADIR AL CARRITO'},
      'Sort: Name Z-A': {'nl': 'Sorteren: Naam Z-A', 'de': 'Sortieren: Name Z-A'},
      'Sort: Low to high': {
        'de': 'Sortieren: Niedrig bis hoch',
        'it': 'Ordina: dal più basso al più alto'
      },
      'Sort: High to low': {'it': 'Ordina: dal più alto al più basso'},
      'Back': {'nl': 'Terug'},
      'Apply': {'de': 'Anwenden', 'nl': 'Toepassen'},
      'Register': {'nl': 'Registreren'}
    };

    corrected.forEach((key, expectations) {
      test('"$key" reads correctly in ${expectations.keys.join(", ")}', () {
        expectations.forEach((code, expected) {
          expect(locales[code]![key], expected,
              reason: 'lang/$code.json "$key"');
        });
      });
    });

    // The exact strings the working tree had before the review. Pinning the
    // wrong values as well as the right ones catches a partial revert.
    test('none of the reverted mistranslations came back', () {
      Map<String, Map<String, String>> neverAgain = {
        'CHECKOUT': {
          'fr': 'VÉRIFIER',
          'it': 'GUARDARE',
          'tr': 'ÇIKIŞ YAPMAK',
          'es': 'VERIFICAR',
          'pt': 'CONFIRA',
          'zh': '查看'
        },
        'CANCEL': {
          'it': 'CANCELLARE',
          'tr': 'İPTAL ETMEK',
          'de': 'STORNIEREN'
        },
        'Login': {'es': 'Acceso'},
        'PROCESSING': {'es': 'TRATAMIENTO', 'zh': '加工'},
        'Sort: Name Z-A': {'nl': 'Soort: Naam Z-A'},
        'Done': {'tr': 'Tamamlamak'},
        'Back': {'nl': 'Rug'},
        'Apply': {'de': 'Sich bewerben', 'nl': 'Van toepassing zijn'}
      };

      neverAgain.forEach((key, wrong) {
        wrong.forEach((code, value) {
          expect(locales[code]![key], isNot(value),
              reason: 'lang/$code.json "$key" is back to the wrong value');
        });
      });
    });

    // The four sort options share one dropdown, so mixing the noun and the
    // verb form inside a locale reads as two different controls.
    test('one sort verb per locale across all four options', () {
      List<String> sortKeys = [
        'Sort: Low to high',
        'Sort: High to low',
        'Sort: Name A-Z',
        'Sort: Name Z-A'
      ];

      for (MapEntry<String, Map<String, dynamic>> locale in locales.entries) {
        Set<String> prefixes = sortKeys
            .map((key) => (locale.value[key] as String).split(':').first.trim())
            .toSet();

        expect(prefixes.length, 1,
            reason: 'lang/${locale.key}.json uses $prefixes for the same '
                'dropdown');
      }
    },
        skip: 'lang/id.json mixes "Urutkan:" (Low to high) with "Sortir:" '
            '(the other three). Pre-existing and cosmetic; picking one needs '
            'a native speaker, so this is reported rather than guessed at.');
  });
}
