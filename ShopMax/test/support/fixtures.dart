//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// Shared fixtures for the test suite. Not a test file itself - `flutter test`
// only collects files ending in `_test.dart`.
//
// Three things every test needs and none of them can share:
//
//   * Cart, CheckoutSession and AppHelper are singletons, so a test that does
//     not reset them inherits whatever the previous one left behind.
//   * woosignal_shopify_api talks to Shopify through its OWN Dio client, not
//     through NyApiService, so NyMockApi cannot see it. It does expose that
//     client as `WooSignalShopify.instance.dio` (@visibleForTesting), which is
//     where [mockShopifyApi] installs its interceptor.
//   * `api<ApiService>(...)` builds a NEW ApiService per call from the
//     apiDecoders factory, so an interceptor added to one instance is gone by
//     the next call. [mockApiService] registers a singleton instead -
//     Nylo.addApiDecoders keeps instances in a separate map that wins over the
//     factories.
//
// No test opens a socket: every request either resolves from a mock or fails
// closed.

import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/woosignal_shopify_api.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_user.dart';
import 'package:woosignal_shopify_api/models/response/order_created_response.dart';
import 'package:woosignal_shopify_api/models/response/woosignal_app.dart' as ws;
import 'package:woosignal_shopify_api/models/shopify_shipping_method.dart';

import 'package:flutter_app/app/models/billing_details.dart';
import 'package:flutter_app/app/models/cart.dart';
import 'package:flutter_app/app/models/cart_line_item.dart';
import 'package:flutter_app/app/models/checkout_session.dart';
import 'package:flutter_app/app/models/customer_address.dart';
import 'package:flutter_app/app/models/customer_country.dart';
import 'package:flutter_app/app/models/default_shipping.dart';
import 'package:flutter_app/app/models/shipping_type.dart';
import 'package:flutter_app/app/networking/api_service.dart';
import 'package:flutter_app/bootstrap/app_helper.dart';
import 'package:flutter_app/config/storage_keys.dart';

/* Store config
|-------------------------------------------------------------------------- */

/// A store config with everything the pages read set to something real.
///
/// [appStatus] is what `StoreConnectedRouteGuard` checks, so it is non-null by
/// default - a fixture with `appStatus: null` is a store that failed to load.
ws.WooSignalApp storeConfig(
    {String appName = "ShopMax",
    int appDebug = 0,
    int? appStatus = 1,
    String currencyCode = "usd",
    String currencySymbol = r"$",
    bool? taxesIncluded,
    bool? taxShipping,
    bool wishlistEnabled = true,
    bool disableShipping = false,
    bool stripeEnabled = false,
    bool paypalEnabled = false,
    bool codEnabled = false,
    bool? firebaseFcmIsEnabled = false,
    String? locale,
    String? theme,
    String? supportEmail,
    Map<String, dynamic>? themeColors}) {
  ws.WooSignalApp shopifyApp = ws.WooSignalApp(
      appName: appName,
      appDebug: appDebug,
      appStatus: appStatus,
      appLogo: null,
      appTermsLink: "https://example.com/terms",
      appPrivacyLink: "https://example.com/privacy",
      disableShipping: disableShipping,
      wishlistEnabled: wishlistEnabled,
      stripeEnabled: stripeEnabled,
      paypalEnabled: paypalEnabled,
      codEnabled: codEnabled,
      locale: locale,
      theme: theme,
      supportEmail: supportEmail,
      themeColors: themeColors ?? defaultThemeColors(),
      currencyMeta: ws.CurrencyMeta(
          code: currencyCode,
          symbol: currencySymbol,
          symbolNative: currencySymbol));
  shopifyApp.taxesIncluded = taxesIncluded;
  shopifyApp.taxShipping = taxShipping;
  shopifyApp.firebaseFcmIsEnabled = firebaseFcmIsEnabled;
  return shopifyApp;
}

/// The colour map `WoosignalProvider` seeds before the store answers. The
/// theme colours read straight through it, so tests that assert a colour need
/// the same values the app ships.
Map<String, dynamic> defaultThemeColors() => {
      'light': {
        'background': '0xFFFFFFFF',
        'primary_text': '0xFF000000',
        'button_background': '0xFF529cda',
        'button_text': '0xFFFFFFFF',
        'app_bar_background': '0xFFFFFFFF',
        'app_bar_text': '0xFF3a3d40',
      },
      'dark': {
        'background': '0xFF212121',
        'primary_text': '0xFFE1E1E1',
        'button_background': '0xFFFFFFFF',
        'button_text': '0xFF232c33',
        'app_bar_background': '0xFF2C2C2C',
        'app_bar_text': '0xFFFFFFFF',
      }
    };

