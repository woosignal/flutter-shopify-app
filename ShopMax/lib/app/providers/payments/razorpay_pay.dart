//
//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//

import 'package:nylo_framework/nylo_framework.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:woosignal_shopify_api/models/response/order_created_response.dart';
import 'package:woosignal_shopify_api/models/shopify_order.dart';

import '/bootstrap/data/order_shopify.dart';
import '/bootstrap/helpers.dart';
import '/resources/pages/checkout_confirmation_page.dart';
import '/resources/pages/checkout_status_page.dart';

Future<void> razorPay(dynamic context) async {
  Razorpay razorpay = Razorpay();

  razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS,
      (PaymentSuccessResponse response) async {
    razorpay.clear();
    ShopifyOrder orderShopify = await buildOrderShopify(markPaid: true);
    OrderCreatedResponse? order =
        await (appWooSignalShopify((api) => api.createOrder(orderShopify)));

    if (order == null) {
      showToastNotification(
        context,
        title: trans("Error"),
        description: trans("Something went wrong, please contact our store"),
        id: 'warning',
      );
      stateAction("reload", state: CheckoutConfirmationPage.path,
          data: false);
      return;
    }
    routeTo(CheckoutStatusPage.path,
        navigationType: NavigationType.pushAndForgetAll, data: order);
  });

  razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse response) {
    razorpay.clear();
    showToastNotification(context,
        title: trans("Error"),
        description: response.message ?? "",
        id: 'warning');
    stateAction("reload", state: CheckoutConfirmationPage.path,
        data: false);
  });

  razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET,
      (ExternalWalletResponse response) {
    // The customer left for an external wallet app, so this checkout is over
    // as far as the app is concerned - drop the loader and say so.
    razorpay.clear();
    NyLogger.info("RazorPay external wallet: ${response.walletName}");
    showToastNotification(context,
        title: trans("Processing Payment"),
        description: trans("Continue your payment in your wallet app"),
        id: 'info');
    stateAction("reload",
        state: CheckoutConfirmationPage.path, data: false);
  });

  // CHECKOUT HELPER
  await checkoutShopify((total, billingDetails, cart) async {
    Map<String, dynamic> options = {
      'key': getEnv('RAZORPAY_API_KEY'),
      'amount': (double.parse(total) * 100).toInt(),
      'name': getEnv('APP_NAME'),
      'description': await cart.cartShortDesc(),
      'prefill': {
        // `||` here was always true, so a checkout with no name on it
        // prefilled RazorPay with the literal "null null".
        "name": [
          billingDetails!.billingAddress?.firstName,
          billingDetails.billingAddress?.lastName
        ].where((t) => t != null && t != "").toList().join(" "),
        "method": "card",
        'email': billingDetails.billingAddress?.emailAddress ?? ""
      }
    };

    stateAction("reload", state: CheckoutConfirmationPage.path,
        data: true);

    razorpay.open(options);
  });
}
