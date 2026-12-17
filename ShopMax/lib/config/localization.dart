import 'package:nylo_framework/nylo_framework.dart';

/* Localization
|--------------------------------------------------------------------------
| Application configuration settings.
| Learn more: https://nylo.dev/docs/7.x/configuration
| -------------------------------------------------------------------------
| You can access these config values throughout your app using:
| `LocalizationConfig.languageCode`, `LocalizationConfig.localeType`, etc.
|-------------------------------------------------------------------------- */

final class LocalizationConfig {
  /* languageCode
  | -------------------------------------------------------------------------
  | Define the language code you want to use. E.g. en, es, ar.
  | The language code should match the name of the file i.e /lang/es.json
  | Nullable on purpose: when DEFAULT_LOCALE is `null` in .env the app falls
  | back to the locale from the WooSignal store config.
  |-------------------------------------------------------------------------- */
  static final String? languageCode =
      getEnv('DEFAULT_LOCALE', defaultValue: "en");

  /* localeType
  | -------------------------------------------------------------------------
  | Define if you want the application to read the locale from the users
  | device settings or as you've defined in the [languageCode].
  |-------------------------------------------------------------------------- */
  static const LocaleType localeType = LocaleType.asDefined; // device, asDefined

  /* assetsDirectory
  | -------------------------------------------------------------------------
  | Asset directory for your languages.
  |-------------------------------------------------------------------------- */
  static const String assetsDirectory = 'lang/';

  /* supportedLocales
  | -------------------------------------------------------------------------
  | The locales shipped in lang/. Handed to MaterialApp so Flutter's own
  | localizations (dates, numbers, Material strings) resolve too.
  |-------------------------------------------------------------------------- */
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('de'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('id'),
    Locale('it'),
    Locale('nl'),
    Locale('pt'),
    Locale('th'),
    Locale('tr'),
    Locale('zh'),
  ];

  /* fallbackLanguageCode
  | -------------------------------------------------------------------------
  | Fallback language code if a translation is missing.
  |-------------------------------------------------------------------------- */
  static const String fallbackLanguageCode = 'en';

  /* rtlLanguages
  | -------------------------------------------------------------------------
  | Language codes that use right-to-left text direction.
  |-------------------------------------------------------------------------- */
  static const List<String> rtlLanguages = <String>['ar', 'he', 'fa', 'ur'];

  /// Check if a language code uses right-to-left text direction
  static bool isRtl(String languageCode) => rtlLanguages.contains(languageCode);

  /* debugMissingKeys
  | -------------------------------------------------------------------------
  | Enable debug mode for missing translation keys.
  |-------------------------------------------------------------------------- */
  static final bool debugMissingKeys =
      getEnv('DEBUG_TRANSLATIONS', defaultValue: 'false') == 'true';
}
