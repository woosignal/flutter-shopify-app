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

import '/bootstrap/data/order_shopify.dart';
import '/bootstrap/helpers.dart';
import '/resources/pages/checkout_status_page.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/order_created_response.dart';
import 'package:woosignal_shopify_api/models/shopify_order.dart';

// SHOW AND HIDE THE CHECKOUT CONFIRMATION PAGE'S FULL LOADER
// stateAction("reload", state: CheckoutConfirmationPage.path, data: true);
// stateAction("reload", state: CheckoutConfirmationPage.path, data: false);

// ORDER HELPER
// buildOrderShopify() READS THE CART AND THE CHECKOUT SESSION AND RETURNS A
// ShopifyOrder WITH THE LINE ITEMS, ADDRESSES, SHIPPING LINE AND TAX SET.
// PASS markPaid: true ONCE YOU HAVE TAKEN THE MONEY.
// ShopifyOrder orderShopify = await buildOrderShopify(markPaid: true);

// TO USE A PAYMENT GATEWAY, FIRST OPEN /config/payment_gateways.dart.
// THEN ADD A NEW PAYMENT LIKE IN THE BELOW EXAMPLE
//
// addPayment(
//     id: 6,
//     name: "My Payment",
//     description: trans("Debit or Credit Card"),
//     assetImage: "payment_logo.png",  E.g. assets/images/payment_logo.png
//     pay: examplePay,
//   ),

Future<void> examplePay(dynamic context) async {
  // HANDLE YOUR PAYMENT INTEGRATION HERE
  // ...
  // ...
  // ...
  // THEN ON SUCCESS OF A PAYMENT YOU CAN DO SOMETHING SIMILAR BELOW

  // CREATES ORDER MODEL FROM THE CART + CHECKOUT SESSION
  ShopifyOrder orderShopify = await buildOrderShopify(markPaid: true);

  // CREATES ORDER IN Shopify
  OrderCreatedResponse? orderCreatedResponse =
      await (appWooSignalShopify((api) => api.createOrder(orderShopify)));

  // CHECK IF ORDER IS NULL
  if (orderCreatedResponse == null) {
    showToastNotification(
      context,
      title: trans("Error"),
      description: trans("Something went wrong, please contact our store"),
      id: 'warning',
    );
    // stateAction("reload", state: CheckoutConfirmationPage.path, data: false);
    return;
  }

  routeTo(CheckoutStatusPage.path,
      navigationType: NavigationType.pushAndForgetAll,
      data: orderCreatedResponse);
}
