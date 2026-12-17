//  ShopMax
//
//  Created by Anthony Gordon.
//  2021, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'dart:convert';

import 'package:collection/collection.dart';
import '/app/models/cart_line_item.dart';
import '/app/models/shipping_type.dart';
import 'checkout_session.dart';
import '/bootstrap/app_helper.dart';
import '/config/storage_keys.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/woosignal_app.dart';
import '/bootstrap/helpers.dart';

/// How the store's Shopify tax settings expect tax to be handled.
///
/// Shopify's `taxes_included` flag means opposite things in its two states, so
/// it is resolved once here and every call site branches on the result instead
/// of re-reading the raw flag and disagreeing about what it meant.
enum ShopifyTaxMode {
  /// `taxes_included = false`. Line prices EXCLUDE tax, so tax is added on top
  /// of what the customer is charged and `tax_lines` record the added amount.
  added,

  /// `taxes_included = true`. Line prices ALREADY contain tax, so tax is only
  /// extracted for display. The charge is unchanged and `tax_lines` record the
  /// portion already sitting inside the line prices.
  included,

  /// The store never told us which mode it uses. The app charges no tax of its
  /// own and sends no `tax_lines`, leaving tax to the store's own settings.
  unknown,
}

/// Resolves the tax mode for [shopifyApp].
ShopifyTaxMode shopifyTaxMode(WooSignalApp? shopifyApp) {
  bool? taxesIncluded = shopifyApp?.taxesIncluded;
  if (taxesIncluded == null) {
    return ShopifyTaxMode.unknown;
  }
  return taxesIncluded ? ShopifyTaxMode.included : ShopifyTaxMode.added;
}

class Cart {
  Cart._privateConstructor();
  static final Cart getInstance = Cart._privateConstructor();

  Future<List<CartLineItem>> getCart() async {
    List<CartLineItem> cartLineItems = [];
    String? currentCartArrJSON = await (NyStorage.read(StorageKeysConfig.cart));

    if (currentCartArrJSON != null) {
      cartLineItems = (jsonDecode(currentCartArrJSON) as List<dynamic>)
          .map((i) => CartLineItem.fromJson(i))
          .toList();
    }

    return cartLineItems;
  }

  Future<void> addToCart({required CartLineItem cartLineItem}) async {
    List<CartLineItem> cartLineItems = await getCart();

    if (cartLineItem.variationId != null) {
      if (cartLineItems.firstWhereOrNull((i) =>
              (i.productId == cartLineItem.productId &&
                  i.variationId == cartLineItem.variationId)) !=
          null) {
        return;
      }
    } else {
      CartLineItem? firstCartItem = cartLineItems
          .firstWhereOrNull((i) => i.productId == cartLineItem.productId);
      if (firstCartItem != null) {
        return;
      }
    }
    cartLineItems.add(cartLineItem);

    await saveCartToPref(cartLineItems: cartLineItems);
  }

  Future<String> getTotal({bool withFormat = false}) async {
    List<CartLineItem> cartLineItems = await getCart();
    double total = 0;
    for (var cartItem in cartLineItems) {
      total += (parseWcPrice(cartItem.price) * (cartItem.quantity ?? 1));
    }

    if (withFormat == true) {
      return formatDoubleCurrency(total: total);
    }
    return total.toStringAsFixed(2);
  }

  Future<String> getSubtotal({bool withFormat = false}) async {
    List<CartLineItem> cartLineItems = await getCart();
    double subtotal = 0;
    for (var cartItem in cartLineItems) {
      subtotal += (parseWcPrice(cartItem.price) * (cartItem.quantity ?? 1));
    }
    if (withFormat == true) {
      return formatDoubleCurrency(total: subtotal);
    }
    return subtotal.toStringAsFixed(2);
  }

