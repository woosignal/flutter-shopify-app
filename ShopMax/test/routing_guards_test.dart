//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// lib/routes/router.dart and lib/routes/guards/.
//
// router_test.dart already proves every registered route resolves and builds.
// This file covers the other half: that the routes the code navigates to are
// the ones registered, and that the two guards send the customer where the
// migration says they should - including the "redirect" hop that carries a
// guest from the cart, through login, and on to checkout rather than dumping
// them on their account page.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/resources/pages/account_delete_page.dart';
import 'package:flutter_app/resources/pages/account_landing_page.dart';
import 'package:flutter_app/resources/pages/account_order_detail_page.dart';
import 'package:flutter_app/resources/pages/account_profile_update_page.dart';
import 'package:flutter_app/resources/pages/account_shipping_details_page.dart';
import 'package:flutter_app/resources/pages/browse_categories_page.dart';
import 'package:flutter_app/resources/pages/cart_page.dart';
import 'package:flutter_app/resources/pages/checkout_confirmation_page.dart';
import 'package:flutter_app/resources/pages/checkout_details_page.dart';
import 'package:flutter_app/resources/pages/checkout_payment_type_page.dart';
import 'package:flutter_app/resources/pages/checkout_shipping_type_page.dart';
import 'package:flutter_app/resources/pages/checkout_status_page.dart';
import 'package:flutter_app/resources/pages/customer_countries_page.dart';
import 'package:flutter_app/resources/pages/forgot_password_page.dart';
import 'package:flutter_app/resources/pages/home_page.dart';
import 'package:flutter_app/resources/pages/home_search_page.dart';
import 'package:flutter_app/resources/pages/login_page.dart';
import 'package:flutter_app/resources/pages/no_connection_page.dart';
import 'package:flutter_app/resources/pages/not_found_page.dart';
import 'package:flutter_app/resources/pages/notifications_page.dart';
import 'package:flutter_app/resources/pages/product_detail_page.dart';
import 'package:flutter_app/resources/pages/product_image_viewer_page.dart';
import 'package:flutter_app/resources/pages/product_search_page.dart';
import 'package:flutter_app/resources/pages/register_page.dart';
import 'package:flutter_app/resources/pages/wishlist_page.dart';
import 'package:flutter_app/routes/guards/auth_profile_route_guard.dart';
import 'package:flutter_app/routes/guards/store_connected_route_guard.dart';

import 'support/fixtures.dart';
import 'test_app.dart';

