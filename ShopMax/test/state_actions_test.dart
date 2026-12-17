//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// The state actions, locks and loaders the pages are driven by.
//
// Three separate mechanisms, all invisible until they break:
//
//   * `stateActions` - one widget telling another to refresh, over the event
//     bus. The cart's +/- buttons, the cart badge and the payment loader all
//     work this way, so a broken action looks like a button that does nothing.
//   * `lockRelease` - a one-shot lock so a slow request cannot be submitted
//     twice. The migration left three of these with no matching release
//     (review finding R-2), which meant the spinner never showed and the
//     button could be double-tapped for the whole request.
//   * toast ids - `showToastNotification` defaults to id 'success', which
//     renders a green tick. An error shown with the default id tells the
//     customer their failure succeeded (review finding R-10).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/app/models/cart.dart';
import 'package:flutter_app/app/models/cart_line_item.dart';
import 'package:flutter_app/app/models/checkout_session.dart';
import 'package:flutter_app/bootstrap/enums/wishlist_action_enums.dart';
import 'package:flutter_app/bootstrap/helpers.dart';
import 'package:flutter_app/resources/pages/account_landing_page.dart';
import 'package:flutter_app/resources/pages/account_profile_update_page.dart';
import 'package:flutter_app/resources/pages/cart_page.dart';
import 'package:flutter_app/resources/pages/checkout_confirmation_page.dart';
import 'package:flutter_app/resources/pages/forgot_password_page.dart';
import 'package:flutter_app/resources/pages/notifications_page.dart';
import 'package:flutter_app/resources/pages/product_detail_page.dart';
import 'package:flutter_app/resources/widgets/buttons/partials/primary_button_widget.dart';
import 'package:flutter_app/resources/widgets/cart_quantity_widget.dart';
import 'package:flutter_app/resources/widgets/product_quantity_widget.dart';
import 'package:flutter_app/resources/widgets/text_row_widget.dart';
import 'package:flutter_app/resources/widgets/woosignal_ui.dart';

import 'support/fixtures.dart';
import 'test_app.dart';

