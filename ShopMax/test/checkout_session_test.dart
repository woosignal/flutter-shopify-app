//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// The checkout session, lib/app/models/checkout_session.dart.
//
// One singleton holds everything the customer picked between the cart and the
// payment sheet: their addresses, the shipping method, the coupon and the tax
// rate. Two of those are also written to disk so "remember my details" works
// on the next visit, and those two keys are the ones an upgrading customer
// already has data under.
//
// The money math on top of the session is covered by checkout_tax_test.dart;
// what is checked here is the session's own lifecycle and persistence.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/discount_code.dart';

import 'package:flutter_app/app/models/billing_details.dart';
import 'package:flutter_app/app/models/cart.dart';
import 'package:flutter_app/app/models/checkout_session.dart';
import 'package:flutter_app/app/models/customer_address.dart';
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
  // Lifecycle
  // ==========================================================================

  nyGroup('Session lifecycle', () {
    nyTest('initSession starts a session with no shipping chosen yet',
        () async {
      CheckoutSession checkoutSession = CheckoutSession.getInstance;
      checkoutSession.initSession();

      expect(checkoutSession.billingDetails, isNotNull);
      expect(checkoutSession.shippingType, isNull);
    });

    nyTest('clear drops the details, shipping, payment and coupon', () async {
      CheckoutSession checkoutSession = CheckoutSession.getInstance;
      await seedCheckout();
      checkoutSession.coupon = DiscountCode(code: "SAVE10");

      checkoutSession.clear();

      expect(checkoutSession.billingDetails, isNull);
      expect(checkoutSession.shippingType, isNull);
      expect(checkoutSession.paymentType, isNull);
      expect(checkoutSession.coupon, isNull);
    });

    // The tax rate and its label are set when the customer picks a shipping
    // destination and are deliberately outlived by clear() - the cart page
    // clears the coupon on entry and must not wipe the rate with it.
    nyTest('clear leaves the tax rate alone', () async {
      CheckoutSession checkoutSession = CheckoutSession.getInstance;
      checkoutSession.tax = 0.2;
      checkoutSession.taxName = "VAT";

      checkoutSession.clear();

      expect(checkoutSession.tax, 0.2);
      expect(checkoutSession.taxName, "VAT");
    });

    nyTest('ship to a different address is off until the customer asks',
        () async {
      expect(CheckoutSession.getInstance.shipToDifferentAddress, isFalse);
    });

    nyTest('the same instance is handed to every caller', () async {
      CheckoutSession.getInstance.taxName = "GST";

      expect(CheckoutSession.getInstance.taxName, "GST");
      expect(identical(CheckoutSession.getInstance, CheckoutSession.getInstance),
          isTrue);
    });
  });

  // ==========================================================================
  // Address persistence
  // ==========================================================================

  nyGroup('Remembered addresses', () {
    nyTest('the billing address round trips through storage', () async {
      await seedCheckout();

      await CheckoutSession.getInstance.saveBillingAddress();
      CustomerAddress? restored =
          await CheckoutSession.getInstance.getBillingAddress();

      expect(restored, isNotNull);
      expect(restored?.firstName, "Ada");
      expect(restored?.addressLine, "1 Analytical Way");
      expect(restored?.emailAddress, "ada@example.com");
      expect(restored?.phoneNumber, "+447700900123");
      expect(restored?.customerCountry?.countryCode, "GB");
      expect(restored?.customerCountry?.state?.name, "England");
    });

    nyTest('the shipping address round trips through its own key', () async {
      await seedCheckout(
          billingAddress: customerAddress(city: "London"),
          shippingAddress: customerAddress(
              firstName: "Charles", city: "Manchester", phoneNumber: null));

      await CheckoutSession.getInstance.saveBillingAddress();
      await CheckoutSession.getInstance.saveShippingAddress();

      expect((await CheckoutSession.getInstance.getBillingAddress())?.city,
          "London");
      expect((await CheckoutSession.getInstance.getShippingAddress())?.city,
          "Manchester");
      expect(
          (await CheckoutSession.getInstance.getShippingAddress())?.firstName,
          "Charles");
    });

    // These two key strings are what an upgrading customer's saved details
    // already live under. Renaming either silently forgets them.
    nyTest('is written under the legacy CS_ keys', () async {
      await seedCheckout();
      await CheckoutSession.getInstance.saveBillingAddress();
      await CheckoutSession.getInstance.saveShippingAddress();

      expect(StorageKeysConfig.customerBillingDetails, "CS_BILLING_DETAILS");
      expect(StorageKeysConfig.customerShippingDetails, "CS_SHIPPING_DETAILS");

      String? raw =
          await NyStorage.read(StorageKeysConfig.customerBillingDetails);
      Map<String, dynamic> decoded = jsonDecode(raw!);

      expect(decoded['first_name'], "Ada");
      expect(decoded['customer_country']['country_code'], "GB");
    });

    nyTest('nothing saved reads back as null, not an empty address', () async {
      expect(await CheckoutSession.getInstance.getBillingAddress(), isNull);
      expect(await CheckoutSession.getInstance.getShippingAddress(), isNull);
    });

    nyTest('clearing forgets the remembered details', () async {
      await seedCheckout();
      await CheckoutSession.getInstance.saveBillingAddress();
      await CheckoutSession.getInstance.saveShippingAddress();

      await CheckoutSession.getInstance.clearBillingAddress();
      await CheckoutSession.getInstance.clearShippingAddress();

      expect(await CheckoutSession.getInstance.getBillingAddress(), isNull);
      expect(await CheckoutSession.getInstance.getShippingAddress(), isNull);
    });

    nyTest('saving with no address on the session writes nothing', () async {
      CheckoutSession.getInstance.billingDetails = BillingDetails();

      await CheckoutSession.getInstance.saveBillingAddress();
      await CheckoutSession.getInstance.saveShippingAddress();

      expect(await CheckoutSession.getInstance.getBillingAddress(), isNull);
      expect(await CheckoutSession.getInstance.getShippingAddress(), isNull);
    });

    // The checkout details page copies the billing address onto the shipping
    // side unless "ship to a different address" is ticked, so a customer who
    // only fills the billing form still gets a shippable order.
    nyTest('one address used on both sides round trips as both', () async {
      CustomerAddress address = customerAddress();
      await seedCheckout(billingAddress: address, shippingAddress: address);

      await CheckoutSession.getInstance.saveBillingAddress();
      await CheckoutSession.getInstance.saveShippingAddress();

      expect((await CheckoutSession.getInstance.getBillingAddress())?.addressFull(),
          (await CheckoutSession.getInstance.getShippingAddress())?.addressFull());
    });
  });

  // ==========================================================================
  // Coupon and shipping selections
  // ==========================================================================

  nyGroup('Session selections', () {
    nyTest('holds the coupon the customer applied', () async {
      CheckoutSession.getInstance.coupon =
          DiscountCode(code: "SAVE10", id: 7);

      expect(CheckoutSession.getInstance.coupon?.code, "SAVE10");
    });

    nyTest('holds the shipping method the customer picked', () async {
      CheckoutSession.getInstance.shippingType =
          shippingType(price: "4.99", title: "Express");

      expect(CheckoutSession.getInstance.shippingType?.getTitle(), "Express");
      expect(CheckoutSession.getInstance.shippingType?.getTotal(), "4.99");
    });
  });

  // ==========================================================================
  // total()
  // ==========================================================================

  nyGroup('Session total', () {
    nyTest('is the cart when there is no shipping and no tax', () async {
      await seedCheckout(taxRate: 0, shippingPrice: null);

      expect(await CheckoutSession.getInstance.total(), "50.00");
    });

    nyTest('adds the shipping the customer picked', () async {
      await seedCheckout(taxRate: 0, shippingPrice: "10.00");

      expect(await CheckoutSession.getInstance.total(), "60.00");
    });

    // Tax is added on top only when the store's prices exclude it. Adding it
    // in the other two modes would charge the customer twice.
    nyTest('adds tax only when the store prices exclude it', () async {
      await resetAppState(config: storeConfig(taxesIncluded: false));
      await seedCheckout(taxRate: 0.2, shippingPrice: null);
      expect(await CheckoutSession.getInstance.total(), "60.00");

      await resetAppState(config: storeConfig(taxesIncluded: true));
      await seedCheckout(taxRate: 0.2, shippingPrice: null);
      expect(await CheckoutSession.getInstance.total(), "50.00");

      await resetAppState(config: storeConfig());
      await seedCheckout(taxRate: 0.2, shippingPrice: null);
      expect(await CheckoutSession.getInstance.total(), "50.00");
    });

    nyTest('an empty cart with shipping still totals the shipping', () async {
      await seedCheckout(taxRate: 0, cartLineItems: []);

      expect(await CheckoutSession.getInstance.total(), "10.00");
    });

    nyTest('formats with the store currency when asked', () async {
      await seedCheckout(taxRate: 0, shippingPrice: "10.00");

      expect(await CheckoutSession.getInstance.total(withFormat: true),
          r"$60.00");
    });

    nyTest('reflects a cart change without being told', () async {
      await seedCheckout(taxRate: 0, shippingPrice: null);
      expect(await CheckoutSession.getInstance.total(), "50.00");

      await Cart.getInstance
          .updateQuantity(cartLineItem: cartLine(), incrementQuantity: 1);

      expect(await CheckoutSession.getInstance.total(), "75.00");
    });
  });
}
