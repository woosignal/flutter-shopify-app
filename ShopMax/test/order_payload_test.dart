//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// The order payload, lib/bootstrap/data/order_shopify.dart.
//
// buildOrderShopify() is the last thing that runs before real money turns into
// a real Shopify order, and it is called by all three payment gateways. Every
// field it sets is something a merchant sees in Shopify admin or something
// their fulfilment, tax or payout reconciliation keys on.
//
// checkout_tax_test.dart already covers the money math (tax modes, the
// charged-equals-declared invariant, the billing/shipping phone fallback and
// the country/province fields). This file covers everything else the payload
// carries - and the fields it deliberately does not.

import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/shopify_order.dart';

import 'package:flutter_app/app/models/cart.dart';
import 'package:flutter_app/app/models/checkout_session.dart';
import 'package:flutter_app/bootstrap/data/order_shopify.dart';

import 'support/fixtures.dart';
import 'test_app.dart';

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
    // buildOrderShopify asks the SDK who the customer is when one is logged
    // in. Everything else it needs is local.
    await mockShopifyApi((path, data) async {
      if (path.contains('auth/customer')) {
        return {
          "email": "ada@example.com",
          "firstName": "Ada",
          "lastName": "Lovelace",
          "uid": "gid://shopify/Customer/42"
        };
      }
      return null;
    });
  });

  nySetUp(() async {
    await resetAppState(config: storeConfig(taxesIncluded: false));
    await seedCheckout();
  });

  // ==========================================================================
  // financial_status — R-3
  // ==========================================================================

  nyGroup('financial_status', () {
    // This is the field the review flagged for sign-off: every real gateway
    // calls buildOrderShopify(markPaid: true), so every real order now lands
    // in Shopify as "paid" rather than "authorized".
    nyTest('is paid once the money has been taken', () async {
      expect((await buildOrderShopify(markPaid: true)).financialStatus, "paid");
    });

    nyTest('is paid by default', () async {
      expect((await buildOrderShopify()).financialStatus, "paid");
    });

    nyTest('is authorized when the charge has not settled', () async {
      expect((await buildOrderShopify(markPaid: false)).financialStatus,
          "authorized");
    });
  });

  // ==========================================================================
  // Line items
  // ==========================================================================

  nyGroup('Line items', () {
    nyTest('one line per cart line, with its quantity and price', () async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(productId: 1, quantity: 2, price: "25.00"),
        cartLine(
            productId: 2, quantity: 1, price: "10.50", taxable: false,
            title: "Punch Card")
      ]);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.lineItems?.length, 2);
      expect(order.lineItems?[0].productId, 1);
      expect(order.lineItems?[0].quantity, 2);
      expect(order.lineItems?[0].price, "25.00");
      expect(order.lineItems?[0].taxable, isTrue);
      expect(order.lineItems?[1].productId, 2);
      expect(order.lineItems?[1].quantity, 1);
      expect(order.lineItems?[1].taxable, isFalse);
    });

    nyTest('every line requires shipping', () async {
      ShopifyOrder order = await buildOrderShopify();

      expect(order.lineItems?.every((line) => line.requiresShipping == true),
          isTrue);
    });

    nyTest('carries the variant the customer chose', () async {
      await Cart.getInstance
          .saveCartToPref(cartLineItems: [cartLine(variationId: 202)]);

      expect((await buildOrderShopify()).lineItems?.first.variantId, 202);
    });

    // A simple product has no variant. Sending variant_id: 0 or null would be
    // Shopify rejecting the order, so the field is left off instead.
    nyTest('leaves the variant off a simple product', () async {
      await Cart.getInstance
          .saveCartToPref(cartLineItems: [cartLine(variationId: null)]);
      expect((await buildOrderShopify()).lineItems?.first.variantId, isNull);

      await Cart.getInstance
          .saveCartToPref(cartLineItems: [cartLine(variationId: 0)]);
      expect((await buildOrderShopify()).lineItems?.first.variantId, isNull);
    });

    nyTest('an empty cart produces an order with no lines', () async {
      await Cart.getInstance.clear();

      ShopifyOrder order = await buildOrderShopify();

      expect(order.lineItems, isEmpty);
    });
  });

  // ==========================================================================
  // Currency, test mode and receipts
  // ==========================================================================

  nyGroup('Currency and flags', () {
    // Shopify wants an upper-case ISO code on the order. The presentment
    // currency and the transaction keep the raw code the store config gave.
    nyTest('the order currency is upper-cased, presentment is not', () async {
      await resetAppState(config: storeConfig(currencyCode: "gbp"));
      await seedCheckout();

      ShopifyOrder order = await buildOrderShopify();

      expect(order.currency, "GBP");
      expect(order.presentmentCurrency, "gbp");
      expect(order.transactions?.first.currency, "gbp");
    });

    nyTest('a debug store marks the order and the transaction as a test',
        () async {
      await resetAppState(config: storeConfig(appDebug: 1));
      await seedCheckout();

      ShopifyOrder order = await buildOrderShopify();

      expect(order.test, isTrue);
      expect(order.transactions?.first.test, isTrue);
    });

    nyTest('a live store does not', () async {
      await resetAppState(config: storeConfig(appDebug: 0));
      await seedCheckout();

      ShopifyOrder order = await buildOrderShopify();

      expect(order.test, isFalse);
      expect(order.transactions?.first.test, isFalse);
    });

    // Shopify emails the customer; the app does not ask it to send a second
    // set of receipts on top.
    nyTest('does not ask Shopify to send receipts', () async {
      ShopifyOrder order = await buildOrderShopify();

      expect(order.sendReceipt, isFalse);
      expect(order.sendFulfillmentReceipt, isFalse);
    });
  });

  // ==========================================================================
  // Transaction
  // ==========================================================================

  nyGroup('Transaction', () {
    nyTest('is a single successful sale for the checkout total', () async {
      await seedCheckout(taxRate: 0, shippingPrice: "10.00");

      ShopifyOrder order = await buildOrderShopify();

      expect(order.transactions?.length, 1);
      expect(order.transactions?.first.kind, "sale");
      expect(order.transactions?.first.status, "success");
      expect(order.transactions?.first.amount, "60.00");
    });
  });

  // ==========================================================================
  // Customer and email
  // ==========================================================================

  nyGroup('Customer', () {
    nyTest('a guest order carries the billing email and no customer',
        () async {
      logoutTestCustomer();

      ShopifyOrder order = await buildOrderShopify();

      expect(order.customer, isNull);
      expect(order.email, "ada@example.com");
    });

    nyTest('a signed-in order carries the Shopify customer id', () async {
      loginTestCustomer();

      ShopifyOrder order = await buildOrderShopify();

      expect(order.customer, "gid://shopify/Customer/42");
    });

    // Shopify rejects an order that names both a customer and an email, so the
    // model drops the email once a customer is attached. Losing track of that
    // would fail every signed-in checkout.
    nyTest('the serialized payload sends a customer OR an email, never both',
        () async {
      logoutTestCustomer();
      Map<String, dynamic> guest =
          (await buildOrderShopify()).toJson()['order'];

      expect(guest['email'], "ada@example.com");
      expect(guest.containsKey('customer'), isFalse);

      loginTestCustomer();
      Map<String, dynamic> signedIn =
          (await buildOrderShopify()).toJson()['order'];

      expect(signedIn['customer'], {"id": "gid://shopify/Customer/42"});
      expect(signedIn.containsKey('email'), isFalse);
    });

    nyTest('an order with no billing email sends none', () async {
      await seedCheckout(billingAddress: customerAddress(emailAddress: null));

      expect((await buildOrderShopify()).email, isNull);
    });
  });

  // ==========================================================================
  // Shipping lines
  // ==========================================================================

  nyGroup('Shipping lines', () {
    nyTest('carry the chosen method title and price', () async {
      await seedCheckout();
      CheckoutSession.getInstance.shippingType =
          shippingType(price: "4.99", title: "Express");

      ShopifyOrder order = await buildOrderShopify();

      expect(order.shippingLines?.length, 1);
      expect(order.shippingLines?.first.price, "4.99");
      expect(order.shippingLines?.first.title, "Express");
      expect(order.shippingLines?.first.code, "");
    });

    nyTest('are empty when the store has shipping switched off', () async {
      await seedCheckout(shippingPrice: null);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.shippingLines, isEmpty);
    });
  });

  // ==========================================================================
  // Tax lines
  // ==========================================================================

  nyGroup('Tax lines', () {
    nyTest('carry the session rate and its label', () async {
      await seedCheckout(taxRate: 0.2, shippingPrice: null);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.taxLines?.length, 1);
      expect(order.taxLines?.first.title, "VAT");
      expect(order.taxLines?.first.rate, 0.2);
      expect(order.taxLines?.first.price, 10.0);
    });

    nyTest('are left off entirely when no tax is due', () async {
      await seedCheckout(taxRate: 0);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.taxLines, isEmpty);
    });
  });

  // ==========================================================================
  // What the payload deliberately does not carry
  // ==========================================================================

  nyGroup('Fields the app does not send', () {
    // The checkout has a coupon slot, but nothing puts it on the order: the
    // model's toJson never serializes discount_codes. Pinned so that wiring
    // coupons up later is a deliberate change with a failing test behind it.
    nyTest('no discount codes, even when a coupon is on the session',
        () async {
      ShopifyOrder order = await buildOrderShopify();

      expect(order.discountCodes, isNull);
      expect((order.toJson()['order'] as Map).containsKey('discount_codes'),
          isFalse);
    });

    nyTest('no note or note attributes', () async {
      Map<String, dynamic> payload =
          (await buildOrderShopify()).toJson()['order'];

      expect(payload.containsKey('note'), isFalse);
      expect(payload.containsKey('note_attributes'), isFalse);
    });

    // Shopify works the totals out itself from the lines, shipping and tax.
    // Sending our own would let the two disagree.
    nyTest('no totals - Shopify derives them', () async {
      Map<String, dynamic> payload =
          (await buildOrderShopify()).toJson()['order'];

      expect(payload.containsKey('total_price'), isFalse);
      expect(payload.containsKey('total_tax'), isFalse);
      expect(payload.containsKey('total_discounts'), isFalse);
    });

    nyTest('the whole payload is wrapped in an order envelope', () async {
      Map<String, dynamic> json = (await buildOrderShopify()).toJson();

      expect(json.keys.toList(), ["order"]);
    });
  });
}