/// Runs [guard] the way the router does and returns what it decided.
Future<GuardResult> runGuard(NyRouteGuard guard,
    {required String routeName, dynamic data}) async {
  RouteContext context = RouteContext(routeName: routeName, data: data);
  guard.setRouteContext(context);
  return await guard.onBefore(context);
}

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
  });

  nySetUp(() async {
    await resetAppState();
  });

  // ==========================================================================
  // Every page the app navigates to
  // ==========================================================================

  nyGroup('Registered routes', () {
    // router_test.dart walks whatever happens to be registered. This walks the
    // other way: every page class in the app, checked against the router. A
    // page added without a router.add() line fails here.
    nyTest('every page in the app has a route', () async {
      expectRoutesExist([
        HomePage.path.name,
        CartPage.path.name,
        CheckoutConfirmationPage.path.name,
        CheckoutDetailsPage.path.name,
        CheckoutPaymentTypePage.path.name,
        CheckoutShippingTypePage.path.name,
        CheckoutStatusPage.path.name,
        CustomerCountriesPage.path.name,
        ProductSearchPage.path.name,
        ProductDetailPage.path.name,
        ProductImageViewerPage.path.name,
        WishlistPage.path.name,
        HomeSearchPage.path.name,
        BrowseCategoriesPage.path.name,
        NoConnectionPage.path.name,
        NotificationsPage.path.name,
        LoginPage.path.name,
        RegisterPage.path.name,
        ForgotPasswordPage.path.name,
        AccountLandingPage.path.name,
        AccountOrderDetailPage.path.name,
        AccountProfileUpdatePage.path.name,
        AccountDeletePage.path.name,
        AccountShippingDetailsPage.path.name
      ]);
    });

    // NotFoundPage is deliberately not in that list: router.add(...,
    // unknownRoute: true) files it in a separate map, so "/not-found" is the
    // fallback for an unrecognised name rather than a route anything can
    // navigate to. Nothing in the app routes to it by name.
    nyTest('the not-found page is the fallback, not a navigable route',
        () async {
      expect(Nylo.containsRoute(NotFoundPage.path.name), isFalse);
      expect(NyRouter.getUnknownRoute().name, NotFoundPage.path.name);
    });

    nyTest('the paths are the strings a deep link would use', () async {
      expect(HomePage.path.name, "/home");
      expect(CartPage.path.name, "/cart");
      expect(CheckoutConfirmationPage.path.name, "/checkout");
      expect(LoginPage.path.name, "/login");
      expect(NotFoundPage.path.name, "/not-found");
      expect(NoConnectionPage.path.name, "/no-connection");
    });

    nyTest('home is the initial route', () async {
      NyRouterRoute? home =
          NyNavigator.instance.router.getRegisteredRoutes()[HomePage.path.name];

      expect(home?.getInitialRoute(), isTrue);
    });

    nyTest('only home and the account landing page are guarded', () async {
      Map<String, NyRouterRoute> routes =
          NyNavigator.instance.router.getRegisteredRoutes();

      List<String> guarded = routes.entries
          .where((entry) => (entry.value.getRouteGuards()).isNotEmpty)
          .map((entry) => entry.key)
          .toList()
        ..sort();

      expect(guarded, [AccountLandingPage.path.name, HomePage.path.name]);
    });
  });

  // ==========================================================================
  // StoreConnectedRouteGuard
  // ==========================================================================

  nyGroup('StoreConnectedRouteGuard', () {
    // Replaces HomePage rendering NoConnectionPage as a widget. appStatus is
    // the field that is only set once getApp() answered.
    nyTest('lets the customer through when the store answered', () async {
      useStoreConfig(storeConfig(appStatus: 1));
      StoreConnectedRouteGuard guard = StoreConnectedRouteGuard();

      GuardResult result =
          await runGuard(guard, routeName: HomePage.path.name);

      expect(result, GuardResult.next);
      expect(guard.redirectConfig, isNull);
    });

    nyTest('sends them to the no-connection page when it did not', () async {
      useStoreConfig(storeConfig(appStatus: null));
      StoreConnectedRouteGuard guard = StoreConnectedRouteGuard();

      GuardResult result =
          await runGuard(guard, routeName: HomePage.path.name);

      expect(result, GuardResult.handled);
      expect(guard.redirectConfig?.path, NoConnectionPage.path.name);
    });

    nyTest('the same when there is no store config at all', () async {
      useNoStoreConfig();
      StoreConnectedRouteGuard guard = StoreConnectedRouteGuard();

      expect(await runGuard(guard, routeName: HomePage.path.name),
          GuardResult.handled);
      expect(guard.redirectConfig?.path, NoConnectionPage.path.name);
    });

    // NoConnectionPage.retry() calls routeToInitial(), so a broken home page
    // must not still be sitting underneath it.
    nyTest('replaces the page rather than stacking on top of it', () async {
      useNoStoreConfig();
      StoreConnectedRouteGuard guard = StoreConnectedRouteGuard();

      await runGuard(guard, routeName: HomePage.path.name);

      expect(guard.redirectConfig?.navigationType,
          NavigationType.pushReplace);
    });
  });

  // ==========================================================================
  // AuthProfileRouteGuard
  // ==========================================================================

  nyGroup('AuthProfileRouteGuard', () {
    nyTest('lets a signed-in customer into their account', () async {
      loginTestCustomer();
      AuthProfileRouteGuard guard = AuthProfileRouteGuard();

      GuardResult result =
          await runGuard(guard, routeName: AccountLandingPage.path.name);

      expect(result, GuardResult.next);
      expect(guard.redirectConfig, isNull);
    });

    nyTest('sends a guest to the login page', () async {
      logoutTestCustomer();
      AuthProfileRouteGuard guard = AuthProfileRouteGuard();

      GuardResult result =
          await runGuard(guard, routeName: AccountLandingPage.path.name);

      expect(result, GuardResult.handled);
      expect(guard.redirectConfig?.path, LoginPage.path.name);
    });

    // The login page is a destination here, not the app's front door, so it
    // needs a way back.
    nyTest('the login page it opens shows a back button', () async {
      logoutTestCustomer();
      AuthProfileRouteGuard guard = AuthProfileRouteGuard();

      await runGuard(guard, routeName: AccountLandingPage.path.name);

      expect((guard.redirectConfig?.data as Map)["showBackButton"], isTrue);
    });

    // Without route data the customer was heading for their account, so that
    // is where signing in should land them.
    nyTest('a guest with no route data lands on their account after login',
        () async {
      logoutTestCustomer();
      AuthProfileRouteGuard guard = AuthProfileRouteGuard();

      await runGuard(guard, routeName: AccountLandingPage.path.name);

      expect((guard.redirectConfig?.data as Map)["redirect"],
          AccountLandingPage.path.name);
    });

    // This is the cart's guest-checkout hop: cart_page.dart sends
    // {"redirect": "/checkout"} to the account page, the guard forwards it to
    // the login page, and login_page.dart routes there once signed in. A
    // customer who logs in from the cart carries on to checkout.
    nyTest('a guest sent from the cart carries on to checkout after login',
        () async {
      logoutTestCustomer();
      AuthProfileRouteGuard guard = AuthProfileRouteGuard();

      await runGuard(guard,
          routeName: AccountLandingPage.path.name,
          data: {"redirect": CheckoutConfirmationPage.path.name});

      expect(guard.redirectConfig?.path, LoginPage.path.name);
      expect((guard.redirectConfig?.data as Map)["redirect"],
          CheckoutConfirmationPage.path.name);
    });

    nyTest('a redirect that is not a route name is ignored', () async {
      logoutTestCustomer();
      AuthProfileRouteGuard guard = AuthProfileRouteGuard();

      await runGuard(guard,
          routeName: AccountLandingPage.path.name, data: {"redirect": 42});

      expect((guard.redirectConfig?.data as Map)["redirect"],
          AccountLandingPage.path.name);
    });

    nyTest('route data that is not a map is ignored', () async {
      logoutTestCustomer();
      AuthProfileRouteGuard guard = AuthProfileRouteGuard();

      await runGuard(guard,
          routeName: AccountLandingPage.path.name, data: "nonsense");

      expect((guard.redirectConfig?.data as Map)["redirect"],
          AccountLandingPage.path.name);
    });

    // Every destination the guard can name has to be a real route, or the
    // redirect lands on the not-found page.
    nyTest('every destination it can pick is a registered route', () async {
      expectRoutesExist([
        LoginPage.path.name,
        AccountLandingPage.path.name,
        CheckoutConfirmationPage.path.name
      ]);
    });
  });

  // ==========================================================================
  // The login page's side of the redirect
  // ==========================================================================

  nyGroup('LoginPage redirect', () {
    // LoginPage.authPagesRemoved is the predicate for
    // NavigationType.pushAndRemoveUntil. It has to drop login and register and
    // keep everything else, so a customer who signs in from the cart is left
    // with the cart underneath their destination - not a login page they can
    // swipe back to.
    nyTest('signing in clears the login and register pages off the stack',
        () async {
      bool removed(String name) => LoginPage.authPagesRemoved(PageRouteBuilder(
          settings: RouteSettings(name: name),
          pageBuilder: (_, _, _) => const SizedBox.shrink()));

      expect(removed(LoginPage.path.name), isFalse);
      expect(removed(RegisterPage.path.name), isFalse);
      expect(removed(CartPage.path.name), isTrue);
      expect(removed(HomePage.path.name), isTrue);
    });
  });
}
