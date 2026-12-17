//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// The cart, lib/app/models/cart.dart.
//
// The cart is a singleton in front of one storage key, and it is the only
// thing standing between the customer's taps and the order that gets billed.
// What matters here is that it stays consistent across a save/load: the line a
// customer added is the line the order is built from, quantities move by one,
// and a cleared cart is really empty rather than merely hidden.
//
// The tax math on top of the cart is covered by checkout_tax_test.dart.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/app/models/cart.dart';
import 'package:flutter_app/app/models/cart_line_item.dart';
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
  // Reading and writing
  // ==========================================================================

  nyGroup('Cart contents', () {
    nyTest('a cart that was never saved is empty, not null', () async {
      expect(await Cart.getInstance.getCart(), isEmpty);
    });

    nyTest('a line survives a save and a re-read', () async {
      await Cart.getInstance.addToCart(cartLineItem: cartLine());

      List<CartLineItem> cart = await Cart.getInstance.getCart();

      expect(cart.length, 1);
      expect(cart.first.title, "Difference Engine");
      expect(cart.first.productId, 1);
      expect(cart.first.quantity, 2);
      expect(cart.first.price, "25.00");
    });

    // The customer tapping "add to cart" twice on the same product must not
    // produce two lines - the quantity stepper is how you buy two.
    nyTest('adding the same product twice does not duplicate the line',
        () async {
      await Cart.getInstance.addToCart(cartLineItem: cartLine());
      await Cart.getInstance.addToCart(cartLineItem: cartLine());

      expect((await Cart.getInstance.getCart()).length, 1);
    });

    nyTest('two variants of one product are two lines', () async {
      await Cart.getInstance
          .addToCart(cartLineItem: cartLine(variationId: 11));
      await Cart.getInstance
          .addToCart(cartLineItem: cartLine(variationId: 22));

      List<CartLineItem> cart = await Cart.getInstance.getCart();

      expect(cart.length, 2);
      expect(cart.map((c) => c.variationId).toList(), [11, 22]);
    });

    nyTest('the same variant twice is still one line', () async {
      await Cart.getInstance
          .addToCart(cartLineItem: cartLine(variationId: 11));
      await Cart.getInstance
          .addToCart(cartLineItem: cartLine(variationId: 11));

      expect((await Cart.getInstance.getCart()).length, 1);
    });

    nyTest('different products are separate lines', () async {
      await Cart.getInstance.addToCart(cartLineItem: cartLine(productId: 1));
      await Cart.getInstance.addToCart(
          cartLineItem: cartLine(productId: 2, title: "Punch Card"));

      expect((await Cart.getInstance.getCart()).length, 2);
    });
  });

  // ==========================================================================
  // Quantity
  // ==========================================================================

  nyGroup('Cart quantity', () {
    nyTest('increments the matching line only', () async {
      await Cart.getInstance
          .saveCartToPref(cartLineItems: [
        cartLine(productId: 1, quantity: 2),
        cartLine(productId: 2, quantity: 5)
      ]);

      await Cart.getInstance.updateQuantity(
          cartLineItem: cartLine(productId: 1), incrementQuantity: 1);

      List<CartLineItem> cart = await Cart.getInstance.getCart();

      expect(cart.firstWhere((c) => c.productId == 1).quantity, 3);
      expect(cart.firstWhere((c) => c.productId == 2).quantity, 5);
    });

    nyTest('decrements down to one', () async {
      await Cart.getInstance
          .saveCartToPref(cartLineItems: [cartLine(quantity: 2)]);

      await Cart.getInstance
          .updateQuantity(cartLineItem: cartLine(), incrementQuantity: -1);

      expect((await Cart.getInstance.getCart()).first.quantity, 1);
    });

    // A cart line at quantity zero would bill the customer for nothing and
    // send Shopify an order it cannot fulfil, so the floor is one. Removing
    // the line is a separate action.
    nyTest('will not decrement a line to zero', () async {
      await Cart.getInstance
          .saveCartToPref(cartLineItems: [cartLine(quantity: 1)]);

      await Cart.getInstance
          .updateQuantity(cartLineItem: cartLine(), incrementQuantity: -1);

      expect((await Cart.getInstance.getCart()).first.quantity, 1);
    });

    nyTest('matches on the variant as well as the product', () async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(productId: 1, variationId: 11, quantity: 1),
        cartLine(productId: 1, variationId: 22, quantity: 1)
      ]);

      await Cart.getInstance.updateQuantity(
          cartLineItem: cartLine(productId: 1, variationId: 22),
          incrementQuantity: 1);

      List<CartLineItem> cart = await Cart.getInstance.getCart();

      expect(cart.firstWhere((c) => c.variationId == 11).quantity, 1);
      expect(cart.firstWhere((c) => c.variationId == 22).quantity, 2);
    });
  });

  // ==========================================================================
  // Removing
  // ==========================================================================

  nyGroup('Removing from the cart', () {
    nyTest('removes the line at an index', () async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(productId: 1),
        cartLine(productId: 2, title: "Punch Card")
      ]);

      await Cart.getInstance.removeCartItemForIndex(index: 0);

      List<CartLineItem> cart = await Cart.getInstance.getCart();

      expect(cart.length, 1);
      expect(cart.first.productId, 2);
    });

    nyTest('clear empties the cart and its storage key', () async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [cartLine()]);

      await Cart.getInstance.clear();

      expect(await Cart.getInstance.getCart(), isEmpty);
      expect(await NyStorage.read(StorageKeysConfig.cart), isNull);
    });
  });

  // ==========================================================================
  // Totals
  // ==========================================================================

  nyGroup('Cart totals', () {
    nyTest('total is price times quantity across every line', () async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(price: "25.00", quantity: 2),
        cartLine(productId: 2, price: "10.50", quantity: 3)
      ]);

      expect(await Cart.getInstance.getTotal(), "81.50");
      expect(await Cart.getInstance.getSubtotal(), "81.50");
    });

    nyTest('an empty cart totals zero, not an empty string', () async {
      expect(await Cart.getInstance.getTotal(), "0.00");
      expect(await Cart.getInstance.getSubtotal(), "0.00");
    });

    nyTest('a missing quantity counts as one', () async {
      await Cart.getInstance.saveCartToPref(
          cartLineItems: [cartLine(price: "25.00", quantity: null)]);

      expect(await Cart.getInstance.getTotal(), "25.00");
    });

    // A price Shopify sent as "" or null must not crash the cart page.
    nyTest('an unparseable price counts as zero', () async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(price: "", quantity: 2),
        cartLine(productId: 2, price: null, quantity: 2)
      ]);

      expect(await Cart.getInstance.getTotal(), "0.00");
    });

    nyTest('formats with the store currency when asked', () async {
      await Cart.getInstance.saveCartToPref(
          cartLineItems: [cartLine(price: "25.00", quantity: 2)]);

      expect(await Cart.getInstance.getTotal(withFormat: true), r"$50.00");
      expect(await Cart.getInstance.getSubtotal(withFormat: true), r"$50.00");
    });

    nyTest('cartShortDesc lists quantity and title per line', () async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(quantity: 2, title: "Difference Engine"),
        cartLine(productId: 2, quantity: 1, title: "Punch Card")
      ]);

      expect(await Cart.getInstance.cartShortDesc(),
          "2 x | Difference Engine,1 x | Punch Card");
    });
  });

  // ==========================================================================
  // The persisted shape
  // ==========================================================================

  nyGroup('Cart persistence', () {
    // Upgrading customers already have carts on disk in this exact shape. If
    // the key or the encoding changes their cart silently empties.
    nyTest('is stored as a JSON array under CART_SESSION', () async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [cartLine()]);

      String? raw = await NyStorage.read(StorageKeysConfig.cart);

      expect(StorageKeysConfig.cart, "CART_SESSION");
      expect(raw, isNotNull);

      List<dynamic> decoded = jsonDecode(raw!);

      expect(decoded.length, 1);
      expect(decoded.first['product_id'], 1);
      expect(decoded.first['quantity'], 2);
      expect(decoded.first['price'], "25.00");
      expect(decoded.first.containsKey('app_meta'), isTrue);
      expect(decoded.first.containsKey('meta_data'), isTrue);
    });

    nyTest('reads back a cart written by an older build', () async {
      await NyStorage.save(
          StorageKeysConfig.cart,
          jsonEncode([
            {
              "title": "Difference Engine",
              "product_id": 1,
              "variation_id": 11,
              "quantity": 2,
              "price": "25.00",
              "taxable": true
            }
          ]));

      List<CartLineItem> cart = await Cart.getInstance.getCart();

      expect(cart.length, 1);
      expect(cart.first.variationId, 11);
      expect(cart.first.taxable, isTrue);
    });

    nyTest('saving an empty list clears the cart', () async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [cartLine()]);
      await Cart.getInstance.saveCartToPref(cartLineItems: []);

      expect(await Cart.getInstance.getCart(), isEmpty);
    });
  });

  // ==========================================================================
  // Tax mode resolution (the enum every money call site branches on)
  // ==========================================================================

  nyGroup('shopifyTaxMode', () {
    nyTest('a null config is unknown, not a default', () async {
      expect(shopifyTaxMode(null), ShopifyTaxMode.unknown);
    });

    nyTest('reads the store flag', () async {
      expect(shopifyTaxMode(storeConfig(taxesIncluded: false)),
          ShopifyTaxMode.added);
      expect(shopifyTaxMode(storeConfig(taxesIncluded: true)),
          ShopifyTaxMode.included);
      expect(shopifyTaxMode(storeConfig()), ShopifyTaxMode.unknown);
    });
  });
}
