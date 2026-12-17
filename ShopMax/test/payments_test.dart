//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// lib/app/providers/payments/ and lib/bootstrap/paypal/.
//
// The gateway code is the last thing between a tap and a charge, and most of
// it cannot run in a test: Stripe and PayPal open their own native sheets.
// What can be checked is everything around that - that PayPal goes through
// WooSignal (which holds the store's PayPal secret) and never PayPal directly,
// what the app does when WooSignal refuses, the exact options RazorPay is
// handed, and that the example gateway a customer copies still describes APIs
// that exist.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/app/models/payment_type.dart';
import 'package:flutter_app/app/providers/payments/paypal_pay.dart';
import 'package:flutter_app/app/providers/payments/razorpay_pay.dart';
import 'package:flutter_app/app/providers/payments/stripe_pay.dart';
import 'package:flutter_app/bootstrap/env.g.dart';
import 'package:flutter_app/bootstrap/paypal/paypal_service.dart';
import 'package:woosignal_shopify_api/woosignal_shopify_api.dart';
import 'package:flutter_app/config/payment_gateways.dart';

import 'support/fixtures.dart';
import 'test_app.dart';

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
    await mockShopifyApiOffline();
  });

  nySetUp(() async {
    await resetAppState();
  });

  // ==========================================================================
  // The gateway list
  // ==========================================================================

  nyGroup('Payment gateways', () {
    nyTest('each gateway points at the function that actually runs it',
        () async {
      Map<String, Function> expected = {
        "Stripe": stripePay,
        "PayPal": payPalPay,
        "RazorPay": razorPay
      };

      for (PaymentType paymentType in paymentTypeList) {
        expect(paymentType.pay, expected[paymentType.name],
            reason: '${paymentType.name} is wired to the wrong function');
      }
    });

    // R-4: the README used to advertise Cash On Delivery. Nothing implements
    // it, so it must not appear here either.
    nyTest('there is no cash-on-delivery gateway', () async {
      expect(paymentTypeList.map((p) => p.name), isNot(contains(
          "CashOnDelivery")));
    });

    nyTest('every gateway ships the image it names', () async {
      for (PaymentType paymentType in paymentTypeList) {
        expect(File('assets/images/${paymentType.assetImage}').existsSync(),
            isTrue,
            reason: 'assets/images/${paymentType.assetImage} is missing');
      }
    });
  });

  // ==========================================================================
  // PaypalServices
  // ==========================================================================

  /// Answers the Shopify SDK's requests with [reply] (status code and JSON
  /// body), recording each one, then puts the offline mock back.
  List<RequestOptions> payPalReplies(
      (int, dynamic) Function(RequestOptions options) reply) {
    List<RequestOptions> sent = [];
    Dio dio = WooSignalShopify.instance.dio;
    dio.interceptors.clear();
    dio.interceptors
        .add(InterceptorsWrapper(onRequest: (options, handler) async {
      sent.add(options);
      (int, dynamic) answer;
      try {
        answer = reply(options);
      } catch (e) {
        handler.reject(DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
            message: e.toString()));
        return;
      }
      Response response = Response(
          requestOptions: options, statusCode: answer.$1, data: answer.$2);
      if (answer.$1 >= 400) {
        handler.reject(DioException(
            requestOptions: options,
            response: response,
            type: DioExceptionType.badResponse));
        return;
      }
      handler.resolve(response);
    }));
    addTearDown(mockShopifyApiOffline);
    return sent;
  }

  nyGroup('PaypalServices.createPaypalPayment', () {
    nyTest('asks WooSignal, never PayPal, with no PayPal credentials',
        () async {
      List<RequestOptions> sent = payPalReplies((_) => (
            200,
            {
              "status": "200",
              "result": {
                "payment_id": "PAYID-TEST",
                "approval_url": "https://paypal.test/approve",
                "return_url": "https://api.woosignal.com/v3/paypal/return",
                "cancel_url": "https://api.woosignal.com/v3/paypal/cancel",
              }
            }
          ));

      Map result = await PaypalServices().createPaypalPayment([
        {
          "amount": {"total": "25.00", "currency": "GBP"}
        }
      ], note: "Thanks");

      expect(result['error'], isFalse);
      expect(result['paymentId'], "PAYID-TEST");
      expect(result['approvalUrl'], "https://paypal.test/approve");
      expect(result['returnUrl'], "https://api.woosignal.com/v3/paypal/return");
      expect(result['cancelUrl'], "https://api.woosignal.com/v3/paypal/cancel");

      RequestOptions request = sent.single;
      expect(request.uri.host, "api.woosignal.com");
      expect(request.uri.path, "/shopify/v1/paypal/payment");
      expect(request.headers['Authorization'], "Bearer test_app_key");
      expect((request.data as Map)['data'], {
        "transactions": [
          {
            "amount": {"total": "25.00", "currency": "GBP"}
          }
        ],
        "note_to_payer": "Thanks",
      });
    });

    nyTest('reports a refusal from WooSignal without leaking it', () async {
      payPalReplies((_) => (
            403,
            {
              "status": "paypal_disabled",
              "message": "PayPal is not enabled for this store"
            }
          ));

      Map result = await PaypalServices().createPaypalPayment([
        {"amount": {}}
      ]);

      expect(result['error'], isTrue);
      expect(result['message'], "Payment Failed.");
      expect(result['status'], "paypal_disabled");
    });

    nyTest('reports a payment created without an approval link', () async {
      payPalReplies((_) => (200, {"status": "200", "result": {}}));

      Map result = await PaypalServices().createPaypalPayment([
        {"amount": {}}
      ]);

      expect(result['error'], isTrue);
    });

    nyTest('never throws into the checkout when WooSignal is unreachable',
        () async {
      payPalReplies((_) => throw StateError("offline"));

      Map result = await PaypalServices().createPaypalPayment([
        {"amount": {}}
      ]);

      expect(result['error'], isTrue);
      expect(result['message'], "Payment Failed.");
    });
  });

  nyGroup('PaypalServices.executePayment', () {
    nyTest('hands back the executed payment and its sale id', () async {
      List<RequestOptions> sent = payPalReplies((_) => (
            200,
            {
              "status": "200",
              "result": {
                "sale_id": "5TY12345AB678901C",
                "payment": {"id": "PAYID-TEST", "state": "approved"}
              }
            }
          ));

      Map result =
          await PaypalServices().executePayment("PAYID-TEST", "PAYER1");

      expect(result['error'], isFalse);
      expect(result['message'], "Success");
      expect(result['data']['state'], "approved");
      expect(result['saleId'], "5TY12345AB678901C");

      expect(sent.single.uri.path,
          "/shopify/v1/paypal/payment/PAYID-TEST/execute");
      expect((sent.single.data as Map)['data'], {"payer_id": "PAYER1"});
    });

    nyTest('reports a refused capture', () async {
      payPalReplies((_) => (
            502,
            {
              "status": "paypal_error",
              "message": "Payer has not approved payment"
            }
          ));

      Map result =
          await PaypalServices().executePayment("PAYID-TEST", "PAYER1");

      expect(result['error'], isTrue);
      expect(result['message'], "Payment Failed.");
      expect(result['data'], isNull);
    });

    nyTest('never puts a raw exception in the message the customer reads',
        () async {
      payPalReplies((_) => throw StateError("boom"));

      Map result =
          await PaypalServices().executePayment("PAYID-TEST", "PAYER1");

      expect(result['error'], isTrue);
      expect(result['message'], "Payment Failed.");
      expect(result['message'], isNot(contains("Exception")));
    });
  });

  nyGroup('the PayPal credentials', () {
    nyTest('are not in the app at all', () async {
      // Anything in .env is compiled into the app. The PayPal secret lives on
      // WooSignal, which makes the PayPal calls.
      expect(Env.containsKey('PAYPAL_SECRET_KEY'), isFalse);
      expect(Env.containsKey('PAYPAL_CLIENT_ID'), isFalse);
      expect(Env.containsKey('PAYPAL_LIVE_MODE'), isFalse);
    });
  });

  // ==========================================================================
  // RazorPay
  // ==========================================================================

  nyGroup('RazorPay', () {
    late List<Map<dynamic, dynamic>> opened;

    nySetUp(() {
      opened = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('razorpay_flutter'),
              (MethodCall call) async {
        if (call.method == 'open') {
          opened.add(Map<dynamic, dynamic>.from(call.arguments as Map));
        }
        // A result type the plugin does not recognise, so no listener fires
        // and the test stops at the options.
        return {'type': 99, 'data': {}};
      });
    });

    nyTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('razorpay_flutter'), null);
    });

    // RazorPay charges in the smallest currency unit, so the total has to be
    // multiplied by 100 and sent as an integer. Sending 60.0 instead of 6000
    // charges the customer a hundredth of the order.
    nyTest('opens checkout for the total in the smallest currency unit',
        () async {
      await seedCheckout(taxRate: 0, shippingPrice: "10.00");

      await razorPay(null);

      expect(opened.length, 1);
      expect(opened.first['amount'], 6000);
      expect(opened.first['amount'], isA<int>());
    });

    nyTest('names the app and describes the cart', () async {
      await seedCheckout(taxRate: 0, shippingPrice: null, cartLineItems: [
        cartLine(quantity: 2, title: "Difference Engine")
      ]);

      await razorPay(null);

      expect(opened.first['name'], getEnv('APP_NAME'));
      expect(opened.first['description'], "2 x | Difference Engine");
      expect(opened.first['key'], getEnv('RAZORPAY_API_KEY'));
    });

    nyTest('prefills the customer\'s name and email', () async {
      await seedCheckout();

      await razorPay(null);

      Map prefill = opened.first['prefill'];

      expect(prefill['name'], "Ada Lovelace");
      expect(prefill['email'], "ada@example.com");
      expect(prefill['method'], "card");
    });

    nyTest('prefills an empty email rather than a null one', () async {
      await seedCheckout(
          billingAddress: customerAddress(emailAddress: null));

      await razorPay(null);

      expect(opened.first['prefill']['email'], "");
    });
  });

  // ==========================================================================
  // The example gateway a customer copies — R-5
  // ==========================================================================

  nyGroup('example_pay.dart', () {
    late String source;

    nySetUpAll(() {
      source =
          File('lib/app/providers/payments/example_pay.dart').readAsStringSync();
    });

    // It used to build a bare `ShopifyOrder()` - no line items, no addresses,
    // no total - so a customer following it created empty orders in Shopify.
    nyTest('builds a real order rather than an empty one', () async {
      expect(source, contains('buildOrderShopify(markPaid: true)'));
      expect(source, isNot(contains('ShopifyOrder orderShopify = ShopifyOrder()')));
    });

    // Without this the checkout pages stay on the stack behind the status
    // page, and a back swipe returns the customer to a checkout they have
    // already paid for. All three real gateways pass it.
    nyTest('clears the checkout off the stack after payment', () async {
      expect(source, contains('NavigationType.pushAndForgetAll'));
    });

    // The header documented two APIs that the v7 migration deleted.
    nyTest('documents only APIs that still exist', () async {
      expect(source, isNot(contains('reloadState')));
      expect(source, isNot(contains('await checkout(taxRate')));
    });

    nyTest('shows the customer something when the order fails', () async {
      expect(source, contains("id: 'warning'"));
    });
  });

  // ==========================================================================
  // Error toasts — R-10
  // ==========================================================================

  nyGroup('Gateway toasts', () {
    // showToastNotification defaults to id 'success', which renders a green
    // tick. Every error and cancel toast in the gateways has to name its own
    // id, or "something went wrong" is shown as though it went right.
    nyTest('no toast in a payment gateway falls back to the success style',
        () async {
      for (String path in [
        'lib/app/providers/payments/paypal_pay.dart',
        'lib/app/providers/payments/stripe_pay.dart',
        'lib/app/providers/payments/razorpay_pay.dart',
        'lib/app/providers/payments/example_pay.dart',
        'lib/resources/pages/no_connection_page.dart'
      ]) {
        String source = File(path).readAsStringSync();
        int calls = 'showToastNotification('.allMatches(source).length;
        int withId = RegExp(r"id: '(success|warning|info|danger)'")
            .allMatches(source)
            .length;

        expect(withId, greaterThanOrEqualTo(calls),
            reason: '$path has $calls toasts but only $withId carry an id');
      }
    });
  });
}