/// Install [config] as the store the app booted with.
void useStoreConfig(ws.WooSignalApp config) {
  AppHelper.instance.shopifyAppConfig = config;
}

/// The state the app is in before the store config lands: every screen builds
/// at least once like this, so the helpers have to survive it.
void useNoStoreConfig() {
  AppHelper.instance.shopifyAppConfig = null;
}

/* Addresses and carts
|-------------------------------------------------------------------------- */

CustomerAddress customerAddress(
        {String? firstName = "Ada",
        String? lastName = "Lovelace",
        String? addressLine = "1 Analytical Way",
        String? city = "London",
        String? postalCode = "E1 6AN",
        String? emailAddress = "ada@example.com",
        String? phoneNumber = "+447700900123",
        String? countryCode = "GB",
        String? countryName = "United Kingdom",
        String? stateCode = "ENG",
        String? stateName = "England"}) =>
    CustomerAddress(
        firstName: firstName,
        lastName: lastName,
        addressLine: addressLine,
        city: city,
        postalCode: postalCode,
        emailAddress: emailAddress,
        phoneNumber: phoneNumber,
        customerCountry: CustomerCountry(
            countryCode: countryCode,
            name: countryName,
            state: DefaultShippingState(code: stateCode, name: stateName)));

CartLineItem cartLine(
        {String? title = "Difference Engine",
        int? productId = 1,
        int? variationId,
        int? quantity = 2,
        String? price = "25.00",
        bool? taxable = true,
        String? inventoryPolicy,
        String? inventoryManagement,
        int? inventoryQuantity}) =>
    CartLineItem(
        title: title,
        productId: productId,
        variationId: variationId,
        quantity: quantity,
        price: price,
        taxable: taxable,
        inventoryPolicy: inventoryPolicy,
        inventoryManagement: inventoryManagement,
        inventoryQuantity: inventoryQuantity);

ShippingType shippingType({String price = "10.00", String title = "Standard"}) =>
    ShippingType(
        shippingMethod:
            ShippingMethod(code: "standard", price: price, title: title));

/* Whole-checkout setup
|-------------------------------------------------------------------------- */

/// Puts the app back to a known state: a fresh store config, an empty cart and
/// a checkout session with nothing selected.
///
/// Every test that touches storage or a singleton should start here. Pass
/// [config] to change the store, then seed the cart / session on top.
Future<void> resetAppState({ws.WooSignalApp? config}) async {
  useStoreConfig(config ?? storeConfig());
  await Cart.getInstance.clear();
  CheckoutSession.getInstance.clear();
  CheckoutSession.getInstance.tax = null;
  CheckoutSession.getInstance.taxName = null;
  CheckoutSession.getInstance.shipToDifferentAddress = false;
  await NyStorage.delete(StorageKeysConfig.customerBillingDetails);
  await NyStorage.delete(StorageKeysConfig.customerShippingDetails);
  await NyStorage.delete(StorageKeysConfig.wishlistProducts);
  await NyStorage.delete(StorageKeysConfig.appNotifications);
  logoutTestCustomer();
}

/// A checkout that is ready to pay for: an address on both sides, a shipping
/// method, a tax rate and one line in the cart.
Future<void> seedCheckout(
    {double? taxRate = 0.2,
    String? shippingPrice = "10.00",
    CustomerAddress? billingAddress,
    CustomerAddress? shippingAddress,
    List<CartLineItem>? cartLineItems}) async {
  CheckoutSession checkoutSession = CheckoutSession.getInstance;
  checkoutSession.initSession();
  checkoutSession.tax = taxRate;
  checkoutSession.taxName = "VAT";
  checkoutSession.billingDetails = BillingDetails();
  checkoutSession.billingDetails?.billingAddress =
      billingAddress ?? customerAddress();
  checkoutSession.billingDetails?.shippingAddress =
      shippingAddress ?? billingAddress ?? customerAddress();
  checkoutSession.shippingType =
      shippingPrice == null ? null : shippingType(price: shippingPrice);

  await Cart.getInstance
      .saveCartToPref(cartLineItems: cartLineItems ?? [cartLine()]);
}