/// The icons ToastNotificationConfig maps each style id to. Asserting on the
/// icon is asserting on the id, without needing the framework to expose it.
const IconData successIcon = Icons.check;
const IconData warningIcon = Icons.error_outline;
const IconData infoIcon = Icons.info;
const IconData dangerIcon = Icons.warning;

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
  });

  nySetUp(() async {
    await mockShopifyApi(pageApiHandler());
    await resetAppState();
  });

  Future<void> render(WidgetTester tester, Widget page) async {
    await tester.pumpNyWidgetAndWaitForInit(page,
        timeout: const Duration(seconds: 3), useSimpleTheme: true);
    await tester.pumpAndSettleGracefully(
        timeout: const Duration(seconds: 3));
  }

  /// Pumps frames one at a time, which is what a toast needs: it animates in
  /// and then sits on a five-second timer, so pumpAndSettle never settles.
  Future<void> settle(WidgetTester tester, {int frames = 8}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Runs the toast's auto-dismiss timer out, so the test does not end with a
  /// pending timer.
  Future<void> clearToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// The count a [CartQuantity] badge is showing.
  String? cartBadge(WidgetTester tester) => tester
      .widget<Text>(find.descendant(
          of: find.byType(CartQuantity), matching: find.byType(Text)))
      .data;

  // ==========================================================================
  // CartPage state actions
  // ==========================================================================

  nyGroup('Cart page actions', () {
    // The quantity steppers live in CartItemContainer, which does not own the
    // cart - it sends the tap to the page as a state action.
    nyWidgetTest('increment_quantity adds one to the line', (tester) async {
      CartLineItem line = cartLine(quantity: 2);
      await Cart.getInstance.saveCartToPref(cartLineItems: [line]);

      await render(tester, CartPage());
      fireStateAction(CartPage.path.stateName(), "increment_quantity",
          data: line);
      await tester.pumpAndSettleGracefully();

      expect((await Cart.getInstance.getCart()).first.quantity, 3);
    });

    nyWidgetTest('decrement_quantity takes one off', (tester) async {
      CartLineItem line = cartLine(quantity: 2);
      await Cart.getInstance.saveCartToPref(cartLineItems: [line]);

      await render(tester, CartPage());
      fireStateAction(CartPage.path.stateName(), "decrement_quantity",
          data: line);
      await tester.pumpAndSettleGracefully();

      expect((await Cart.getInstance.getCart()).first.quantity, 1);
    });

    nyWidgetTest('decrement_quantity stops at one', (tester) async {
      CartLineItem line = cartLine(quantity: 1);
      await Cart.getInstance.saveCartToPref(cartLineItems: [line]);

      await render(tester, CartPage());
      fireStateAction(CartPage.path.stateName(), "decrement_quantity",
          data: line);
      await tester.pumpAndSettleGracefully();

      expect((await Cart.getInstance.getCart()).first.quantity, 1);
    });

    // Deny-policy lines cannot be oversold, so the stepper refuses and says
    // why - with a warning toast, not a success one.
    nyWidgetTest('increment_quantity refuses to pass the stock count',
        (tester) async {
      CartLineItem line = cartLine(
          quantity: 5,
          inventoryPolicy: "deny",
          inventoryManagement: "shopify",
          inventoryQuantity: 5);
      await Cart.getInstance.saveCartToPref(cartLineItems: [line]);

      await render(tester, CartPage());
      fireStateAction(CartPage.path.stateName(), "increment_quantity",
          data: line);
      await settle(tester);

      expectTextVisible("Maximum stock reached");
      expect(find.byIcon(warningIcon), findsOneWidget);
      expect(find.byIcon(successIcon), findsNothing);
      expect((await Cart.getInstance.getCart()).first.quantity, 5);

      await clearToasts(tester);
    });

    nyWidgetTest('remove_item drops the line and says so', (tester) async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(productId: 1),
        cartLine(productId: 2, title: "Punch Card")
      ]);

      await render(tester, CartPage());
      fireStateAction(CartPage.path.stateName(), "remove_item", data: 0);
      await settle(tester);

      expect((await Cart.getInstance.getCart()).length, 1);
      expectTextVisible("Item removed");
      expect(find.byIcon(warningIcon), findsOneWidget);

      await clearToasts(tester);
    });

    nyWidgetTest('reload_cart re-reads the cart', (tester) async {
      await render(tester, CartPage());
      expectTextVisible("Empty Basket");

      await Cart.getInstance
          .saveCartToPref(cartLineItems: [cartLine(title: "Punch Card")]);
      fireStateAction(CartPage.path.stateName(), "reload_cart");
      await tester.pumpAndSettleGracefully();

      expectTextVisible("Punch Card");
      expectTextNotVisible("Empty Basket");
    });

    // Clearing the cart is the one action on this page that really did
    // succeed, so it is the one that gets the green tick.
    nyWidgetTest('clearing the cart is the only success toast here',
        (tester) async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [cartLine()]);

      await render(tester, CartPage());
      await tester.tap(find.text("Clear Cart"));
      await settle(tester);

      expectTextVisible("Cart cleared");
      expect(find.byIcon(successIcon), findsOneWidget);
      expect(await Cart.getInstance.getCart(), isEmpty);

      await clearToasts(tester);
    });

    // The total is read once and re-read by each action that changes the
    // cart. Read in view() it was fetched again on every rebuild, blanking the
    // row each time the page redrew - so now every action has to ask for it.
    // The line itself shows a price too, hence looking inside the total row.
    nyWidgetTest('the total follows the quantity steppers', (tester) async {
      CartLineItem line = cartLine(price: "25.00", quantity: 2);
      await Cart.getInstance.saveCartToPref(cartLineItems: [line]);

      await render(tester, CartPage());
      expect(find.widgetWithText(TextRowWidget, r"$50.00"), findsOneWidget);

      fireStateAction(CartPage.path.stateName(), "increment_quantity",
          data: line);
      await tester.pumpAndSettleGracefully();
      expect(find.widgetWithText(TextRowWidget, r"$75.00"), findsOneWidget);

      fireStateAction(CartPage.path.stateName(), "decrement_quantity",
          data: line);
      await tester.pumpAndSettleGracefully();
      expect(find.widgetWithText(TextRowWidget, r"$50.00"), findsOneWidget);
    });

    nyWidgetTest('the total follows a removed line', (tester) async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(productId: 1, price: "25.00", quantity: 1),
        cartLine(productId: 2, price: "10.00", quantity: 1)
      ]);

      await render(tester, CartPage());
      expect(find.widgetWithText(TextRowWidget, r"$35.00"), findsOneWidget);

      fireStateAction(CartPage.path.stateName(), "remove_item", data: 0);
      await settle(tester);
      expect(find.widgetWithText(TextRowWidget, r"$10.00"), findsOneWidget);

      await clearToasts(tester);
    });

    nyWidgetTest('the total follows a cleared cart', (tester) async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [cartLine()]);

      await render(tester, CartPage());
      expect(find.widgetWithText(TextRowWidget, r"$50.00"), findsOneWidget);

      await tester.tap(find.text("Clear Cart"));
      await settle(tester);
      expect(find.widgetWithText(TextRowWidget, r"$0.00"), findsOneWidget);

      await clearToasts(tester);
    });

    nyWidgetTest('the total follows reload_cart', (tester) async {
      await render(tester, CartPage());
      expect(find.widgetWithText(TextRowWidget, r"$0.00"), findsOneWidget);

      await Cart.getInstance.saveCartToPref(cartLineItems: [cartLine()]);
      fireStateAction(CartPage.path.stateName(), "reload_cart");
      await tester.pumpAndSettleGracefully();

      expect(find.widgetWithText(TextRowWidget, r"$50.00"), findsOneWidget);
    });

    // The cart badge lives in the app bars of the pages behind this one, and
    // they are not rebuilt when the customer goes back to them. Here the badge
    // sits beside the cart page, where nothing but the cart page's own
    // "refresh" can reach it.
    nyWidgetTest('a badge on another page follows the changes made here',
        (tester) async {
      CartLineItem line = cartLine(quantity: 2);
      await Cart.getInstance.saveCartToPref(cartLineItems: [line]);

      await render(tester,
          Column(children: [CartQuantity(), Expanded(child: CartPage())]));
      expect(cartBadge(tester), "2");

      fireStateAction(CartPage.path.stateName(), "increment_quantity",
          data: line);
      await tester.pumpAndSettleGracefully();
      expect(cartBadge(tester), "3");

      await tester.tap(find.text("Clear Cart"));
      await settle(tester);
      expect(cartBadge(tester), "0");

      await clearToasts(tester);
    });

    // Opening the cart runs a stock check that can drop lines. The check is
    // held until the badge has drawn the old count, so the test cannot pass
    // on a badge that simply read the cart late.
    nyWidgetTest('a badge on another page follows the stock check',
        (tester) async {
      Completer<void> releaseStockCheck = Completer<void>();
      await mockShopifyApi((path, data) async {
        if (path.contains('cart-check')) {
          await releaseStockCheck.future;
          return cartCheckPayload([cartLine(productId: 1, quantity: 2)]);
        }
        return await pageApiHandler()(path, data);
      });
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(productId: 1, quantity: 2),
        cartLine(productId: 2, quantity: 3)
      ]);

      await tester.pumpNyWidget(
          Column(children: [CartQuantity(), Expanded(child: CartPage())]),
          useSimpleTheme: true);
      await settle(tester);
      expect(cartBadge(tester), "5");

      releaseStockCheck.complete();
      await tester.pumpAndSettleGracefully();
      expect(cartBadge(tester), "2");
    });
  });

  // ==========================================================================
  // CartPage checkout lock
  // ==========================================================================

  nyGroup('Cart page checkout lock', () {
    nyWidgetTest('an empty cart is refused with a warning, not a tick',
        (tester) async {
      await render(tester, CartPage());

      await tester.tap(find.text("PROCEED TO CHECKOUT"));
      await settle(tester);

      expectTextVisible("You need items in your cart to checkout");
      expect(find.byIcon(warningIcon), findsOneWidget);
      expect(find.byIcon(successIcon), findsNothing);

      await clearToasts(tester);
    });

    nyWidgetTest('a cart with an out-of-stock line is refused', (tester) async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(
            inventoryManagement: "shopify",
            inventoryPolicy: "deny",
            inventoryQuantity: 0)
      ]);

      await render(tester, CartPage());
      await tester.tap(find.text("PROCEED TO CHECKOUT"));
      await settle(tester);

      expectTextVisible("There is an item out of stock");
      expect(find.byIcon(warningIcon), findsOneWidget);

      await clearToasts(tester);
    });

    // The lock is what stops a second tap starting a second checkout. It has
    // to be released again afterwards, or the button stays dead.
    nyWidgetTest('the checkout lock is released again', (tester) async {
      await render(tester, CartPage());

      expectNotLocked(tester, find.byType(CartPage), 'checkout');

      await tester.tap(find.text("PROCEED TO CHECKOUT"));
      await settle(tester);

      expectNotLocked(tester, find.byType(CartPage), 'checkout');

      await clearToasts(tester);
    });
  });

  // ==========================================================================
  // Checkout confirmation: the payment loader
  // ==========================================================================

  nyGroup('Checkout confirmation loader', () {
    // The gateways drive this full-screen loader from outside the page, with
    // stateAction("reload", data: true/false). A page that ignored it would
    // leave the customer looking at a live checkout during a payment.
    nyWidgetTest('the reload action shows and hides the payment loader',
        (tester) async {
      await seedCheckout();

      await render(tester, CheckoutConfirmationPage());
      expectNotLoadingNamed(tester, find.byType(CheckoutConfirmationPage),
          'payment_processing');

      fireStateAction(
          CheckoutConfirmationPage.path.stateName(), "reload", data: true);
      await tester.pumpAndSettleGracefully();

      expectLoadingNamed(tester, find.byType(CheckoutConfirmationPage),
          'payment_processing');
      expectTextVisible("One moment...");

      fireStateAction(
          CheckoutConfirmationPage.path.stateName(), "reload", data: false);
      await tester.pumpAndSettleGracefully();

      expectNotLoadingNamed(tester, find.byType(CheckoutConfirmationPage),
          'payment_processing');
      expectTextNotVisible("One moment...");
    });

    // The checkout rows push their changes back with a plain "refresh".
    nyWidgetTest('the refresh action redraws the summary', (tester) async {
      await seedCheckout(shippingPrice: null);

      await render(tester, CheckoutConfirmationPage());
      expect(find.text("Select shipping"), findsWidgets);

      CheckoutSession.getInstance.shippingType =
          shippingType(price: "4.99", title: "Express");
      fireStateAction(CheckoutConfirmationPage.path.stateName(), "refresh");
      await tester.pumpAndSettleGracefully();

      expectTextVisible("Express");
    });

    // The page holds the summary amounts and re-reads them on "refresh", not
    // on every build, so the new shipping price has to reach the total.
    nyWidgetTest('the refresh action re-reads the order total', (tester) async {
      // Tall enough that the total, at the bottom of the list, is built.
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await seedCheckout(shippingPrice: null);

      await render(tester, CheckoutConfirmationPage());
      expect(find.widgetWithText(ShopifyCheckoutTotal, r"$50.00"),
          findsOneWidget);

      CheckoutSession.getInstance.shippingType = shippingType(price: "4.99");
      fireStateAction(CheckoutConfirmationPage.path.stateName(), "refresh");
      await tester.pumpAndSettleGracefully();

      expect(find.widgetWithText(ShopifyCheckoutTotal, r"$54.99"),
          findsOneWidget);
    });
  });

  // ==========================================================================
  // Checkout confirmation: the payment lock and its guards
  // ==========================================================================

  nyGroup('Checkout confirmation guards', () {
    // The pay button is the last thing in a long ListView, so it is only
    // built on a tall enough surface.
    Future<void> openCheckout(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await render(tester, CheckoutConfirmationPage());
    }

    Future<void> tapCheckout(WidgetTester tester) async {
      await tester.tap(find.text("CHECKOUT"));
      await settle(tester);
    }

    nyWidgetTest('refuses an incomplete address with a warning',
        (tester) async {
      await seedCheckout(
          billingAddress: customerAddress(postalCode: ""),
          shippingAddress: customerAddress(postalCode: ""));

      await openCheckout(tester);
      await tapCheckout(tester);

      expectTextVisible("Your billing/shipping details are incomplete");
      expect(find.byIcon(warningIcon), findsOneWidget);
      expect(find.byIcon(successIcon), findsNothing);

      await clearToasts(tester);
    });

    nyWidgetTest('refuses a checkout with no shipping method', (tester) async {
      await seedCheckout(shippingPrice: null);

      await openCheckout(tester);
      await tapCheckout(tester);

      expectTextVisible("Please select a shipping method to proceed");
      expect(find.byIcon(warningIcon), findsOneWidget);

      await clearToasts(tester);
    });

    nyWidgetTest('refuses a checkout with no payment method', (tester) async {
      useStoreConfig(storeConfig());
      await seedCheckout();
      CheckoutSession.getInstance.paymentType = null;

      await openCheckout(tester);
      await tapCheckout(tester);

      expectTextVisible("Please select a payment method to proceed");
      expect(find.byIcon(warningIcon), findsOneWidget);

      await clearToasts(tester);
    });

    nyWidgetTest('the payment lock is released after a refusal',
        (tester) async {
      await seedCheckout(shippingPrice: null);

      await openCheckout(tester);
      expectNotLocked(tester, find.byType(CheckoutConfirmationPage), 'payment');

      await tapCheckout(tester);

      expectNotLocked(tester, find.byType(CheckoutConfirmationPage), 'payment');
      expectTextVisible("CHECKOUT");
      expectTextNotVisible("PROCESSING...");

      await clearToasts(tester);
    });
  });

  // ==========================================================================
  // lockRelease — the R-2 fixes
  // ==========================================================================

  nyGroup('One-shot locks', () {
    /// Holds the next Shopify request open until [gate] completes, so a test
    /// can look at the page while the request is still in flight.
    ///
    /// The gated response deliberately fails: on success both of these pages
    /// pop themselves, and a page that is gone cannot be asked whether it
    /// released its lock. The failure path leaves it on screen - and shows the
    /// error toast, which is the other half of what is checked here.
    Future<void> gateTheApi(Completer<void> gate, String pathFragment) async =>
        await mockShopifyApi((path, data) async {
          if (path.contains(pathFragment)) {
            await gate.future;
            return {"status": 500};
          }
          return await pageApiHandler()(path, data);
        });

    // R-2: the lock used to wrap `check(...)`, which calls onSuccess without
    // awaiting it - so it released before the request had even started, the
    // spinner never appeared and the button could be tapped again.
    nyWidgetTest('forgot password holds its lock for the whole request',
        (tester) async {
      loginTestCustomer();
      Completer<void> gate = Completer<void>();
      await gateTheApi(gate, 'send-reset-email');

      await render(tester, ForgotPasswordPage());
      await tester.enterText(
          find.byType(TextField).first, "ada@example.com");
      await tester.tap(find.text("Send Reset Email"));
      await tester.pump();

      expectLocked(
          tester, find.byType(ForgotPasswordPage), 'send_reset_email');

      gate.complete();
      await settle(tester);

      expectNotLocked(
          tester, find.byType(ForgotPasswordPage), 'send_reset_email');
      expectTextVisible("Failed to send reset email");
      expect(find.byIcon(dangerIcon), findsOneWidget);
      expect(find.byIcon(successIcon), findsNothing);

      await clearToasts(tester);
    });

    nyWidgetTest('an invalid email never takes the lock at all',
        (tester) async {
      await render(tester, ForgotPasswordPage());

      await tester.enterText(find.byType(TextField).first, "not-an-email");
      await tester.tap(find.text("Send Reset Email"));
      await settle(tester);

      expectNotLocked(
          tester, find.byType(ForgotPasswordPage), 'send_reset_email');
      expectTextVisible("Invalid email address");
      expect(find.byIcon(dangerIcon), findsOneWidget);

      await clearToasts(tester);
    });

    nyWidgetTest('updating profile details holds its lock', (tester) async {
      loginTestCustomer();
      Completer<void> gate = Completer<void>();
      await gateTheApi(gate, 'auth/customer/update');

      await render(tester, AccountProfileUpdatePage());
      await tester.enterText(find.byType(TextField).first, "Ada");
      await tester.enterText(find.byType(TextField).last, "Lovelace");
      // "Update Details" is both the app bar title and the button label, so
      // the button is found by its own type rather than by its text.
      await tester.tap(find.byType(PrimaryButton));
      await tester.pump();

      expectLocked(
          tester, find.byType(AccountProfileUpdatePage), 'update_details');

      gate.complete();
      await settle(tester);

      expectNotLocked(
          tester, find.byType(AccountProfileUpdatePage), 'update_details');
      expectTextVisible("Failed to update account");
      expect(find.byIcon(dangerIcon), findsOneWidget);

      await clearToasts(tester);
    });
  });

  // ==========================================================================
  // Product detail: the controller's quantity actions
  // ==========================================================================

  nyGroup('Product quantity', () {
    // The controller publishes a quantity change to two places: the number
    // beside the +/- buttons, and the page, so the line total beside it
    // follows.
    nyWidgetTest('adding one updates the number and the line total',
        (tester) async {
      await render(tester, withRouteData(ProductDetailPage(), "101"));

      expect(find.text(r"$25.00"), findsWidgets);

      ProductDetailPage page =
          tester.widget<ProductDetailPage>(find.byType(ProductDetailPage));
      page.controller.addQuantityTapped();
      await tester.pumpAndSettleGracefully();

      expect(find.text(r"$50.00"), findsWidgets);
      expect(
          tester
              .widget<Text>(find.descendant(
                  of: find.byType(ProductQuantity), matching: find.byType(Text)))
              .data,
          "2");
    });

    nyWidgetTest('taking one away stops at one', (tester) async {
      await render(tester, withRouteData(ProductDetailPage(), "101"));

      ProductDetailPage page =
          tester.widget<ProductDetailPage>(find.byType(ProductDetailPage));
      page.controller.removeQuantityTapped();
      await tester.pumpAndSettleGracefully();

      expect(find.text(r"$25.00"), findsWidgets);
    });

    // A deny-policy product cannot be oversold, and the refusal says how many
    // are left - as information, not as a success.
    nyWidgetTest('will not go past the stock count', (tester) async {
      await mockShopifyApi((path, data) async {
        if (path.startsWith('products/')) {
          return productPayload(
              inventoryPolicy: "deny", inventoryQuantity: 1);
        }
        return await pageApiHandler()(path, data);
      });

      await render(tester, withRouteData(ProductDetailPage(), "101"));

      ProductDetailPage page =
          tester.widget<ProductDetailPage>(find.byType(ProductDetailPage));
      page.controller.variant = page.controller.product?.defaultVariant;
      page.controller.addQuantityTapped();
      await settle(tester);

      expectTextVisible("Maximum quantity reached");
      expect(find.byIcon(infoIcon), findsOneWidget);
      expect(find.byIcon(successIcon), findsNothing);

      await clearToasts(tester);
    });
  });

  // ==========================================================================
  // Refresh actions on the remaining pages
  // ==========================================================================

  nyGroup('Refresh actions', () {
    // The profile update page fires this at the account page so the name in
    // the header catches up without a reload.
    nyWidgetTest('the account page refreshes on demand', (tester) async {
      loginTestCustomer();

      await render(tester, AccountLandingPage());
      expectTextVisible("Ada Lovelace");

      fireStateAction(AccountLandingPage.path.stateName(), "refresh");
      await tester.pumpAndSettleGracefully();

      expectTextVisible("Ada Lovelace");
      expectStateAction(AccountLandingPage.path.stateName(), "refresh");
    });

    // A push arriving while the list is open fires this, so a new
    // notification appears without the customer pulling to refresh.
    nyWidgetTest('the notifications page picks up a new notification',
        (tester) async {
      await render(tester, NotificationsPage());
      expectTextNotVisible("Order shipped");

      await NyNotification.addNotification("Order shipped", "On its way");
      fireStateAction(NotificationsPage.path.stateName(), "refresh");
      await tester.pumpAndSettleGracefully();

      expectTextVisible("Order shipped");
    });

    // The list is held by the page, so marking everything read has to re-read
    // it for the bold unread styling to go.
    nyWidgetTest('marking all read redraws the list as read', (tester) async {
      await NyNotification.addNotification("Order shipped", "On its way");

      await render(tester, NotificationsPage());
      expect(tester.widget<Text>(find.text("Order shipped")).style?.fontWeight,
          FontWeight.w800);

      await tester.tap(find.text("Mark all read"));
      await settle(tester);

      expect(tester.widget<Text>(find.text("Order shipped")).style?.fontWeight,
          isNull);

      // Let the status alert's own dismiss timer run out.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 500));
    });

    nyWidgetTest('the product page redraws on refresh', (tester) async {
      await render(tester, withRouteData(ProductDetailPage(), "101"));

      fireStateAction(ProductDetailPage.path.stateName(), "refresh");
      await tester.pumpAndSettleGracefully();

      expectTextVisible("Analytical Engine");
    });

    // The heart is drawn from the controller, which toggleWishList keeps in
    // step. It was a FutureWidget re-reading storage on every build, so each
    // tap of the quantity steppers swapped it for a spinner. The status alert
    // shows a heart as well, hence looking for the one in the button.
    nyWidgetTest('the wishlist heart follows a toggle', (tester) async {
      await render(tester, withRouteData(ProductDetailPage(), "101"));
      expect(find.widgetWithIcon(IconButton, Icons.favorite_border),
          findsOneWidget);

      ProductDetailPage page =
          tester.widget<ProductDetailPage>(find.byType(ProductDetailPage));
      page.controller.toggleWishList(wishlistAction: WishlistAction.add);
      await settle(tester);

      expect(find.widgetWithIcon(IconButton, Icons.favorite), findsOneWidget);
      expect(find.widgetWithIcon(IconButton, Icons.favorite_border),
          findsNothing);
      expect(await hasAddedWishlistProduct(101), isTrue);

      // Let the status alert's own dismiss timer run out.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 500));
    });
  });
}
