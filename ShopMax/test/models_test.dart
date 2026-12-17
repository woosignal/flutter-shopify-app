//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// The models in lib/app/models that model_round_trip_test.dart does not cover.
//
// These are the small value objects the checkout is assembled from. None of
// them talk to the network, so what is checked here is the contract each one
// offers its callers: what a default instance looks like, what happens when a
// field is missing, and which of them are safe to hand a null.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/shopify_cart_product.dart' as ws;

import 'package:flutter_app/app/models/billing_details.dart';
import 'package:flutter_app/app/models/bottom_nav_item.dart';
import 'package:flutter_app/app/models/cart_line_item.dart';
import 'package:flutter_app/app/models/checkout_session.dart';
import 'package:flutter_app/app/models/customer_address.dart';
import 'package:flutter_app/app/models/customer_country.dart';
import 'package:flutter_app/app/models/default_shipping.dart';
import 'package:flutter_app/app/models/notification_item.dart';
import 'package:flutter_app/app/models/payment_type.dart';
import 'package:flutter_app/app/models/shipping_type.dart';
import 'package:flutter_app/app/models/user.dart';
import 'package:flutter_app/config/storage_keys.dart';

import 'support/fixtures.dart';
import 'test_app.dart';

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
  });

  nySetUp(() async {
    await resetAppState();
  });

  // ==========================================================================
  // BillingDetails
  // ==========================================================================

  nyGroup('BillingDetails', () {
    nyTest('initSession gives both addresses an empty, non-null shape',
        () async {
      BillingDetails billingDetails = BillingDetails();
      billingDetails.initSession();

      expect(billingDetails.billingAddress, isNotNull);
      expect(billingDetails.shippingAddress, isNotNull);
      expect(billingDetails.billingAddress?.firstName, "");
      expect(billingDetails.shippingAddress?.customerCountry, isNotNull);
      // The checkout's "are we ready to pay" gate reads this, and it has to
      // answer without throwing on a fresh session.
      expect(billingDetails.billingAddress?.hasMissingFields(), isTrue);
    });

    nyTest('the two addresses are separate objects', () async {
      BillingDetails billingDetails = BillingDetails();
      billingDetails.initSession();

      billingDetails.billingAddress?.city = "London";

      expect(billingDetails.shippingAddress?.city, "");
    });

    // taxAmount() is what Cart.taxAmount() reads the rate from. Returning the
    // session rate only once there is a country to tax in is the whole point:
    // an order with no address must not be charged tax.
    nyTest('taxAmount is null until there is a shipping country', () async {
      BillingDetails billingDetails = BillingDetails();
      CheckoutSession.getInstance.tax = 0.2;

      expect(billingDetails.taxAmount(), isNull);

      billingDetails.shippingAddress = CustomerAddress();
      expect(billingDetails.taxAmount(), isNull);
    });

    nyTest('taxAmount is the session rate once an address is set', () async {
      BillingDetails billingDetails = BillingDetails();
      billingDetails.shippingAddress = customerAddress();
      CheckoutSession.getInstance.tax = 0.2;

      expect(billingDetails.taxAmount(), 0.2);
    });

    nyTest('createStripeDetails carries the address, name, email and phone',
        () async {
      BillingDetails billingDetails = BillingDetails();
      billingDetails.billingAddress = customerAddress();
      billingDetails.shippingAddress = customerAddress();

      Map<String, dynamic> details = billingDetails.createStripeDetails();

      expect(details['address']['line1'], "1 Analytical Way");
      expect(details['address']['city'], "London");
      expect(details['address']['postal_code'], "E1 6AN");
      expect(details['address']['state'], "England");
      expect(details['address']['country'], "GB");
      expect(details['shipping']['name'], "Ada, Lovelace");
      expect(details['email'], "ada@example.com");
      expect(details['phone'], "+447700900123");
    });

    nyTest('createStripeDetails omits the keys it has no value for', () async {
      BillingDetails billingDetails = BillingDetails();
      billingDetails.billingAddress =
          CustomerAddress(firstName: "Ada", lastName: "Lovelace");
      billingDetails.shippingAddress = CustomerAddress();

      Map<String, dynamic> details = billingDetails.createStripeDetails();

      expect(details['address'].containsKey('line1'), isFalse);
      expect(details['address'].containsKey('country'), isFalse);
      expect(details.containsKey('email'), isFalse);
      expect(details.containsKey('phone'), isFalse);
    });

    nyTest('getShippingAddressStripe names the country, not its code',
        () async {
      BillingDetails billingDetails = BillingDetails();
      billingDetails.shippingAddress = customerAddress();

      Map<String, String?> shipping =
          billingDetails.getShippingAddressStripe();

      expect(shipping['name'], "Ada, Lovelace");
      expect(shipping['line1'], "1 Analytical Way");
      expect(shipping['city'], "London");
      expect(shipping['postal_code'], "E1 6AN");
      expect(shipping['country'], "United Kingdom");
    });
  });

  // ==========================================================================
  // CustomerCountry / DefaultShipping
  // ==========================================================================

  nyGroup('CustomerCountry', () {
    nyTest('a new country always carries a state object', () async {
      CustomerCountry country = CustomerCountry();

      expect(country.state, isNotNull);
      expect(country.hasState(), isFalse);
    });

    nyTest('hasState is about the state having a name, not existing',
        () async {
      CustomerCountry country = CustomerCountry(
          countryCode: "GB", name: "United Kingdom",
          state: DefaultShippingState(code: "ENG"));

      expect(country.hasState(), isFalse);

      country.state?.name = "England";
      expect(country.hasState(), isTrue);
    });

    // A country with exactly one province has nothing to choose, so the app
    // picks it. With none or several, the customer still has to.
    nyTest('fromDefaultShipping adopts a lone state', () async {
      CustomerCountry country = CustomerCountry.fromDefaultShipping(
          defaultShipping: DefaultShipping(
              code: "GB",
              country: "United Kingdom",
              states: [DefaultShippingState(code: "ENG", name: "England")]));

      expect(country.countryCode, "GB");
      expect(country.name, "United Kingdom");
      expect(country.state?.name, "England");
    });

    nyTest('fromDefaultShipping leaves the state unset when there is a choice',
        () async {
      CustomerCountry country = CustomerCountry.fromDefaultShipping(
          defaultShipping: DefaultShipping(code: "US", country: "United States",
              states: [
                DefaultShippingState(code: "CA", name: "California"),
                DefaultShippingState(code: "NY", name: "New York")
              ]));

      expect(country.name, "United States");
      expect(country.hasState(), isFalse);
    });

    nyTest('fromDefaultShipping leaves the state unset when there are none',
        () async {
      CustomerCountry country = CustomerCountry.fromDefaultShipping(
          defaultShipping:
              DefaultShipping(code: "MC", country: "Monaco", states: []));

      expect(country.name, "Monaco");
      expect(country.state, isNull);
    });

    // Stored addresses predate the customer_country key, so fromJson has to
    // survive a null rather than throw on load.
    nyTest('fromJson tolerates a null payload', () async {
      CustomerCountry country = CustomerCountry.fromJson(null);

      expect(country.countryCode, isNull);
      expect(country.name, isNull);
      expect(country.state, isNull);
    });

    nyTest('toJson writes a null state rather than dropping the key',
        () async {
      Map<String, dynamic> json =
          CustomerCountry(countryCode: "GB", name: "United Kingdom",
                  state: null)
              .toJson();

      expect(json.containsKey('state'), isTrue);
      expect(json['country_code'], "GB");
    });
  });

  nyGroup('DefaultShippingState', () {
    nyTest('round trips through json', () async {
      DefaultShippingState state =
          DefaultShippingState.fromJson({"code": "ENG", "name": "England"});

      expect(state.code, "ENG");
      expect(state.name, "England");
      expect(state.toJson(), {"code": "ENG", "name": "England"});
    });
  });

  // ==========================================================================
  // CustomerAddress behaviour (its json round trip lives in
  // model_round_trip_test.dart)
  // ==========================================================================

  nyGroup('CustomerAddress', () {
    nyTest('addressFull skips the parts that are missing', () async {
      CustomerAddress address = CustomerAddress(
          addressLine: "1 Analytical Way", city: "", postalCode: "E1 6AN");

      expect(address.addressFull(), "1 Analytical Way, E1 6AN");
    });

    nyTest('nameFull joins what is there', () async {
      expect(
          CustomerAddress(firstName: "Ada", lastName: "Lovelace").nameFull(),
          "Ada, Lovelace");
      expect(CustomerAddress(firstName: "Ada", lastName: "").nameFull(), "Ada");
    });

    nyTest('hasMissingFields is true while any required field is blank',
        () async {
      CustomerAddress address = customerAddress();
      expect(address.hasMissingFields(), isFalse);

      address.postalCode = "";
      expect(address.hasMissingFields(), isTrue);
    });

    // A country with provinces has to have one picked; a country without does
    // not. Getting this backwards blocks checkout in half the world.
    nyTest('a country with provinces needs one chosen', () async {
      CustomerAddress address = customerAddress(stateCode: null, stateName: null);

      expect(address.customerCountry?.hasState(), isFalse);
      expect(address.hasMissingFields(), isFalse);
    });
  });

  // ==========================================================================
  // CartLineItem behaviour
  // ==========================================================================

  nyGroup('CartLineItem', () {
    nyTest('getCartTotal multiplies price by quantity', () async {
      expect(cartLine(price: "25.00", quantity: 2).getCartTotal(), "50.0");
      expect(cartLine(price: "25.00", quantity: null).getCartTotal(), "25.0");
      expect(cartLine(price: null, quantity: 3).getCartTotal(), "0.0");
    });

    // Shopify only tells the app a stock count when the store manages
    // inventory. "no inventory management" means unlimited, not out of stock.
    nyTest('a line with no inventory management is always in stock', () async {
      expect(cartLine(inventoryManagement: null).inStock(), isTrue);
    });

    nyTest('a shopify-managed line that oversells is in stock while it has one',
        () async {
      expect(
          cartLine(
                  inventoryManagement: "shopify",
                  inventoryPolicy: "continue",
                  inventoryQuantity: 1)
              .inStock(),
          isTrue);
      expect(
          cartLine(
                  inventoryManagement: "shopify",
                  inventoryPolicy: "continue",
                  inventoryQuantity: 0)
              .inStock(),
          isFalse);
    });

    nyTest('a shopify-managed line that denies overselling reads as out of stock',
        () async {
      expect(
          cartLine(
                  inventoryManagement: "shopify",
                  inventoryPolicy: "deny",
                  inventoryQuantity: 5)
              .inStock(),
          isFalse);
    });

    nyTest('fromProduct maps the chosen variant onto the line', () async {
      ws.CartProduct product = ws.CartProduct(
          id: 101,
          title: "Analytical Engine",
          cartQuantity: 3,
          isVariation: true,
          image: ws.Image(src: "https://example.com/engine.png"),
          variant: ws.Variant(
              id: 202,
              title: "Brass",
              price: "25.00",
              taxable: true,
              weight: 1.5,
              inventoryQuantity: 9,
              inventoryPolicy: "continue",
              inventoryManagement: "shopify"));

      CartLineItem line = CartLineItem.fromProduct(product);

      expect(line.title, "Analytical Engine");
      expect(line.productId, 101);
      expect(line.variationId, 202);
      expect(line.quantity, 3);
      expect(line.price, "25.00");
      expect(line.taxable, isTrue);
      expect(line.variationOptions, "Brass");
      expect(line.imageSrc, "https://example.com/engine.png");
      expect(line.metaData, {});
    });

    nyTest('fromProduct leaves the options blank for a simple product',
        () async {
      ws.CartProduct product = ws.CartProduct(
          id: 101,
          title: "Analytical Engine",
          cartQuantity: 1,
          isVariation: false,
          variant:
              ws.Variant(id: 202, title: "Default Title", price: "25.00"));

      expect(CartLineItem.fromProduct(product).variationOptions, "");
      // No image on the product means no image on the line, not a crash.
      expect(CartLineItem.fromProduct(product).imageSrc, "");
    });
  });

  // ==========================================================================
  // ShippingType / PaymentType / BottomNavItem
  // ==========================================================================

  nyGroup('ShippingType', () {
    nyTest('getTotal returns the raw price by default', () async {
      expect(shippingType(price: "10.00").getTotal(), "10.00");
      expect(shippingType(price: "10.00").getTitle(), "Standard");
    });

    nyTest('getTotal formats with the store currency when asked', () async {
      expect(shippingType(price: "10.00").getTotal(withFormatting: true),
          r"$10.00");
    });

    nyTest('a shipping type with no method answers null', () async {
      ShippingType type = ShippingType();

      expect(type.getTotal(), isNull);
      expect(type.getTitle(), isNull);
    });
  });

  nyGroup('PaymentType', () {
    nyTest('carries the gateway function the checkout calls', () async {
      bool called = false;
      PaymentType paymentType = PaymentType(
          id: 1,
          name: "Stripe",
          desc: "Debit or Credit Card",
          assetImage: "dark_powered_by_stripe.png",
          pay: (context) async => called = true);

      await paymentType.pay(null);

      expect(paymentType.id, 1);
      expect(paymentType.name, "Stripe");
      expect(called, isTrue);
    });
  });

  nyGroup('BottomNavItem', () {
    nyTest('pairs a tab with the widget it shows', () async {
      BottomNavItem item = BottomNavItem(
          id: 1,
          bottomNavigationBarItem: const BottomNavigationBarItem(
              icon: Icon(Icons.home), label: "Home"),
          tabWidget: const SizedBox.shrink());

      expect(item.id, 1);
      expect(item.bottomNavigationBarItem.label, "Home");
      expect(item.tabWidget, isA<SizedBox>());
    });
  });

  // ==========================================================================
  // NotificationItem / User defaults
  // ==========================================================================

  nyGroup('NotificationItem', () {
    nyTest('a new notification starts unread', () async {
      expect(NotificationItem(title: "Shipped").hasRead, isFalse);
    });

    nyTest('reads and writes the snake_case keys the collection stores',
        () async {
      NotificationItem item = NotificationItem.fromJson({
        "id": "n1",
        "title": "Shipped",
        "message": "On its way",
        "type": "order",
        "meta": {"order_id": "7"},
        "has_read": true,
        "created_at": "2025-06-15 10:30:00"
      });

      expect(item.id, "n1");
      expect(item.hasRead, isTrue);
      expect(item.meta, {"order_id": "7"});
      expect(item.toJson()['has_read'], isTrue);
      expect(item.toJson()['created_at'], "2025-06-15 10:30:00");
    });

    nyTest('an empty payload leaves every field null but hasRead absent',
        () async {
      NotificationItem item = NotificationItem.fromJson({});

      expect(item.id, isNull);
      expect(item.title, isNull);
      expect(item.hasRead, isNull);
    });

    nyTest('lives in the same collection NyNotification writes to', () async {
      expect(NotificationItem.key, StorageKeysConfig.appNotifications);
    });
  });

  nyGroup('User', () {
    nyTest('an empty user has no token', () async {
      User user = User();

      expect(user.userId, isNull);
      expect(user.token, isNull);
      expect(user.toJson(), {"token": null, "user_id": null});
    });

    nyTest('fromJson reads the keys toJson writes', () async {
      User user = User.fromJson({"token": "tok_abc", "user_id": "42"});

      expect(user.token, "tok_abc");
      expect(user.userId, "42");
    });

    nyTest('is keyed on the app auth key, not a new one', () async {
      expect(User.key, StorageKeysConfig.auth);
      expect(StorageKeysConfig.auth, 'SK_USER');
    });
  });
}
