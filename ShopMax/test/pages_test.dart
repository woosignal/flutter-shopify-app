//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// Every page in lib/resources/pages, actually rendered.
//
// router_test.dart proves each route *builds* its page widget. That is not the
// same as the page surviving its own init(): a NyPage's init runs after the
// first frame, and most of these fetch, read storage or read the checkout
// session before they have anything to draw. This file pumps each one for
// real, with the Shopify API answered from a fixture, and asserts on the words
// a customer would see.
//
// A page that renders an empty scaffold, or throws in init, fails here.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/app/models/cart.dart';
import 'package:flutter_app/app/models/checkout_session.dart';
import 'package:flutter_app/bootstrap/helpers.dart';
import 'package:flutter_app/resources/pages/account_delete_page.dart';
import 'package:flutter_app/resources/pages/account_order_detail_page.dart';
import 'package:flutter_app/resources/pages/checkout_status_page.dart';
import 'package:flutter_app/resources/pages/account_landing_page.dart';
import 'package:flutter_app/resources/pages/account_profile_update_page.dart';
import 'package:flutter_app/resources/pages/account_shipping_details_page.dart';
import 'package:flutter_app/resources/pages/cart_page.dart';
import 'package:flutter_app/resources/pages/checkout_confirmation_page.dart';
import 'package:flutter_app/resources/pages/checkout_details_page.dart';
import 'package:flutter_app/resources/pages/checkout_payment_type_page.dart';
import 'package:flutter_app/resources/pages/checkout_shipping_type_page.dart';
import 'package:flutter_app/resources/pages/customer_countries_page.dart';
import 'package:flutter_app/resources/pages/forgot_password_page.dart';
import 'package:flutter_app/resources/pages/home_search_page.dart';
import 'package:flutter_app/resources/pages/login_page.dart';
import 'package:flutter_app/resources/pages/no_connection_page.dart';
import 'package:flutter_app/resources/pages/not_found_page.dart';
import 'package:flutter_app/resources/pages/notifications_page.dart';
import 'package:flutter_app/resources/pages/product_detail_page.dart';
import 'package:flutter_app/resources/pages/product_search_page.dart';
import 'package:flutter_app/resources/pages/register_page.dart';
import 'package:flutter_app/resources/pages/wishlist_page.dart';