/* Authentication
|-------------------------------------------------------------------------- */

/// Signs a customer in the way the SDK's own `authUserLoggedIn()` reads it:
/// an [AuthCustomer] sitting in the Backpack under `Nylo.authKey()`.
///
/// Note the SDK reads `Auth.data()` and casts it straight to `AuthCustomer?`,
/// so the Backpack has to hold the object, not its JSON.
void loginTestCustomer({String uid = "42", String accessToken = "tok_abc"}) {
  Backpack.instance.save(
      StorageKeysConfig.auth,
      AuthCustomer.fromJson({
        "user": {
          "uid": uid,
          "accessToken": accessToken,
          "expiresAt": "2099-01-01T00:00:00Z"
        }
      }));
}

void logoutTestCustomer() {
  Backpack.instance.delete(StorageKeysConfig.auth);
}

/* API mocks
|-------------------------------------------------------------------------- */

/// Routes every `woosignal_shopify_api` call to [handler] instead of the
/// network.
///
/// [handler] is given the request path (e.g. `cart-check`) and the decoded
/// request body, and returns the JSON the API would have answered with. Return
/// `null` to answer with a 500, which is how the SDK's own error path is
/// reached (it swallows the exception and hands the caller `null`).
///
/// Call once per test file from `nySetUpAll`, after `bootTestApp()`.
Future<void> mockShopifyApi(
    Future<dynamic> Function(String path, dynamic data) handler) async {
  await WooSignalShopify.instance.init(appKey: "test_app_key", debugMode: false);

  Dio dio = WooSignalShopify.instance.dio;
  dio.interceptors.clear();
  dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler0) async {
    dynamic response = await handler(options.path, options.data);
    if (response == null) {
      handler0.reject(DioException(
          requestOptions: options,
          response: Response(requestOptions: options, statusCode: 500),
          type: DioExceptionType.badResponse));
      return;
    }
    handler0.resolve(Response(
        requestOptions: options, statusCode: 200, data: response));
  }));
}

/// Answers every Shopify call with `null` (a 500). Pages that fetch on init
/// then take their "could not load" branch, which is usually what a render
/// test wants.
Future<void> mockShopifyApiOffline() async =>
    await mockShopifyApi((path, data) async => null);

/// Routes `api<ApiService>(...)` to [handler].
///
/// Nothing in the app goes through ApiService at the moment (PayPal goes
/// through WooSignal), but a customer's own requests would. Returning `null`
/// rejects the request with [statusCode].
void mockApiService(
    Future<dynamic> Function(RequestOptions options) handler,
    {int statusCode = 500}) {
  ApiService apiService = ApiService();
  apiService.dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler0) async {
    dynamic response = await handler(options);
    if (response == null) {
      handler0.reject(DioException(
          requestOptions: options,
          response:
              Response(requestOptions: options, statusCode: statusCode),
          type: DioExceptionType.badResponse));
      return;
    }
    handler0.resolve(Response(
        requestOptions: options, statusCode: 200, data: response));
  }));
  Nylo.instance.addApiDecoders({ApiService: apiService});
}

/* API payloads
|-------------------------------------------------------------------------- */

/// What `getProduct` answers with. One simple product, one variant, one image.
Map<String, dynamic> productPayload(
        {int id = 101,
        String title = "Analytical Engine",
        String price = "25.00",
        String? bodyHtml = "<p>A calculating machine</p>",
        int inventoryQuantity = 9,
        String inventoryPolicy = "continue"}) =>
    {
      "product": {
        "id": id,
        "title": title,
        "body_html": bodyHtml,
        "vendor": "Babbage",
        "product_type": "Machine",
        "handle": "analytical-engine",
        "status": "active",
        "variants": [
          {
            "id": 202,
            "product_id": id,
            "title": "Default Title",
            "price": price,
            "taxable": true,
            "weight": 1.5,
            "inventory_quantity": inventoryQuantity,
            "inventory_policy": inventoryPolicy,
            "inventory_management": "shopify",
            "requires_shipping": true
          }
        ],
        "options": [],
        "images": [
          {
            "id": 1,
            "product_id": id,
            "src": "https://example.com/engine.png",
            "variant_ids": []
          }
        ],
        "image": {
          "id": 1,
          "product_id": id,
          "src": "https://example.com/engine.png",
          "variant_ids": []
        }
      }
    };

