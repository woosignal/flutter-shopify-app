//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// lib/config/* and the generated environment.
//
// Nylo v7 compiles .env into lib/bootstrap/env.g.dart, so a customer runs
// `dart run nylo_framework:main make:env` and the app reads the generated
// values - never the .env file at runtime. These tests hold that generated
// output to the contract the app was written against: the types getEnv hands
// back, the defaults it falls back to, and the storage-key strings that
// upgrading customers already have data under.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/app/controllers/product_detail_controller.dart';
import 'package:flutter_app/app/models/notification_item.dart';
import 'package:flutter_app/app/models/payment_type.dart';
import 'package:flutter_app/app/models/user.dart';
import 'package:flutter_app/app/networking/api_service.dart';
import 'package:flutter_app/bootstrap/decoders.dart';
import 'package:flutter_app/config/app.dart';
import 'package:flutter_app/config/currency.dart';
import 'package:flutter_app/config/localization.dart';
import 'package:flutter_app/config/payment_gateways.dart';
import 'package:flutter_app/config/storage_keys.dart';
import 'package:flutter_app/config/toast_notification.dart';
import 'package:flutter_app/bootstrap/enums/symbol_position_enums.dart';

import 'test_app.dart';

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
  });

  // ==========================================================================
  // The generated environment
  // ==========================================================================

  nyGroup('Environment', () {
    nyTest('every key the app reads is present', () async {
      for (String key in [
        'APP_NAME',
        'APP_VERSION',
        'APP_ENV',
        'APP_DEBUG',
        'APP_URL',
        'API_BASE_URL',
        'ASSET_PATH',
        'SHOW_SPLASH_SCREEN',
        'WOOSIGNAL_APP_KEY',
        'RAZORPAY_API_KEY',
        'PRODUCT_PLACEHOLDER_IMAGE'
      ]) {
        expect(getEnv(key), isNotNull, reason: '$key is missing from .env');
      }
    });

    // APP_KEY is Nylo's own encryption key. make:env strips it out of the
    // generated map on purpose, and the app must never read it.
    nyTest('APP_KEY is not readable from the app', () async {
      expect(getEnv('APP_KEY'), isNull);
    });

    nyTest('the WooSignal key is its own, un-clashing name', () async {
      expect(getEnv('WOOSIGNAL_APP_KEY'), isNotNull);
      expect(getEnv('WOOSIGNAL_APP_KEY'), isA<String>());
    });

    // `DEFAULT_LOCALE=null` in .env has to decode to a Dart null, not the
    // string "null": WoosignalProvider tests it with `== null` and only then
    // lets the store config choose the locale.
    nyTest('an env value of null decodes to a Dart null', () async {
      expect(getEnv('DEFAULT_LOCALE', defaultValue: null), isNull);
      expect(getEnv('STRIPE_ACCOUNT'), isNull);
      expect(getEnv('ENCRYPT_KEY'), isNull);
      expect(getEnv('SUPPORT_EMAIL'), isNull);
    });

    nyTest('booleans decode as bools, not strings', () async {
      expect(getEnv('APP_DEBUG'), isA<bool>());
      expect(getEnv('APP_DEBUG'), isFalse);
      expect(getEnv('SHOW_SPLASH_SCREEN'), isA<bool>());
      expect(getEnv('SHOW_SPLASH_SCREEN'), isFalse);
    });

    nyTest('a quoted empty value decodes to an empty string', () async {
      expect(getEnv('RAZORPAY_API_KEY'), "");
    });

    // PayPal goes through WooSignal, which holds the store's PayPal secret.
    // Anything in .env ships inside the app, so no PayPal key may be there.
    nyTest('no PayPal credentials are in the app', () async {
      expect(getEnv('PAYPAL_CLIENT_ID'), isNull);
      expect(getEnv('PAYPAL_SECRET_KEY'), isNull);
      expect(getEnv('PAYPAL_LIVE_MODE'), isNull);
    });

    nyTest('a key that is not in .env falls back to the default', () async {
      expect(getEnv('A_KEY_THAT_DOES_NOT_EXIST'), isNull);
      expect(getEnv('A_KEY_THAT_DOES_NOT_EXIST', defaultValue: 'fallback'),
          'fallback');
      expect(getEnv('A_KEY_THAT_DOES_NOT_EXIST', defaultValue: false), isFalse);
    });

    // A key that IS present but null wins over the default - this is why the
    // .env comment tells customers to leave WOOSIGNAL_API_URL commented out
    // rather than setting it to null.
    nyTest('a present-but-null key beats the default', () async {
      expect(getEnv('STRIPE_ACCOUNT', defaultValue: 'fallback'), isNull);
    });
  });

  // ==========================================================================
  // AppConfig
  // ==========================================================================

  nyGroup('AppConfig', () {
    nyTest('reads through to the generated env', () async {
      expect(AppConfig.appName, getEnv('APP_NAME'));
      expect(AppConfig.version, getEnv('APP_VERSION'));
      expect(AppConfig.appUrl, getEnv('APP_URL'));
      expect(AppConfig.environment, getEnv('APP_ENV'));
      expect(AppConfig.apiBaseUrl, getEnv('API_BASE_URL'));
    });

    // The migration moved public/ to assets/. ASSET_PATH is what every image
    // path in the app is built from.
    nyTest('assets live under assets/, not public/', () async {
      expect(AppConfig.assetPath, "assets");
      expect(getEnv('ASSET_PATH'), "assets");
    });

    nyTest('the splash screen is off by default', () async {
      expect(AppConfig.showSplashScreen, isFalse);
    });
  });

  // ==========================================================================
  // Storage keys
  // ==========================================================================

  nyGroup('StorageKeysConfig', () {
    // Every one of these strings is a key an upgrading customer already has
    // data sitting under. Renaming any of them silently forgets their cart,
    // their saved address or their login.
    nyTest('the persisted key strings are unchanged', () async {
      expect(StorageKeysConfig.auth, 'SK_USER');
      expect(StorageKeysConfig.userToken, 'USER_TOKEN');
      expect(StorageKeysConfig.cart, 'CART_SESSION');
      expect(StorageKeysConfig.customerBillingDetails, 'CS_BILLING_DETAILS');
      expect(StorageKeysConfig.customerShippingDetails, 'CS_SHIPPING_DETAILS');
      expect(StorageKeysConfig.wishlistProducts, 'CS_WISHLIST_PRODUCTS');
      expect(StorageKeysConfig.appNotifications, 'app_notifications');
      expect(StorageKeysConfig.bearerToken, 'SK_BEARER_TOKEN');
    });

    nyTest('the auth key is the one synced on boot', () async {
      List<StorageKey> keys = await (StorageKeysConfig.syncedOnBoot())();

      expect(keys, contains(StorageKeysConfig.auth));
    });

    nyTest('Nylo authenticates against the same key', () async {
      expect(Nylo.authKey(), StorageKeysConfig.auth);
    });
  });

  // ==========================================================================
  // Localization
  // ==========================================================================

  nyGroup('LocalizationConfig', () {
    // Flutter resolves its own Material/date/number localizations from this
    // list. A locale shipped in lang/ but missing here renders the app's own
    // strings translated and everything Flutter provides in English.
    nyTest('supportedLocales matches the files in lang/', () async {
      List<String> shipped = Directory('lang')
          .listSync()
          .whereType<File>()
          .map((file) => file.uri.pathSegments.last)
          .where((name) => name.endsWith('.json'))
          .map((name) => name.replaceAll('.json', ''))
          .toList()
        ..sort();

      List<String> supported = LocalizationConfig.supportedLocales
          .map((locale) => locale.languageCode)
          .toList()
        ..sort();

      expect(supported, shipped);
    });

    nyTest('falls back to English', () async {
      expect(LocalizationConfig.fallbackLanguageCode, 'en');
      expect(LocalizationConfig.supportedLocales, contains(const Locale('en')));
    });

    nyTest('reads its files from lang/', () async {
      expect(LocalizationConfig.assetsDirectory, 'lang/');
      expect(LocalizationConfig.localeType, LocaleType.asDefined);
    });

    // Nullable on purpose: a null languageCode is what lets the WooSignal
    // store config pick the locale in WoosignalProvider.
    nyTest('the language code is null while DEFAULT_LOCALE is null', () async {
      expect(LocalizationConfig.languageCode, isNull);
    });

    nyTest('knows which languages are right to left', () async {
      expect(LocalizationConfig.isRtl('ar'), isTrue);
      expect(LocalizationConfig.isRtl('he'), isTrue);
      expect(LocalizationConfig.isRtl('en'), isFalse);
      // None of the shipped locales are RTL, so nothing renders mirrored.
      for (Locale locale in LocalizationConfig.supportedLocales) {
        expect(LocalizationConfig.isRtl(locale.languageCode), isFalse);
      }
    });

    nyTest('missing-key debugging is off in the shipped build', () async {
      expect(LocalizationConfig.debugMissingKeys, isFalse);
    });
  });

  // ==========================================================================
  // Currency and gateways
  // ==========================================================================

  nyGroup('Currency and gateways', () {
    nyTest('the currency symbol sits on the left', () async {
      expect(appCurrencySymbolPosition, SymbolPositionType.left);
    });

    // appPaymentGateways is the customer-facing override list. Shipping it
    // non-empty would force those gateways on every store regardless of the
    // dashboard.
    nyTest('no payment gateway is forced on', () async {
      expect(appPaymentGateways, isEmpty);
    });

    nyTest('the three gateways the README advertises are wired up', () async {
      expect(paymentTypeList.map((p) => p.name).toList(),
          ["Stripe", "PayPal", "RazorPay"]);
    });

    nyTest('every gateway has a unique id, an image and a pay function',
        () async {
      expect(paymentTypeList.map((p) => p.id).toSet().length,
          paymentTypeList.length);

      for (PaymentType paymentType in paymentTypeList) {
        expect(paymentType.assetImage, isNotEmpty);
        expect(paymentType.desc, isNotEmpty);
        expect(paymentType.pay, isNotNull);
      }
    });
  });

  // ==========================================================================
  // Toast notification styles
  // ==========================================================================

  nyGroup('ToastNotificationConfig', () {
    // R-10: an error toast shown with the 'success' id renders with a green
    // tick. All four ids have to exist for the call sites to pick the right
    // one.
    nyTest('registers all four styles', () async {
      expect(ToastNotificationConfig.styles.keys.toSet(),
          {'success', 'warning', 'info', 'danger'});
    });

    nyTest('every style is a factory the framework can call', () async {
      for (Object? style in ToastNotificationConfig.styles.values) {
        expect(style, isA<ToastStyleFactory>());
      }
    });
  });

  // ==========================================================================
  // The .env shipped to customers
  // ==========================================================================

  nyGroup('The shipped .env', () {
    late String env;

    nySetUpAll(() {
      env = File('.env').readAsStringSync();
    });

    // Customers clone the repo and run make:env. That fails without an
    // APP_KEY, so one is shipped pre-generated.
    nyTest('ships a generated APP_KEY so make:env runs first time', () async {
      expect(env, contains('APP_KEY='));
      RegExp appKey = RegExp(r'^APP_KEY=(.+)$', multiLine: true);
      expect(appKey.firstMatch(env)?.group(1)?.trim().length, 32);
    });

    nyTest('uses WOOSIGNAL_APP_KEY, never the reserved APP_KEY', () async {
      expect(env, contains('WOOSIGNAL_APP_KEY='));
      expect(env, isNot(contains('\nAPP_KEY="your app key"')));
    });

    // Theme ids moved into code in v7; leaving them in .env would look like
    // they still did something.
    nyTest('carries no theme ids', () async {
      expect(env, isNot(contains('LIGHT_THEME_ID')));
      expect(env, isNot(contains('DARK_THEME_ID')));
    });

    nyTest('.env-example mirrors .env key for key', () async {
      Set<String> keysIn(String contents) => contents
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty && !line.startsWith('#'))
          .map((line) => line.split('=').first)
          .toSet();

      expect(keysIn(File('.env-example').readAsStringSync()), keysIn(env));
    });
  });

  // ==========================================================================
  // Decoders
  // ==========================================================================

  nyGroup('Decoders', () {
    // NyStorage.readCollection() and NyStorage.read<T>() look the type up
    // here; without an entry they assert as soon as there is data to decode.
    nyTest('the models the app reads back from storage have a decoder',
        () async {
      Map<Type, dynamic> decoders = Backpack.instance.nylo().getModelDecoders();

      expect(decoders.keys, contains(User));
      expect(decoders.keys, contains(NotificationItem));
      expect(decoders.keys, contains(List<NotificationItem>));
    });

    nyTest('the api and controller decoders are registered', () async {
      expect(apiDecoders.keys, contains(ApiService));
      expect(controllers.keys, contains(ProductDetailController));
    });
  });
}
