//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// Shared setup for the test suite. Not a test file itself - `flutter test`
// only collects files ending in `_test.dart`.
//
// Nothing here reaches the network, but note that `NyMockApi` is NOT the
// reason: in nylo_support 7.28.0 nothing in `DioApiService` consults it, so
// `NyMockApi.respond(...)` intercepts no request at all. The two API layers
// this app uses are mocked at the Dio level instead - see
// `test/support/fixtures.dart` (`mockShopifyApi`, `mockApiService`).

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/woosignal_app.dart' as ws;

import 'package:flutter_app/app/providers/woosignal_provider.dart';
import 'package:flutter_app/bootstrap/app_helper.dart';
import 'package:flutter_app/bootstrap/env.g.dart';
import 'package:flutter_app/bootstrap/providers.dart';

/// The app's providers, minus the one that talks to woosignal.com.
///
/// `WoosignalProvider.setup()` calls `api.getApp()` to fetch your store config.
/// A test must never depend on a live store, so it is dropped here and the
/// config is seeded by [bootTestApp] instead.
Map<Type, NyProvider> get testProviders =>
    Map<Type, NyProvider>.of(providers)..remove(WoosignalProvider);

/// A stand-in for what `getApp()` would have returned.
ws.WooSignalApp fakeStoreConfig() => ws.WooSignalApp(
    appName: "ShopMax",
    appDebug: 0,
    currencyMeta: ws.CurrencyMeta(code: "usd", symbol: r"$"));

/// Boots the app the way `main.dart` does, minus the network.
///
/// Call from `nySetUpAll`, after `NyTest.init()`.
Future<Nylo> bootTestApp() async {
  FlutterSecureStorage.setMockInitialValues({});

  // DesignConfig.appFont is GoogleFonts.outfit(), and google_fonts fetches the
  // .ttf over HTTP the first time a theme is built. NyTest.init() does not turn
  // that off, so it is turned off here - it is the one thing in the suite that
  // would otherwise reach the network.
  GoogleFonts.config.allowRuntimeFetching = false;

  // Reads the values compiled into lib/bootstrap/env.g.dart by
  // `dart run nylo_framework:main make:env`.
  NyEnvRegistry.register(getter: Env.get);

  // The two lines Nylo.init() runs before setupApplication() in main.dart.
  // Without them anything that formats a date - NyNotification.addNotification
  // does, on every stored notification - throws LocaleDataException.
  Intl.defaultLocale = getEnv('DEFAULT_LOCALE', defaultValue: 'en');
  await initializeDateFormatting();

  AppHelper.instance.shopifyAppConfig = fakeStoreConfig();

  Nylo nylo = await setupApplication(testProviders);

  // The boot phase, exactly as Boot.nylo() runs it. Skipping it is tempting
  // but wrong: `EventProvider.boot()` is what calls `nylo.addEventBus()`, and
  // without that every `updateState()` / `stateAction()` in the app silently
  // logs "Event bus not defined" and returns - so the cart badge, the quantity
  // steppers and the payment loader would all appear to do nothing. It also
  // saves the Nylo instance to the Backpack and runs `nylo.initRoutes()`.
  //
  // FirebaseProvider.boot() returns early because the fake store config has
  // FCM disabled, so no plugin is touched.
  await bootFinished(nylo, testProviders);

  return nylo;
}