/// What `getCountries` answers with.
Map<String, dynamic> countriesPayload() => {
      "countries": [
        {
          "id": 1,
          "code": "GB",
          "name": "United Kingdom",
          "tax": 0.2,
          "tax_name": "VAT",
          "provinces": [
            {
              "id": 1,
              "country_id": 1,
              "code": "ENG",
              "name": "England",
              "tax": 0.2,
              "tax_percentage": 20
            }
          ]
        },
        {
          "id": 2,
          "code": "FR",
          "name": "France",
          "tax": 0.2,
          "tax_name": "TVA",
          "provinces": []
        }
      ]
    };

/// What `authCustomer` answers with.
Map<String, dynamic> customerPayload() => {
      "email": "ada@example.com",
      "firstName": "Ada",
      "lastName": "Lovelace",
      "uid": "gid://shopify/Customer/42",
      "defaultAddress": {
        "address1": "1 Analytical Way",
        "city": "London",
        "zip": "E1 6AN",
        "phone": "+447700900123",
        "country": "United Kingdom",
        "countryCode": "GB",
        "province": "England",
        "provinceCode": "ENG"
      }
    };

/// What `cartCheck` echoes back for [cartLineItems].
List<dynamic> cartCheckPayload([List<CartLineItem>? cartLineItems]) =>
    (cartLineItems ?? [cartLine()]).map((line) => line.toJson()).toList();

/// A handler that answers every endpoint a page can reach during a render.
Future<dynamic> Function(String, dynamic) pageApiHandler(
        {List<CartLineItem>? cartLineItems}) =>
    (String path, dynamic data) async {
      // The real endpoint echoes the cart back after checking stock, so the
      // mock does too - answering with a fixed line instead would silently
      // replace whatever the test seeded.
      if (path.contains('cart-check')) {
        if (data is Map && data['data'] is List) return data['data'];
        return cartCheckPayload(cartLineItems);
      }
      if (path.contains('countries')) return countriesPayload();
      if (path.contains('auth/customer')) return customerPayload();
      if (path.startsWith('products/')) return productPayload();
      if (path.startsWith('order/')) return orderPayload();
      if (path.contains('ws/app-status')) {
        return {"status": "200", "result": {"value": 1}};
      }
      return null;
    };

/// Gives [page] the route data it would have been pushed with.
///
/// `NyStatefulWidget.data()` reads through its controller's request, which the
/// router normally fills in - a page pumped directly has to be handed it.
T withRouteData<T extends NyStatefulWidget>(T page, dynamic data) {
  page.controller.request = NyRequest(args: NyArgument(data));
  return page;
}

/// What `getOrder` answers with — one fulfilled order with a single line.
Map<String, dynamic> orderPayload() => {
      "name": "#1001",
      "processedAt": "2025-06-15T10:30:00Z",
      "displayFulfillmentStatus": "FULFILLED",
      "fullyPaid": true,
      "subtotalLineItemsQuantity": 2,
      "billingAddress": {
        "firstName": "Ada",
        "lastName": "Lovelace",
        "address1": "1 Analytical Way",
        "city": "London",
        "province": "England",
        "zip": "E1 6AN"
      },
      "shippingAddress": {
        "firstName": "Ada",
        "lastName": "Lovelace",
        "address1": "1 Analytical Way",
        "city": "London",
        "province": "England",
        "zip": "E1 6AN"
      },
      "lineItems": [
        {"id": "1", "name": "Analytical Engine", "title": "Analytical Engine",
          "quantity": 2}
      ],
      "totalPriceSet": {
        "shopMoney": {"amount": "50.00", "currencyCode": "USD"}
      },
      "subtotalPriceSet": {
        "shopMoney": {"amount": "50.00", "currencyCode": "USD"}
      }
    };

/// What `createOrder` answers with, i.e. the data the checkout status page is
/// pushed with.
OrderCreatedResponse orderCreatedResponse() =>
    OrderCreatedResponse.fromJson({
      "order": {
        "id": 1001,
        "email": "ada@example.com",
        "total_price": "50.00",
        "currency": "USD",
        "financial_status": "paid",
        "line_items": [
          {
            "id": 1,
            "title": "Analytical Engine",
            "name": "Analytical Engine",
            "quantity": 2,
            "price": "25.00"
          }
        ]
      }
    });
