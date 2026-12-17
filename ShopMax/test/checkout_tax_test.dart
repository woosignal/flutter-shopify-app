//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// Money math for the Shopify checkout.
//
// The invariant every test here defends is:
//
//   transactions[0].amount == line_items + shipping_lines + tax_lines
//
// i.e. what the customer is charged is exactly what the order tells the
// merchant they are owed. Shopify's two tax modes reach that invariant from
// opposite directions:
//
//   taxes_included = false -> line prices EXCLUDE tax, so tax is ADDED to the
//                             charge and tax_lines record the added amount.
//   taxes_included = true  -> line prices ALREADY CONTAIN tax, so the charge is
//                             unchanged and tax_lines record the portion that
//                             was already inside the prices.
//
// tax_shipping only decides whether the shipping line is itself taxable. It is
// never a master switch for product tax.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/woosignal_app.dart' as ws;
import 'package:woosignal_shopify_api/models/shopify_order.dart';
import 'package:woosignal_shopify_api/models/shopify_shipping_method.dart';

import 'package:flutter_app/app/models/billing_details.dart';
import 'package:flutter_app/app/models/cart.dart';
import 'package:flutter_app/app/models/cart_line_item.dart';
import 'package:flutter_app/app/models/checkout_session.dart';
import 'package:flutter_app/app/models/customer_address.dart';
import 'package:flutter_app/app/models/customer_country.dart';
import 'package:flutter_app/app/models/default_shipping.dart';
import 'package:flutter_app/app/models/shipping_type.dart';
import 'package:flutter_app/bootstrap/app_helper.dart';
import 'package:flutter_app/bootstrap/data/order_shopify.dart';

/// Rebuilds the app config, checkout session and cart from scratch. All three
/// are singletons, so every test has to reset them itself.
Future<void> setUpCheckout(
    {bool? taxesIncluded,
    bool? taxShipping,
    double? taxRate = 0.2,
    String? shippingPrice = "10.00",
    String? billingPhone = "+447700900123",
    List<CartLineItem>? cartLineItems}) async {
  FlutterSecureStorage.setMockInitialValues({});
  Backpack.instance.save("nylo", Nylo()..authStorageKey = "user");

  ws.WooSignalApp shopifyApp = ws.WooSignalApp(
      appDebug: 1, currencyMeta: ws.CurrencyMeta(code: "usd", symbol: r"$"));
  shopifyApp.taxesIncluded = taxesIncluded;
  shopifyApp.taxShipping = taxShipping;
  AppHelper.instance.shopifyAppConfig = shopifyApp;

  CustomerAddress address = CustomerAddress(
      firstName: "Ada",
      lastName: "Lovelace",
      addressLine: "1 Analytical Way",
      city: "London",
      postalCode: "E1 6AN",
      emailAddress: "ada@example.com",
      phoneNumber: billingPhone,
      customerCountry: CustomerCountry(
          countryCode: "GB",
          name: "United Kingdom",
          state: DefaultShippingState(code: "ENG", name: "England")));

  CheckoutSession checkoutSession = CheckoutSession.getInstance;
  checkoutSession.clear();
  checkoutSession.initSession();
  checkoutSession.tax = taxRate;
  checkoutSession.taxName = "VAT";
  checkoutSession.billingDetails = BillingDetails();
  checkoutSession.billingDetails?.billingAddress = address;
  checkoutSession.billingDetails?.shippingAddress = address;
  checkoutSession.shippingType = shippingPrice == null
      ? null
      : ShippingType(
          shippingMethod: ShippingMethod(
              code: "standard", price: shippingPrice, title: "Standard"));

  await Cart.getInstance.clear();
  await Cart.getInstance.saveCartToPref(
      cartLineItems: cartLineItems ??
          [
            CartLineItem(
                title: "Difference Engine",
                productId: 1,
                quantity: 2,
                price: "25.00",
                taxable: true)
          ]);
}