import 'support/fixtures.dart';
import 'test_app.dart';

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
    await mockShopifyApi(pageApiHandler());
  });

  nySetUp(() async {
    await resetAppState();
  });

  /// Pumps [page], waits for its init() to finish, and then lets the
  /// FutureWidgets inside it resolve.
  ///
  /// The checkout summary rows are FutureWidgets with LoadingStyle.none(), so
  /// they render nothing at all until their future completes - waiting only
  /// for the page's own init would find an empty summary.
  Future<void> render(WidgetTester tester, Widget page) async {
    await tester.pumpNyWidgetAndWaitForInit(page,
        timeout: const Duration(seconds: 3), useSimpleTheme: true);
    await tester.pumpAndSettleGracefully(
        timeout: const Duration(seconds: 3));
  }

  // ==========================================================================
  // Account pages
  // ==========================================================================

  nyGroup('Login', () {
    nyWidgetTest('shows the form, the sign-up link and forgot password',
        (tester) async {
      await render(tester, LoginPage());

      expectTextVisible("Email");
      expectTextVisible("Password");
      expectTextVisible("Login");
      expectTextVisible("Create an account");
      expectTextVisible("Forgot Password");
    });

    // The back button only appears when the page was opened as a
    // destination - AuthProfileRouteGuard sets showBackButton. Without it the
    // login page is the app's front door and has nothing to go back to.
    nyTest('is a dead end unless the guard sent the customer here', () async {
      expectNotVisible(find.text("Back"));
    });

    nyWidgetTest('shows a way back when the guard sent the customer here',
        (tester) async {
      await render(
          tester,
          withRouteData(LoginPage(),
              {"showBackButton": true, "redirect": "/checkout"}));

      expectTextVisible("Back");
    });
  });

  nyGroup('Register', () {
    nyWidgetTest('asks for a name, an email and a password', (tester) async {
      await render(tester, RegisterPage());

      expectTextVisible("First Name");
      expectTextVisible("Last Name");
      expectTextVisible("Email Address");
      expectTextVisible("Password");
      expectTextVisible("Sign up");
    });

    nyWidgetTest('names the store in the terms line', (tester) async {
      useStoreConfig(storeConfig(appName: "Babbage & Co"));

      await render(tester, RegisterPage());

      expect(find.textContaining("Babbage & Co", findRichText: true),
          findsWidgets);
    });
  });

  nyGroup('Forgot password', () {
    nyWidgetTest('asks for an email and offers a way back', (tester) async {
      await render(tester, ForgotPasswordPage());

      expectTextVisible("Forgot Password");
      expectTextVisible("Send Reset Email");
      expectTextVisible("Back");
    });
  });

  nyGroup('Account landing', () {
    nyWidgetTest('shows the customer\'s name and both tabs', (tester) async {
      loginTestCustomer();

      await render(tester, AccountLandingPage());

      expectTextVisible("Account");
      expectTextVisible("Orders");
      expectTextVisible("Settings");
      expectTextVisible("Ada Lovelace");
    });

    // The name row used to join the two fields with a filter that was always
    // true, so a customer whose details failed to load read "null null".
    nyWidgetTest('shows nothing rather than "null" when there is no name',
        (tester) async {
      logoutTestCustomer();

      await render(tester, AccountLandingPage());

      expectTextNotVisible("null null");
      expectTextVisible("Account");
    });
  });

  nyGroup('Account settings pages', () {
    nyWidgetTest('the profile update page offers the name fields',
        (tester) async {
      loginTestCustomer();

      await render(tester, AccountProfileUpdatePage());

      expectTextVisible("First Name");
      expectTextVisible("Last Name");
      expect(find.text("Update Details"), findsWidgets);
    });

    nyWidgetTest('the delete account page asks for confirmation',
        (tester) async {
      await render(tester, AccountDeletePage());

      expectTextVisible("Delete your account");
      expectTextVisible("Are you sure?");
      expectTextVisible("Yes, delete my account");
    });

    nyWidgetTest('the shipping details page renders an address form',
        (tester) async {
      loginTestCustomer();

      await render(tester, AccountShippingDetailsPage());

      expect(find.byType(TextField), findsWidgets);
    });
  });

  // ==========================================================================
  // Shopping
  // ==========================================================================

  nyGroup('Cart', () {
    nyWidgetTest('an empty cart says so and still offers checkout',
        (tester) async {
      await render(tester, CartPage());

      expectTextVisible("Shopping Cart");
      expectTextVisible("Empty Basket");
      expectTextVisible("PROCEED TO CHECKOUT");
      expectTextVisible("Clear Cart");
    });

    nyWidgetTest('a seeded cart lists its lines and totals them',
        (tester) async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(title: "Difference Engine", price: "25.00", quantity: 2)
      ]);

      await render(tester, CartPage());

      expectTextVisible("Difference Engine");
      expectTextVisible("Total");
      expect(find.text(r"$50.00"), findsWidgets);
      expectTextNotVisible("Empty Basket");
    });
  });

  nyGroup('Wishlist', () {
    nyWidgetTest('an empty wishlist says so', (tester) async {
      await render(tester, WishlistPage());

      expectTextVisible("Wishlist");
      expectTextVisible("No items found");
    });
  });

  nyGroup('Product detail', () {
    nyWidgetTest('shows the product, its price and the add-to-cart action',
        (tester) async {
      await render(tester, withRouteData(ProductDetailPage(), "101"));

      expectTextVisible("Analytical Engine");
      expectTextVisible("Add to cart");
      expectTextVisible("Quantity");
      expect(find.text(r"$25.00"), findsWidgets);
    });

    // wishlistEnabled is a store setting; the heart only belongs on the page
    // when the merchant turned it on.
    nyWidgetTest('offers the wishlist only when the store enables it',
        (tester) async {
      useStoreConfig(storeConfig(wishlistEnabled: true));
      await render(tester,
          withRouteData(ProductDetailPage(key: UniqueKey()), "101"));
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);

      // A new key so the page gets a new State: the store config is read once,
      // when the State is built.
      useStoreConfig(storeConfig(wishlistEnabled: false));
      await render(tester,
          withRouteData(ProductDetailPage(key: UniqueKey()), "101"));
      expect(find.byIcon(Icons.favorite_border), findsNothing);
    });
  });

  nyGroup('Search', () {
    nyWidgetTest('the search page takes a term', (tester) async {
      await render(tester, HomeSearchPage());

      expectTextVisible("Search");
      expect(find.byType(TextField), findsOneWidget);
    });

    nyWidgetTest('the results page repeats the term it searched for',
        (tester) async {
      await render(tester, withRouteData(ProductSearchPage(), "engine"));

      expectTextVisible("Search results for");
      expectTextVisible("\"engine\"");
    });
  });

  // ==========================================================================
  // Checkout
  // ==========================================================================

  nyGroup('Checkout details', () {
    nyWidgetTest('renders the billing form for a guest', (tester) async {
      logoutTestCustomer();
      await seedCheckout();

      await render(tester, CheckoutDetailsPage());

      expectTextVisible("Billing & Shipping Details");
      expectTextVisible("Address Line");
      expectTextVisible("Ship to a different address?");
      expectTextVisible("USE DETAILS");
    });

    // "Remember my details" writes the address to the device, so it is only
    // offered to a customer who has an account to remember it against.
    nyWidgetTest('offers "remember my details" only to a signed-in customer',
        (tester) async {
      logoutTestCustomer();
      await seedCheckout();
      await render(tester, CheckoutDetailsPage(key: UniqueKey()));
      expectTextNotVisible("Remember my details");

      loginTestCustomer();
      await seedCheckout();
      await render(tester, CheckoutDetailsPage(key: UniqueKey()));
      expectTextVisible("Remember my details");
    });
  });

  nyGroup('Checkout payment type', () {
    nyWidgetTest('says so when the store has enabled no gateway',
        (tester) async {
      useStoreConfig(storeConfig());

      await render(tester, CheckoutPaymentTypePage());

      expectTextVisible("Payment Method");
      expectTextVisible("No payment methods are available");
    });

    nyWidgetTest('lists the gateways the store did enable', (tester) async {
      useStoreConfig(storeConfig(stripeEnabled: true, paypalEnabled: true));

      await render(tester, CheckoutPaymentTypePage(key: UniqueKey()));

      // The list shows each gateway's logo and its description, not its name.
      expectTextNotVisible("No payment methods are available");
      expect(find.byType(ListTile), findsNWidgets(2));
      expect(find.text("Debit or Credit Card"), findsNWidgets(2));
    });
  });

  nyGroup('Checkout shipping type', () {
    nyWidgetTest('says so when the customer\'s country has no method',
        (tester) async {
      await seedCheckout();

      await render(tester, CheckoutShippingTypePage());

      expectTextVisible("Shipping Methods");
      expectTextVisible("Shipping is not supported for your location, sorry");
    });
  });

  nyGroup('Checkout confirmation', () {
    // A tall surface on purpose: the page is one long ListView, and Flutter
    // does not build what is off-screen - the total and the pay button live
    // below the fold on a phone-sized viewport.
    nyWidgetTest('summarises the address, shipping and totals',
        (tester) async {
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await seedCheckout(taxRate: 0, shippingPrice: "10.00");

      await render(tester, CheckoutConfirmationPage());

      expectTextVisible("Checkout");
      expectTextVisible("Billing/shipping details");
      expectTextVisible("Order Summary");
      expectTextVisible("Subtotal");
      expectTextVisible("Total");
      expectTextVisible("CHECKOUT");
      expect(find.textContaining("1 Analytical Way"), findsOneWidget);
    });

    nyWidgetTest('asks the customer to pick a shipping method when there is '
        'none', (tester) async {
      await seedCheckout(shippingPrice: null);

      await render(tester, CheckoutConfirmationPage());

      expect(find.text("Select shipping"), findsWidgets);
    });

    // The tax row is only drawn when there is tax to show, so a zero-rated
    // store does not get an empty "Tax  $0.00" line.
    nyWidgetTest('shows a tax line only when tax is charged', (tester) async {
      await resetAppState(config: storeConfig(taxesIncluded: false));
      await seedCheckout(taxRate: 0.2, shippingPrice: null);
      await render(tester, CheckoutConfirmationPage(key: UniqueKey()));
      expectTextVisible("Tax");

      await resetAppState(config: storeConfig(taxesIncluded: false));
      await seedCheckout(taxRate: 0, shippingPrice: null);
      await render(tester, CheckoutConfirmationPage(key: UniqueKey()));
      expectTextNotVisible("Tax");
    });
  });

  nyGroup('Customer countries', () {
    nyWidgetTest('lists the countries the store ships to', (tester) async {
      await render(tester, CustomerCountriesPage());

      expectTextVisible("Select a country");
      expectTextVisible("United Kingdom");
      expectTextVisible("France");
    });
  });

  // ==========================================================================
  // Notifications and the fallbacks
  // ==========================================================================

  nyGroup('Notifications', () {
    nyWidgetTest('an empty list says so', (tester) async {
      await render(tester, NotificationsPage());

      expectTextVisible("Notifications");
      expectTextVisible("Showing last 30 days");
      expectTextVisible("Mark all read");
    });

    nyWidgetTest('a stored notification is listed', (tester) async {
      await NyNotification.addNotification("Order shipped", "On its way");

      await render(tester, NotificationsPage());

      expectTextVisible("Order shipped");
      // The message is rendered inside a StyledText, i.e. as a rich-text span.
      expect(find.textContaining("On its way", findRichText: true),
          findsOneWidget);
    });
  });

  nyGroup('Orders', () {
    // The status page is the last thing a customer sees after paying, and it
    // is handed the created order rather than fetching it.
    nyWidgetTest('the checkout status page thanks the customer and clears the '
        'cart', (tester) async {
      await seedCheckout();

      await render(tester,
          withRouteData(CheckoutStatusPage(), orderCreatedResponse()));

      expectTextVisible("Order Status");
      expectTextVisible("Thank You!");
      expect(find.textContaining("1001"), findsWidgets);
      expectTextVisible("Analytical Engine");
      // Paying empties the cart and ends the checkout session.
      expect(await Cart.getInstance.getCart(), isEmpty);
      expect(CheckoutSession.getInstance.billingDetails, isNull);
    });

    nyWidgetTest('the order detail page shows the order it fetched',
        (tester) async {
      loginTestCustomer();

      await render(tester, withRouteData(AccountOrderDetailPage(), "1001"));

      expect(find.textContaining("#1001"), findsWidgets);
      expectTextVisible("Analytical Engine");
      expect(find.textContaining("Ships to"), findsOneWidget);
      expect(find.textContaining("FULFILLED"), findsOneWidget);
    });
  });

  nyGroup('Fallback pages', () {
    // These two render the framework's own translated strings, so an empty
    // page here means the nylo block is missing from lang/.
    nyWidgetTest('the not-found page explains itself', (tester) async {
      await render(tester, NotFoundPage());

      expectTextVisible("Page Not Found");
      expectTextVisible("Sorry, the page you have requested is not available.");
    });

    nyWidgetTest('the no-connection page offers a retry', (tester) async {
      await render(tester, NoConnectionPage());

      expectTextVisible("Oops, something went wrong");
      expectTextVisible("Retry");
    });
  });

  // ==========================================================================
  // Loading
  // ==========================================================================

  nyGroup('Loading style', () {
    // afterLoad() draws the app loader until init() resolves. A page whose
    // loading flag never clears is the symptom of an init() that threw.
    nyWidgetTest('a fetching page clears its loader when init finishes',
        (tester) async {
      await render(tester, withRouteData(ProductDetailPage(), "101"));

      expectNotLoadingNamed(tester, find.byType(ProductDetailPage), 'default');
      expectTextVisible("Analytical Engine");
    });

    // The checkout page's full-screen "One moment..." loader is a named one,
    // driven by the payment gateways through a state action. It must not be
    // showing when the page is first opened.
    nyWidgetTest('the checkout page opens without the payment loader',
        (tester) async {
      await seedCheckout();

      await render(tester, CheckoutConfirmationPage());

      expectNotLoadingNamed(tester, find.byType(CheckoutConfirmationPage),
          'payment_processing');
      expectTextNotVisible("One moment...");
      // The cart page clears any coupon on the way in; so does this one.
      expect(CheckoutSession.getInstance.coupon, isNull);
    });
  });
}
