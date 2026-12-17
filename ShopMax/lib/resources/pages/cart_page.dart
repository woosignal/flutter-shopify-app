//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import 'package:woosignal_shopify_api/woosignal_shopify_api.dart';
import '/app/models/cart.dart';
import '/app/models/checkout_session.dart';
import '/app/models/customer_address.dart';
import '/app/models/cart_line_item.dart';
import '/bootstrap/helpers.dart';
import '/resources/pages/checkout_confirmation_page.dart';
import '/resources/widgets/buttons/buttons.dart';
import '/resources/widgets/cart_quantity_widget.dart';
import '/resources/pages/account_landing_page.dart';
import '/resources/widgets/safearea_widget.dart';
import '/resources/widgets/text_row_widget.dart';
import 'package:nylo_framework/nylo_framework.dart';
import '/resources/widgets/cart_item_container_widget.dart';

class CartPage extends NyStatefulWidget {
  static RouteView path = ("/cart", (_) => CartPage());

  CartPage({super.key}) : super(child: () => _CartPageState());
}

class _CartPageState extends NyPage<CartPage> {
  List<CartLineItem> _cartLines = [];

  /// The cart total, re-read by [_cartChanged] when the cart changes. Created
  /// in view() it was re-read on every rebuild, blanking the total while the
  /// FutureWidget restarted - including as the checkout lock toggled.
  late Future<String> _total = Cart.getInstance.getTotal(withFormat: true);

  @override
  bool get stateManaged => true;

  @override
  Map<String, Function> get stateActions => {
        "increment_quantity": (cartLineItem) async =>
            await _actionIncrementQuantity(cartLineItem: cartLineItem),
        "decrement_quantity": (cartLineItem) async =>
            await _actionDecrementQuantity(cartLineItem: cartLineItem),
        "remove_item": (index) async => await _actionRemoveItem(index: index),
        "reload_cart": () async {
          await _cartCheck();
          _cartChanged();
          setState(() {});
        },
      };

  @override
  get init => () async {
        await _cartCheck();
        // The stock check can drop or change lines.
        _cartChanged();
        CheckoutSession.getInstance.coupon = null;
      };

  Future<void> _cartCheck() async {
    List<CartLineItem> cart = await Cart.getInstance.getCart();

    if (cart.isEmpty) return;

    List<Map<String, dynamic>> cartJSON = cart.map((c) => c.toJson()).toList();

    List<dynamic> cartRes =
        await appWooSignalShopify((api) => api.cartCheck(cartJSON));

    // Awaited so that anything reading the cart straight after this, like
    // _cartChanged(), sees what the check saved rather than the old cart.
    if (cartRes.isEmpty) {
      await Cart.getInstance.saveCartToPref(cartLineItems: []);
      return;
    }
    _cartLines = cartRes.map((json) => CartLineItem.fromJson(json)).toList();
    if (_cartLines.isNotEmpty) {
      await Cart.getInstance.saveCartToPref(cartLineItems: _cartLines);
    }
  }

  /// Call after any change to the cart. Re-reads this page's total, and tells
  /// the cart badges on the pages behind this one - they are not rebuilt when
  /// the customer goes back to them, so without this they show the old count.
  void _cartChanged() {
    _total = Cart.getInstance.getTotal(withFormat: true);
    stateAction("refresh", state: CartQuantity.state);
  }

  void _actionProceedToCheckout() =>
      lockRelease('checkout', perform: _proceedToCheckout);