/// The total the order itself declares: line items + shipping + tax lines.
///
/// Shopify derives an order's total the same way, so this is what the merchant
/// is told they are owed.
double orderDeclaredTotal(ShopifyOrder order) {
  double lineItems = (order.lineItems ?? []).fold<double>(
      0,
      (total, lineItem) =>
          total +
          ((double.tryParse(lineItem.price ?? "0") ?? 0) *
              (lineItem.quantity ?? 0)));

  double shipping = (order.shippingLines ?? []).fold<double>(
      0,
      (total, shippingLine) =>
          total + (double.tryParse(shippingLine.price ?? "0") ?? 0));

  double tax = (order.taxLines ?? [])
      .fold<double>(0, (total, taxLine) => total + (taxLine.price ?? 0));

  // Tax-inclusive prices already carry their tax inside line_items, so adding
  // tax_lines on top would double count it.
  if (order.taxesIncluded == true) {
    tax = 0;
  }

  return double.parse((lineItems + shipping + tax).toStringAsFixed(2));
}

/// The amount actually taken from the customer.
double orderChargedAmount(ShopifyOrder order) =>
    double.tryParse(order.transactions?.first.amount ?? "0") ?? 0;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // --------------------------------------------------------------------------
  // The invariant, across the full cross product of store tax settings.
  // --------------------------------------------------------------------------
  group('the amount charged equals line_items + shipping + tax_lines', () {
    test('taxes_included=false, tax_shipping=false, with shipping', () async {
      await setUpCheckout(taxesIncluded: false, taxShipping: false);

      ShopifyOrder order = await buildOrderShopify();

      // 50.00 goods * 20% = 10.00 tax. Shipping is not taxed.
      expect(await Cart.getInstance.taxAmount(), "10.00");
      expect(orderChargedAmount(order), 70.00);
      expect(orderDeclaredTotal(order), 70.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('taxes_included=false, tax_shipping=true, with shipping', () async {
      await setUpCheckout(taxesIncluded: false, taxShipping: true);

      ShopifyOrder order = await buildOrderShopify();

      // (50.00 goods + 10.00 shipping) * 20% = 12.00 tax.
      expect(await Cart.getInstance.taxAmount(), "12.00");
      expect(orderChargedAmount(order), 72.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('taxes_included=true, tax_shipping=false, with shipping', () async {
      await setUpCheckout(taxesIncluded: true, taxShipping: false);

      ShopifyOrder order = await buildOrderShopify();

      // 50.00 gross at 20% already contains 8.33 of tax. Nothing is added.
      expect(await Cart.getInstance.taxAmount(), "8.33");
      expect(orderChargedAmount(order), 60.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('taxes_included=true, tax_shipping=true, with shipping', () async {
      await setUpCheckout(taxesIncluded: true, taxShipping: true);

      ShopifyOrder order = await buildOrderShopify();

      // 60.00 gross at 20% already contains 10.00 of tax. Nothing is added.
      expect(await Cart.getInstance.taxAmount(), "10.00");
      expect(orderChargedAmount(order), 60.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('taxes_included=false, tax_shipping=false, without shipping',
        () async {
      await setUpCheckout(
          taxesIncluded: false, taxShipping: false, shippingPrice: null);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.shippingLines, isEmpty);
      expect(await Cart.getInstance.taxAmount(), "10.00");
      expect(orderChargedAmount(order), 60.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('taxes_included=false, tax_shipping=true, without shipping', () async {
      await setUpCheckout(
          taxesIncluded: false, taxShipping: true, shippingPrice: null);

      ShopifyOrder order = await buildOrderShopify();

      // No shipping line means there is no shipping to tax.
      expect(await Cart.getInstance.taxAmount(), "10.00");
      expect(orderChargedAmount(order), 60.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('taxes_included=true, tax_shipping=false, without shipping', () async {
      await setUpCheckout(
          taxesIncluded: true, taxShipping: false, shippingPrice: null);

      ShopifyOrder order = await buildOrderShopify();

      expect(await Cart.getInstance.taxAmount(), "8.33");
      expect(orderChargedAmount(order), 50.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('taxes_included=true, tax_shipping=true, without shipping', () async {
      await setUpCheckout(
          taxesIncluded: true, taxShipping: true, shippingPrice: null);

      ShopifyOrder order = await buildOrderShopify();

      expect(await Cart.getInstance.taxAmount(), "8.33");
      expect(orderChargedAmount(order), 50.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('unknown tax mode charges no tax and records none', () async {
      await setUpCheckout(taxesIncluded: null, taxShipping: null);

      ShopifyOrder order = await buildOrderShopify();

      expect(await Cart.getInstance.taxAmount(), "0.00");
      expect(order.taxLines, isEmpty);
      expect(orderChargedAmount(order), 60.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('a zero tax rate charges no tax and records none', () async {
      await setUpCheckout(
          taxesIncluded: false, taxShipping: true, taxRate: null);

      ShopifyOrder order = await buildOrderShopify();

      expect(await Cart.getInstance.taxAmount(), "0.00");
      expect(order.taxLines, isEmpty);
      expect(orderChargedAmount(order), 60.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('non-taxable cart lines are left out of the taxable base', () async {
      await setUpCheckout(taxesIncluded: false, taxShipping: false,
          cartLineItems: [
            CartLineItem(
                title: "Taxable",
                productId: 1,
                quantity: 1,
                price: "25.00",
                taxable: true),
            CartLineItem(
                title: "Exempt",
                productId: 2,
                quantity: 1,
                price: "25.00",
                taxable: false)
          ]);

      ShopifyOrder order = await buildOrderShopify();

      // Only the 25.00 taxable line is taxed.
      expect(await Cart.getInstance.taxAmount(), "5.00");
      expect(orderChargedAmount(order), 65.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });

    test('a fully exempt cart carries no tax at all', () async {
      await setUpCheckout(taxesIncluded: false, taxShipping: false,
          cartLineItems: [
            CartLineItem(
                title: "Exempt",
                productId: 1,
                quantity: 2,
                price: "25.00",
                taxable: false)
          ]);

      ShopifyOrder order = await buildOrderShopify();

      expect(await Cart.getInstance.taxAmount(), "0.00");
      expect(order.taxLines, isEmpty);
      expect(orderChargedAmount(order), 60.00);
      expect(orderChargedAmount(order), orderDeclaredTotal(order));
    });
  });

  // --------------------------------------------------------------------------
  // The order has to declare the same tax mode the arithmetic used, or Shopify
  // reads the line prices the other way round and derives a different total.
  // --------------------------------------------------------------------------
  group('the order declares the tax mode its arithmetic used', () {
    test('taxes_included=false is sent as taxes_included false', () async {
      await setUpCheckout(taxesIncluded: false, taxShipping: false);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.taxesIncluded, false);
      expect(order.taxLines?.first.price, 10.00);
      expect(order.taxLines?.first.rate, 0.2);
      expect(order.taxLines?.first.title, "VAT");
    });

    test('taxes_included=true is sent as taxes_included true', () async {
      await setUpCheckout(taxesIncluded: true, taxShipping: false);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.taxesIncluded, true);
      expect(order.taxLines?.first.price, 8.33);
    });

    test('an unknown tax mode makes no claim about the line prices', () async {
      await setUpCheckout(taxesIncluded: null, taxShipping: null);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.taxesIncluded, isNull);
      expect(order.taxLines, isEmpty);
    });
  });

  // --------------------------------------------------------------------------
  // The three call sites that used to disagree now read the same figure.
  // --------------------------------------------------------------------------
  group('every call site agrees on one tax figure', () {
    test('total() adds the tax that tax_lines record, when prices exclude tax',
        () async {
      await setUpCheckout(taxesIncluded: false, taxShipping: false);

      String tax = await Cart.getInstance.taxAmount();
      String cartTotal = await Cart.getInstance.getTotal();
      String total = await CheckoutSession.getInstance.total();

      expect(double.parse(total),
          double.parse(cartTotal) + double.parse(tax) + 10.00);
    });

    test('total() leaves the charge alone when prices already include tax',
        () async {
      await setUpCheckout(taxesIncluded: true, taxShipping: false);

      String tax = await Cart.getInstance.taxAmount();
      String total = await CheckoutSession.getInstance.total();

      // Tax is a real, non-zero figure, but it is already inside the prices.
      expect(double.parse(tax), greaterThan(0));
      expect(total, "60.00");
    });

    test('total() matches what the transaction charges', () async {
      for (bool? taxesIncluded in [true, false, null]) {
        for (bool? taxShipping in [true, false, null]) {
          await setUpCheckout(
              taxesIncluded: taxesIncluded, taxShipping: taxShipping);

          ShopifyOrder order = await buildOrderShopify();
          String total = await CheckoutSession.getInstance.total();

          expect(orderChargedAmount(order), double.parse(total),
              reason: "taxes_included=$taxesIncluded "
                  "tax_shipping=$taxShipping");
          expect(orderChargedAmount(order), orderDeclaredTotal(order),
              reason: "taxes_included=$taxesIncluded "
                  "tax_shipping=$taxShipping");
        }
      }
    });
  });

  // --------------------------------------------------------------------------
  // calculateTax() on its own, without storage or a live store.
  // --------------------------------------------------------------------------
  group('calculateTax', () {
    test('adds tax on top when prices exclude it', () {
      expect(
          Cart.calculateTax(
              mode: ShopifyTaxMode.added,
              taxRate: 0.2,
              taxableSubtotal: 100,
              shippingTotal: 10,
              taxShipping: false),
          20.00);
    });

    test('extracts tax from within when prices include it', () {
      // 120.00 gross at 20% breaks down as 100.00 net + 20.00 tax.
      expect(
          Cart.calculateTax(
              mode: ShopifyTaxMode.included,
              taxRate: 0.2,
              taxableSubtotal: 120,
              shippingTotal: 10,
              taxShipping: false),
          20.00);
    });

    test('taxes shipping only when tax_shipping is on', () {
      expect(
          Cart.calculateTax(
              mode: ShopifyTaxMode.added,
              taxRate: 0.2,
              taxableSubtotal: 100,
              shippingTotal: 10,
              taxShipping: true),
          22.00);
    });

    test('tax_shipping is not a master switch for product tax', () {
      // Product tax still applies with tax_shipping off - this is the gate that
      // used to make checkout_session.total() skip tax entirely.
      expect(
          Cart.calculateTax(
              mode: ShopifyTaxMode.added,
              taxRate: 0.2,
              taxableSubtotal: 100,
              shippingTotal: 0,
              taxShipping: false),
          20.00);
    });

    test('charges nothing when the store never told us the mode', () {
      expect(
          Cart.calculateTax(
              mode: ShopifyTaxMode.unknown,
              taxRate: 0.2,
              taxableSubtotal: 100,
              shippingTotal: 10,
              taxShipping: true),
          0);
    });

    test('charges nothing at a zero or negative rate', () {
      expect(
          Cart.calculateTax(
              mode: ShopifyTaxMode.added,
              taxRate: 0,
              taxableSubtotal: 100,
              shippingTotal: 10,
              taxShipping: true),
          0);
      expect(
          Cart.calculateTax(
              mode: ShopifyTaxMode.added,
              taxRate: -0.2,
              taxableSubtotal: 100,
              shippingTotal: 10,
              taxShipping: true),
          0);
    });

    test('charges nothing on an empty taxable base', () {
      expect(
          Cart.calculateTax(
              mode: ShopifyTaxMode.added,
              taxRate: 0.2,
              taxableSubtotal: 0,
              shippingTotal: 10,
              taxShipping: false),
          0);
    });

    test('rounds to 2dp', () {
      // 33.33 * 7.5% = 2.49975
      expect(
          Cart.calculateTax(
              mode: ShopifyTaxMode.added,
              taxRate: 0.075,
              taxableSubtotal: 33.33,
              shippingTotal: 0,
              taxShipping: false),
          2.50);
    });
  });

  group('shopifyTaxMode', () {
    test('reads taxes_included false as tax added on top', () {
      ws.WooSignalApp app = ws.WooSignalApp();
      app.taxesIncluded = false;
      expect(shopifyTaxMode(app), ShopifyTaxMode.added);
    });

    test('reads taxes_included true as tax already inside the prices', () {
      ws.WooSignalApp app = ws.WooSignalApp();
      app.taxesIncluded = true;
      expect(shopifyTaxMode(app), ShopifyTaxMode.included);
    });

    test('reads an absent taxes_included as unknown', () {
      expect(shopifyTaxMode(ws.WooSignalApp()), ShopifyTaxMode.unknown);
      expect(shopifyTaxMode(null), ShopifyTaxMode.unknown);
    });
  });

  // --------------------------------------------------------------------------
  // Fix 2 - the collected phone number reaches the order.
  // --------------------------------------------------------------------------
  group('customer phone', () {
    test('is sent on both the billing and shipping address', () async {
      await setUpCheckout(taxesIncluded: false, taxShipping: false);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.billingAddress?.phone, "+447700900123");
      expect(order.shippingAddress?.phone, "+447700900123");
    });

    test('falls back to the billing number for a separate shipping address',
        () async {
      await setUpCheckout(taxesIncluded: false, taxShipping: false);
      CheckoutSession.getInstance.billingDetails?.shippingAddress =
          CustomerAddress(
              firstName: "Charles",
              lastName: "Babbage",
              addressLine: "2 Engine Row",
              city: "London",
              postalCode: "E1 6AN",
              emailAddress: "charles@example.com",
              customerCountry: CustomerCountry(
                  countryCode: "GB",
                  name: "United Kingdom",
                  state: DefaultShippingState(code: "ENG", name: "England")));

      ShopifyOrder order = await buildOrderShopify();

      expect(order.shippingAddress?.phone, "+447700900123");
    });

    test('is null, not an empty string, when none was given', () async {
      await setUpCheckout(
          taxesIncluded: false, taxShipping: false, billingPhone: "");

      ShopifyOrder order = await buildOrderShopify();

      expect(order.billingAddress?.phone, isNull);
      expect(order.shippingAddress?.phone, isNull);
    });

    test('is null when only whitespace was typed', () async {
      await setUpCheckout(
          taxesIncluded: false, taxShipping: false, billingPhone: "   ");

      ShopifyOrder order = await buildOrderShopify();

      expect(order.billingAddress?.phone, isNull);
    });
  });

  // --------------------------------------------------------------------------
  // Regression guard for the address handling ShopMax already gets right.
  // --------------------------------------------------------------------------
  group('addresses still send both names and codes', () {
    test('billing and shipping carry country and province, name and code',
        () async {
      await setUpCheckout(taxesIncluded: false, taxShipping: false);

      ShopifyOrder order = await buildOrderShopify();

      expect(order.billingAddress?.country, "United Kingdom");
      expect(order.billingAddress?.countryCode, "GB");
      expect(order.billingAddress?.province, "England");
      expect(order.billingAddress?.provinceCode, "ENG");

      expect(order.shippingAddress?.country, "United Kingdom");
      expect(order.shippingAddress?.countryCode, "GB");
      expect(order.shippingAddress?.province, "England");
      expect(order.shippingAddress?.provinceCode, "ENG");
    });
  });
}
