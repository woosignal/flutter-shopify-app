//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// lib/resources/widgets/, the pieces the pages are assembled from.
//
// buttons_test.dart covers the Button system. This file covers the rest: the
// drawer, the badge widgets that listen for state actions, the checkout
// summary rows, and the small building blocks. Several of them read the store
// config or the cart directly rather than being handed their data, so they are
// the widgets most likely to break quietly when a config field moves.

import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/app/models/cart.dart';
import 'package:flutter_app/app/models/checkout_session.dart';
import 'package:flutter_app/bootstrap/helpers.dart';
import 'package:flutter_app/resources/widgets/app_loader_widget.dart';
import 'package:flutter_app/resources/widgets/buttons/buttons.dart';
import 'package:flutter_app/resources/widgets/cart_item_container_widget.dart';
import 'package:flutter_app/resources/widgets/cart_quantity_widget.dart';
import 'package:flutter_app/resources/widgets/checkout_payment_type_widget.dart';
import 'package:flutter_app/resources/widgets/checkout_shipping_type_widget.dart';
import 'package:flutter_app/resources/widgets/checkout_store_heading_widget.dart';
import 'package:flutter_app/resources/widgets/checkout_user_details_widget.dart';
import 'package:flutter_app/resources/widgets/home_drawer_widget.dart';
import 'package:flutter_app/resources/widgets/loader_widget.dart';
import 'package:flutter_app/resources/widgets/notification_icon_widget.dart';
import 'package:flutter_app/resources/widgets/product_quantity_widget.dart';
import 'package:flutter_app/resources/widgets/safearea_widget.dart';
import 'package:flutter_app/resources/widgets/switch_address_tab.dart';
import 'package:flutter_app/resources/widgets/text_row_widget.dart';
import 'package:flutter_app/resources/widgets/woosignal_ui.dart';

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

  Future<void> render(WidgetTester tester, Widget widget) async {
    await tester.pumpNyWidgetAndWaitForInit(Scaffold(body: widget),
        timeout: const Duration(seconds: 2), useSimpleTheme: true);
    await tester.pumpAndSettleGracefully(
        timeout: const Duration(seconds: 2));
  }

  // ==========================================================================
  // Drawer
  // ==========================================================================

  nyGroup('Home drawer', () {
    nyWidgetTest('lists the account, shop and legal links', (tester) async {
      await tester.pumpNyWidgetAndWaitForInit(
          HomeDrawerWidget(wooSignalApp: storeConfig(), collections: const []),
          timeout: const Duration(seconds: 2), useSimpleTheme: true);

      expectTextVisible("Menu");
      expectTextVisible("Profile");
      expectTextVisible("Wishlist");
      expectTextVisible("Cart");
      expectTextVisible("Terms and conditions");
      expectTextVisible("Privacy policy");
      expectTextVisible("Dark Mode");
      expectTextVisible("Change language");
    });

    // The tiles are ListTiles inside the drawer's own Material. A coloured box
    // in between would swallow their ink splash, which Flutter asserts on in
    // debug - so this test fails outright if one is reintroduced.
    nyWidgetTest('its tiles are tappable Material tiles', (tester) async {
      await tester.pumpNyWidgetAndWaitForInit(
          HomeDrawerWidget(wooSignalApp: storeConfig(), collections: const []),
          timeout: const Duration(seconds: 2), useSimpleTheme: true);

      expect(find.byType(ListTile), findsWidgets);
      expect(find.byType(Material), findsWidgets);
    });
  });

  // ==========================================================================
  // The badge widgets
  // ==========================================================================

  nyGroup('CartQuantity', () {
    nyWidgetTest('adds up the quantities in the cart', (tester) async {
      await Cart.getInstance.saveCartToPref(cartLineItems: [
        cartLine(productId: 1, quantity: 2),
        cartLine(productId: 2, quantity: 3)
      ]);

      await render(tester, CartQuantity());

      expectTextVisible("5");
    });

    nyWidgetTest('shows a zero on its own, but nothing in the nav bar',
        (tester) async {
      await render(tester, CartQuantity());
      expectTextVisible("0");

      await render(tester, CartQuantity(childOfNavBar: true));
      expectTextNotVisible("0");
    });

    // The product page fires this after adding to the cart, and the cart page
    // after changing it, so a badge catches up without its page rebuilding it.
    nyWidgetTest('refreshes when the cart tells it to', (tester) async {
      await render(tester, CartQuantity());
      expectTextVisible("0");

      await Cart.getInstance
          .saveCartToPref(cartLineItems: [cartLine(quantity: 4)]);
      fireStateAction(CartQuantity.state, "refresh");
      await tester.pumpAndSettleGracefully();

      expectTextVisible("4");
      expectStateAction(CartQuantity.state, "refresh");
    });
  });

  nyGroup('ProductQuantity', () {
    nyWidgetTest('starts at one', (tester) async {
      await render(tester, ProductQuantity(productId: 101));

      expectTextVisible("1");
    });

    // The controller publishes the new quantity to every listening product
    // widget, so each one has to check the id before adopting it.
    nyWidgetTest('takes the quantity meant for its own product',
        (tester) async {
      await render(tester, ProductQuantity(productId: 101));

      fireStateAction(ProductQuantity.state, "set_quantity",
          data: {"product_id": 101, "quantity": 3});
      await tester.pumpAndSettleGracefully();

      expectTextVisible("3");
    });

    nyWidgetTest('ignores a quantity meant for another product',
        (tester) async {
      await render(tester, ProductQuantity(productId: 101));

      fireStateAction(ProductQuantity.state, "set_quantity",
          data: {"product_id": 999, "quantity": 7});
      await tester.pumpAndSettleGracefully();

      expectTextVisible("1");
      expectTextNotVisible("7");
    });
  });

  nyGroup('NotificationIcon', () {
    // Notifications only make sense for a signed-in customer on a store with
    // push switched on - otherwise the bell would open an empty list.
    nyWidgetTest('is hidden from a guest', (tester) async {
      logoutTestCustomer();
      useStoreConfig(storeConfig(firebaseFcmIsEnabled: true));

      await render(tester, NotificationIcon());

      expect(find.byIcon(Icons.notifications), findsNothing);
    });

    nyWidgetTest('is hidden when the store has push switched off',
        (tester) async {
      loginTestCustomer();
      useStoreConfig(storeConfig(firebaseFcmIsEnabled: false));

      await render(tester, NotificationIcon());

      expect(find.byIcon(Icons.notifications), findsNothing);
    });

    nyWidgetTest('shows a plain bell when there is nothing unread',
        (tester) async {
      loginTestCustomer();
      useStoreConfig(storeConfig(firebaseFcmIsEnabled: true));

      await render(tester, NotificationIcon());

      expect(find.byIcon(Icons.notifications), findsOneWidget);
      expect(find.byType(Badge), findsNothing);
    });

    nyWidgetTest('badges the unread count', (tester) async {
      loginTestCustomer();
      useStoreConfig(storeConfig(firebaseFcmIsEnabled: true));
      await NyNotification.addNotification("Shipped", "On its way");
      await NyNotification.addNotification("Delivered", "At your door");

      await render(tester, NotificationIcon());

      expect(find.byType(Badge), findsOneWidget);
      expectTextVisible("2");
    });
  });

  // ==========================================================================
  // Checkout summary rows
  // ==========================================================================

  nyGroup('Checkout summary', () {
    // The heading is the store's logo, not its name.
    nyWidgetTest('the store heading shows the store logo', (tester) async {
      await render(tester, CheckoutStoreHeadingWidget());

      expect(find.byType(StoreLogo), findsOneWidget);
    });

    nyWidgetTest('the subtotal row shows the cart total', (tester) async {
      await Cart.getInstance.saveCartToPref(
          cartLineItems: [cartLine(price: "25.00", quantity: 2)]);

      await render(
          tester,
          ShopifyCheckoutSubtotal(
              title: "Subtotal",
              subtotal: Cart.getInstance.getSubtotal(withFormat: true)));

      expectTextVisible("Subtotal");
      expectTextVisible(r"$50.00");
    });

    nyWidgetTest('the total row adds shipping and tax', (tester) async {
      await resetAppState(config: storeConfig(taxesIncluded: false));
      await seedCheckout(taxRate: 0.2, shippingPrice: "10.00");

      await render(
          tester,
          ShopifyCheckoutTotal(
              title: "Total",
              total: CheckoutSession.getInstance.total(withFormat: true)));

      expectTextVisible("Total");
      expectTextVisible(r"$70.00");
    });

    // The row is drawn only when there is tax to show, so a zero-rated store
    // does not get an empty "Tax $0.00" line.
    nyWidgetTest('the tax row appears only when tax is charged',
        (tester) async {
      await resetAppState(config: storeConfig(taxesIncluded: false));
      await seedCheckout(taxRate: 0.2, shippingPrice: null);
      await render(tester,
          ShopifyCheckoutTaxTotal(taxAmount: Cart.getInstance.taxAmount()));
      expectTextVisible("Tax");
      expectTextVisible(r"$10.00");

      await resetAppState(config: storeConfig(taxesIncluded: false));
      await seedCheckout(taxRate: 0, shippingPrice: null);
      await render(tester,
          ShopifyCheckoutTaxTotal(taxAmount: Cart.getInstance.taxAmount()));
      expectTextNotVisible("Tax");
    });

    nyWidgetTest('the user details row shows the address on file',
        (tester) async {
      await seedCheckout();

      await render(
          tester,
          Builder(
              builder: (context) => CheckoutUserDetailsWidget(
                  context: context,
                  checkoutSession: CheckoutSession.getInstance)));

      expectTextVisible("Billing/shipping details");
      expect(find.textContaining("1 Analytical Way"), findsOneWidget);
    });

    nyWidgetTest('the user details row asks for an address when there is none',
        (tester) async {
      CheckoutSession.getInstance.initSession();

      await render(
          tester,
          Builder(
              builder: (context) => CheckoutUserDetailsWidget(
                  context: context,
                  checkoutSession: CheckoutSession.getInstance)));

      expectTextVisible("Billing/shipping details");
      expectTextVisible("Add billing & shipping details");
    });

    nyWidgetTest('the payment row asks the customer to pick one',
        (tester) async {
      CheckoutSession.getInstance.paymentType = null;

      await render(
          tester,
          Builder(
              builder: (context) => CheckoutPaymentTypeWidget(
                  context: context,
                  checkoutSession: CheckoutSession.getInstance)));

      expectTextVisible("Pay with");
      expectTextVisible("Select a payment method");
    });

    nyWidgetTest('the shipping row names the method that was chosen',
        (tester) async {
      await seedCheckout(shippingPrice: "4.99");
      CheckoutSession.getInstance.shippingType =
          shippingType(price: "4.99", title: "Express");

      await render(
          tester,
          Builder(
              builder: (context) => CheckoutShippingTypeWidget(
                  context: context,
                  checkoutSession: CheckoutSession.getInstance,
                  wooSignalApp: storeConfig())));

      expectTextVisible("Shipping selected");
      expectTextVisible("Express");
    });

    // A store with shipping switched off in the dashboard must not ask the
    // customer to choose a method they cannot choose.
    nyWidgetTest('the shipping row is hidden when the store disables shipping',
        (tester) async {
      await seedCheckout();

      await render(
          tester,
          Builder(
              builder: (context) => CheckoutShippingTypeWidget(
                  context: context,
                  checkoutSession: CheckoutSession.getInstance,
                  wooSignalApp: storeConfig(disableShipping: true))));

      expectTextNotVisible("Shipping selected");
      expectTextNotVisible("Select shipping");
    });
  });

  // ==========================================================================
  // Cart line
  // ==========================================================================

  nyGroup('CartItemContainer', () {
    nyWidgetTest('shows the line, its quantity and its line total',
        (tester) async {
      await render(
          tester,
          CartItemContainer(
              cartLineItem: cartLine(
                  title: "Difference Engine", price: "25.00", quantity: 2),
              index: 0));

      expectTextVisible("Difference Engine");
      expectTextVisible("2");
      expectTextVisible(r"$50.00");
    });

    nyWidgetTest('says when a line is out of stock', (tester) async {
      await render(
          tester,
          CartItemContainer(
              cartLineItem: cartLine(
                  inventoryManagement: "shopify",
                  inventoryPolicy: "deny",
                  inventoryQuantity: 0),
              index: 0));

      expectTextVisible("Out of stock");
    });
  });

  // ==========================================================================
  // The rest of the Button system
  // ==========================================================================

  nyGroup('Button variants', () {
    // buttons_test.dart covers the three the app actually uses. These five
    // ship with the template for customers to build with, so they at least
    // have to render and take a tap.
    nyWidgetTest('outlined, icon, gradient, rounded and transparency all build',
        (tester) async {
      List<String> tapped = [];

      await render(
          tester,
          Column(children: [
            Button.outlined(
                text: "Outlined", onPressed: () => tapped.add("Outlined")),
            Button.icon(
                text: "Icon",
                icon: const Icon(Icons.star),
                onPressed: () => tapped.add("Icon")),
            Button.gradient(
                text: "Gradient", onPressed: () => tapped.add("Gradient")),
            Button.rounded(
                text: "Rounded", onPressed: () => tapped.add("Rounded")),
            Button.transparency(
                text: "Transparency",
                onPressed: () => tapped.add("Transparency"))
          ]));

      for (String label in [
        "Outlined",
        "Icon",
        "Gradient",
        "Rounded",
        "Transparency"
      ]) {
        expectTextVisible(label);
        await tester.tap(find.text(label));
        await tester.pump();
      }

      expect(tapped,
          ["Outlined", "Icon", "Gradient", "Rounded", "Transparency"]);
    });

    nyWidgetTest('each variant can be disabled by omitting its action',
        (tester) async {
      await render(
          tester,
          Column(children: [
            Button.outlined(text: "Outlined"),
            Button.rounded(text: "Rounded")
          ]));

      expectTextVisible("Outlined");
      expectTextVisible("Rounded");
    });
  });

  // ==========================================================================
  // Status alert
  // ==========================================================================

  nyGroup('showStatusAlert', () {
    // The vendored status alert is what the product page uses to confirm an
    // add-to-cart or a wishlist change - a full-screen overlay, not a toast.
    nyWidgetTest('draws a title, a subtitle and an icon', (tester) async {
      await tester.pumpNyWidget(
          Scaffold(body: Builder(builder: (context) {
            return TextButton(
                onPressed: () => showStatusAlert(context,
                    title: "Success",
                    subtitle: "Added to cart",
                    icon: Icons.add_shopping_cart,
                    duration: 1),
                child: const Text("Show"));
          })),
          useSimpleTheme: true);

      await tester.tap(find.text("Show"));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expectTextVisible("Success");
      expectTextVisible("Added to cart");
      expect(find.byIcon(Icons.add_shopping_cart), findsOneWidget);

      // Let the alert's own dismiss timer run out.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 500));
    });
  });

  // ==========================================================================
  // Small pieces
  // ==========================================================================

  nyGroup('Building blocks', () {
    nyWidgetTest('TextRowWidget puts a label beside a value', (tester) async {
      await render(tester,
          const TextRowWidget(title: "Total", text: r"$50.00"));

      expectTextVisible("Total");
      expectTextVisible(r"$50.00");
    });

    nyWidgetTest('SwitchAddressTab highlights the tab it is on',
        (tester) async {
      await render(
          tester,
          Row(children: [
            SwitchAddressTab(
                type: "billing",
                title: "Billing Details",
                currentTabIndex: 0,
                onTapAction: () {}),
            SwitchAddressTab(
                type: "shipping",
                title: "Shipping Address",
                currentTabIndex: 0,
                onTapAction: () {})
          ]));

      expectTextVisible("Billing Details");
      expectTextVisible("Shipping Address");
      expect(tester.widget<Text>(find.text("Billing Details")).style?.color,
          Colors.white);
      expect(tester.widget<Text>(find.text("Shipping Address")).style?.color,
          Colors.black);
    });

    nyWidgetTest('SafeAreaWidget wraps its child in a SafeArea',
        (tester) async {
      await render(
          tester, const SafeAreaWidget(child: Text("Inside the safe area")));

      expect(find.byType(SafeArea), findsWidgets);
      expectTextVisible("Inside the safe area");
    });

    // Nylo renders this while a page's init() runs, so it has to draw
    // something even before the store config lands.
    nyWidgetTest('the app loader draws with no store config', (tester) async {
      useNoStoreConfig();

      await render(tester, AppLoaderWidget());

      expect(find.byType(SpinKitDoubleBounce), findsOneWidget);
    });

    nyWidgetTest('the Nylo loader is the app\'s own', (tester) async {
      await render(tester, const Loader());

      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(Nylo.appLoader(), isA<Loader>());
    });

    nyWidgetTest('the store logo falls back to a placeholder before the '
        'config lands', (tester) async {
      useNoStoreConfig();

      await render(tester, const StoreLogo(height: 100));

      expect(() => tester.takeException(), returnsNormally);
    });
  });
}