  Future<void> updateQuantity(
      {required CartLineItem cartLineItem,
      required int incrementQuantity}) async {
    List<CartLineItem> cartLineItems = await getCart();
    List<CartLineItem> tmpCartItem = [];
    for (var cartItem in cartLineItems) {
      if (cartItem.variationId == cartLineItem.variationId &&
          cartItem.productId == cartLineItem.productId) {
        if (((cartItem.quantity ?? 1) + incrementQuantity) > 0) {
          cartItem.quantity = (cartItem.quantity! + incrementQuantity);
        }
      }
      tmpCartItem.add(cartItem);
    }
    await saveCartToPref(cartLineItems: tmpCartItem);
  }

  Future<String> cartShortDesc() async {
    List<CartLineItem> cartLineItems = await getCart();
    List<String> tmpShortItemDesc = [];
    for (var cartItem in cartLineItems) {
      tmpShortItemDesc
          .add("${cartItem.quantity.toString()} x | ${cartItem.title}");
    }
    return tmpShortItemDesc.join(",");
  }

  Future<void> removeCartItemForIndex({required int index}) async {
    List<CartLineItem> cartLineItems = await getCart();
    cartLineItems.removeAt(index);
    await saveCartToPref(cartLineItems: cartLineItems);
  }

  Future<void> clear() async {
    await NyStorage.delete(StorageKeysConfig.cart);
  }

  Future<void> saveCartToPref(
      {required List<CartLineItem?> cartLineItems}) async {
    String json = jsonEncode(cartLineItems.map((i) => i?.toJson()).toList());
    await NyStorage.save(StorageKeysConfig.cart, json);
  }

  /// Works out the tax a checkout carries.
  ///
  /// Kept pure so the money math can be checked without storage or a live
  /// store. [taxableSubtotal] is the total of the taxable cart lines,
  /// [shippingTotal] the chosen shipping price and [taxRate] the decimal rate
  /// (0.2 for 20%).
  static double calculateTax(
      {required ShopifyTaxMode mode,
      required double taxRate,
      required double taxableSubtotal,
      required double shippingTotal,
      required bool taxShipping}) {
    if (mode == ShopifyTaxMode.unknown || taxRate <= 0) {
      return 0;
    }

    // tax_shipping only decides whether the shipping line is itself taxable.
    // It never gates product tax.
    double taxableBase = taxableSubtotal + (taxShipping ? shippingTotal : 0);

    if (taxableBase <= 0) {
      return 0;
    }

    // Tax-inclusive prices already carry the tax, so it is extracted out of the
    // gross rather than added on top of it.
    double tax = mode == ShopifyTaxMode.included
        ? taxableBase - (taxableBase / (1 + taxRate))
        : taxableBase * taxRate;

    return double.parse(tax.toStringAsFixed(2));
  }

  /// The single source of truth for how much tax this checkout carries,
  /// always as a 2dp string.
  ///
  /// What callers do with it depends on [shopifyTaxMode]: in
  /// [ShopifyTaxMode.added] it is added to the charge, in
  /// [ShopifyTaxMode.included] it is only the portion already inside the line
  /// prices, and either way it is the figure the order's `tax_lines` record.
  Future<String> taxAmount() async {
    WooSignalApp? shopifyApp = AppHelper.instance.shopifyAppConfig;
    ShippingType? shippingType = CheckoutSession.getInstance.shippingType;

    double taxRate =
        CheckoutSession.getInstance.billingDetails?.taxAmount() ?? 0;

    List<CartLineItem> taxableCartLines =
        (await getCart()).where((c) => c.taxable == true).toList();

    double taxableSubtotal = taxableCartLines.fold<double>(
        0,
        (total, cartItem) =>
            total + (parseWcPrice(cartItem.price) * (cartItem.quantity ?? 0)));

    return calculateTax(
            mode: shopifyTaxMode(shopifyApp),
            taxRate: taxRate,
            taxableSubtotal: taxableSubtotal,
            shippingTotal: parseWcPrice(shippingType?.shippingMethod?.price),
            taxShipping: shopifyApp?.taxShipping == true)
        .toStringAsFixed(2);
  }
}