  Future<void> _proceedToCheckout() async {
    List<CartLineItem> cartLineItems = await Cart.getInstance.getCart();
    if (!mounted) return;

    if (cartLineItems.isEmpty) {
      showToastNotification(
        context,
        title: trans("Cart"),
        description: trans("You need items in your cart to checkout"),
        id: 'warning',
      );
      return;
    }

    if (!cartLineItems.every((c) => c.inStock())) {
      showToastNotification(
        context,
        title: trans("Cart"),
        description: trans("There is an item out of stock"),
        id: 'warning',
      );
      return;
    }

    CheckoutSession.getInstance.initSession();
    CustomerAddress? sfCustomerAddress =
        await CheckoutSession.getInstance.getBillingAddress();
    if (!mounted) return;

    if (sfCustomerAddress != null) {
      CheckoutSession.getInstance.billingDetails!.billingAddress =
          sfCustomerAddress;
      CheckoutSession.getInstance.billingDetails!.shippingAddress =
          sfCustomerAddress;
    }

    if (!WooSignalShopify.authUserLoggedIn()) {
      // show modal to ask customer if they would like to checkout as guest or login
      showAdaptiveDialog(
          context: context,
          builder: (context) {
            return AlertDialog.adaptive(
              content: Text("Checkout as guest or login to continue".tr())
                  .headingMedium(),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    routeTo(CheckoutConfirmationPage.path);
                  },
                  child: Text("Checkout as guest".tr()),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    // AuthProfileRouteGuard forwards this to the login page so
                    // the customer continues to checkout once signed in.
                    routeTo(AccountLandingPage.path, data: {
                      "redirect": CheckoutConfirmationPage.path.name
                    });
                  },
                  child: Text("Login / Create an account".tr()),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text("Cancel".tr()),
                )
              ],
            );
          });
      return;
    }

    routeTo(CheckoutConfirmationPage.path);
  }

  Future<void> _actionIncrementQuantity(
      {required CartLineItem cartLineItem}) async {
    if (cartLineItem.inventoryPolicy == "deny" &&
        (cartLineItem.quantity! + 1) > cartLineItem.inventoryQuantity!) {
      showToastNotification(
        context,
        title: trans("Cart"),
        description: trans("Maximum stock reached"),
        id: 'warning',
      );
      return;
    }
    await Cart.getInstance
        .updateQuantity(cartLineItem: cartLineItem, incrementQuantity: 1);
    int cartVal = cartLineItem.quantity ?? 1;
    cartLineItem.quantity = (cartVal += 1);
    _cartChanged();
    setState(() {});
  }

  Future<void> _actionDecrementQuantity(
      {required CartLineItem cartLineItem}) async {
    if (cartLineItem.quantity == null) {
      return;
    }
    if (cartLineItem.quantity! - 1 <= 0) {
      return;
    }
    await Cart.getInstance
        .updateQuantity(cartLineItem: cartLineItem, incrementQuantity: -1);
    int cartVal = cartLineItem.quantity ?? 0;
    cartLineItem.quantity = (cartVal -= 1);
    _cartChanged();
    setState(() {});
  }

  Future<void> _actionRemoveItem({required int index}) async {
    await Cart.getInstance.removeCartItemForIndex(index: index);
    if (!mounted) return;
    _cartLines.removeAt(index);
    _cartChanged();
    showToastNotification(
      context,
      title: trans("Updated"),
      description: trans("Item removed"),
      id: 'warning',
    );
    setState(() {});
  }

  Future<void> _clearCart() async {
    await Cart.getInstance.clear();
    if (!mounted) return;
    _cartLines = [];
    _cartChanged();
    showToastNotification(context,
        title: trans("Success"),
        description: trans("Cart cleared"),
        id: 'success');
    setState(() {});
  }

  @override
  Widget view(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text(
          trans("Shopping Cart"),
        ),
        elevation: 1,
        actions: <Widget>[
          InkWell(
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            onTap: _clearCart,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(right: 8),
                child: Text(
                  trans("Clear Cart"),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          )
        ],
        centerTitle: true,
      ),
      body: SafeAreaWidget(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: afterLoad(
                  child: () => _cartLines.isEmpty
                      ? FractionallySizedBox(
                          heightFactor: 0.5,
                          widthFactor: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: <Widget>[
                              Icon(
                                Icons.shopping_cart,
                                size: 100,
                                color: Colors.black45,
                              ),
                              Padding(
                                padding: EdgeInsets.only(top: 10),
                                child: Text(
                                  trans("Empty Basket"),
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              )
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(8),
                          itemCount: _cartLines.length,
                          itemBuilder: (BuildContext context, int index) {
                            CartLineItem cartLineItem = _cartLines[index];
                            return CartItemContainer(
                              cartLineItem: cartLineItem,
                              index: index,
                            );
                          })),
            ),
            Divider(
              color: Colors.black45,
            ),
            FutureWidget<String>(
                future: _total,
                child: (BuildContext context, data) => Padding(
                      padding: EdgeInsets.only(bottom: 15, top: 15),
                      child: TextRowWidget(
                        title: trans("Total"),
                        text: isLoading() ? '' : data,
                      ),
                    ),
                loadingStyle: LoadingStyle.none()),
            Button.primary(
              text: trans("PROCEED TO CHECKOUT"),
              onPressed: _actionProceedToCheckout,
              isLoading: isLocked('checkout'),
            ),
          ],
        ),
      ),
    );
  }
}
