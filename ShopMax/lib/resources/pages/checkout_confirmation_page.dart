//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '/app/models/cart.dart';
import '/app/models/checkout_session.dart';
import '/app/models/payment_type.dart';
import '/bootstrap/app_helper.dart';
import '/bootstrap/helpers.dart';
import '/resources/widgets/app_loader_widget.dart';
import '/resources/widgets/buttons/buttons.dart';
import '/resources/widgets/checkout_payment_type_widget.dart';
import '/resources/widgets/checkout_shipping_type_widget.dart';
import '/resources/widgets/checkout_store_heading_widget.dart';
import '/resources/widgets/checkout_user_details_widget.dart';
import '/resources/widgets/safearea_widget.dart';
import '/resources/widgets/woosignal_ui.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/woosignal_app.dart';
import '/bootstrap/extensions.dart';

class CheckoutConfirmationPage extends NyStatefulWidget {
  static RouteView path = ("/checkout", (_) => CheckoutConfirmationPage());

  CheckoutConfirmationPage({super.key})
      : super(child: () => _CheckoutConfirmationPageState());
}

class _CheckoutConfirmationPageState extends NyPage<CheckoutConfirmationPage> {
  final WooSignalApp? _wooSignalApp = AppHelper.instance.shopifyAppConfig;

  // The order summary amounts. Re-read on "refresh", which the details,
  // payment and shipping pickers fire when they close, rather than on every
  // build - that blanked the rows whenever the page redrew, e.g. each time the
  // payment lock toggled.
  late Future<String> _subtotal =
      Cart.getInstance.getSubtotal(withFormat: true);
  late Future<String> _taxAmount = Cart.getInstance.taxAmount();
  late Future<String> _total =
      CheckoutSession.getInstance.total(withFormat: true);

  @override
  bool get stateManaged => true;

  @override
  Map<String, Function> get stateActions => {
        "reload": (show) => setLoading(show == true, name: _paymentLoader),
        "refresh": () => setState(() {
              _subtotal = Cart.getInstance.getSubtotal(withFormat: true);
              _taxAmount = Cart.getInstance.taxAmount();
              _total = CheckoutSession.getInstance.total(withFormat: true);
            }),
      };

  /// Loader shown while a payment gateway is working.
  static const String _paymentLoader = 'payment_processing';

  @override
  get init => () async {
        CheckoutSession.getInstance.coupon = null;
        List<PaymentType?> paymentTypes = await getShopifyPaymentTypes();

        if (CheckoutSession.getInstance.paymentType == null &&
            paymentTypes.isNotEmpty) {
          CheckoutSession.getInstance.paymentType = paymentTypes.firstWhere(
              (paymentType) => paymentType?.id == 1,
              orElse: () => paymentTypes.first);
        }
      };

  @override
  Widget view(BuildContext context) {
    CheckoutSession checkoutSession = CheckoutSession.getInstance;

    if (isLoading(name: _paymentLoader)) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              AppLoaderWidget(),
              Padding(
                padding: const EdgeInsets.only(top: 15),
                child: Text(
                  "${trans("One moment")}...",
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              )
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(trans("Checkout")),
            Text(_wooSignalApp?.appName ?? getEnv('APP_NAME')).bodySmall(),
          ],
        ),
        centerTitle: false,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios),
          onPressed: () {
            CheckoutSession.getInstance.coupon = null;
            Navigator.pop(context);
          },
        ),
      ),
      resizeToAvoidBottomInset: false,
      body: SafeAreaWidget(
        child: Container(
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              ListView(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                children: [
                  CheckoutStoreHeadingWidget(),
                  CheckoutUserDetailsWidget(
                    context: context,
                    checkoutSession: checkoutSession,
                  ),
                  CheckoutPaymentTypeWidget(
                    context: context,
                    checkoutSession: checkoutSession,
                  ),
                  CheckoutShippingTypeWidget(
                    context: context,
                    checkoutSession: checkoutSession,
                    wooSignalApp: _wooSignalApp,
                  ),
                  Container(
                    decoration: BoxDecoration(
                      boxShadow: wsBoxShadow(),
                      color: Colors.white,
                    ),
                    padding: EdgeInsets.symmetric(vertical: 16),
                    margin: EdgeInsets.only(top: 20),
                    child: Column(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Row(
                            children: [
                              Icon(Icons.receipt),
                              Padding(
                                padding: EdgeInsets.only(right: 8),
                              ),
                              Text(trans("Order Summary")).fontWeightBold()
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Padding(padding: EdgeInsets.only(top: 16)),
                            ShopifyCheckoutSubtotal(
                              title: trans("Subtotal"),
                              subtotal: _subtotal,
                            ),
                            CheckoutMetaLine(
                              title: trans("Shipping fee"),
                              amount: CheckoutSession
                                          .getInstance.shippingType ==
                                      null
                                  ? trans("Select shipping")
                                  : CheckoutSession.getInstance.shippingType!
                                      .getTotal(withFormatting: true),
                            ),
                            ShopifyCheckoutTaxTotal(taxAmount: _taxAmount),
                            Padding(
                                padding:
                                    EdgeInsets.only(top: 8, left: 8, right: 8)),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: RichText(
                                textAlign: TextAlign.left,
                                text: TextSpan(
                                  text:
                                      '${trans('By completing this order, I agree to all')} ',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall!
                                      .copyWith(
                                        fontSize: 12,
                                      ),
                                  children: <TextSpan>[
                                    TextSpan(
                                      recognizer: TapGestureRecognizer()
                                        ..onTap = _openTermsLink,
                                      text: trans("Terms and conditions")
                                          .toLowerCase(),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                            color: context.color.general
                                                .primaryAccent,
                                            fontSize: 12,
                                          ),
                                    ),
                                    TextSpan(
                                      text: ".",
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall!
                                          .copyWith(
                                            color: Colors.black87,
                                            fontSize: 12,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                ],
              ),
              Container(
                decoration:
                    BoxDecoration(borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    ShopifyCheckoutTotal(title: trans("Total"), total: _total),
                    Padding(padding: EdgeInsets.only(bottom: 8)),
                    Button.primary(
                      text: isLocked('payment')
                          ? "${trans("PROCESSING")}..."
                          : trans("CHECKOUT"),
                      // Deliberately not `async`: the page's own 'payment'
                      // lock already drives the label, and letting the button
                      // lock itself as well would hide that label behind the
                      // in-button loader.
                      onPressed: () {
                        lockRelease('payment', perform: () async {
                          await _handleCheckout();
                        });
                      },
                    ),
                  ],
                ),
              )
            ],
          ).expanded(),
        ),
      ),
    );
  }

  Future<void> _openTermsLink() => openBrowserTab(
      url: AppHelper.instance.shopifyAppConfig?.appTermsLink ?? "");

  Future<void> _handleCheckout() async {
    CheckoutSession checkoutSession = CheckoutSession.getInstance;
    if (checkoutSession.billingDetails!.billingAddress == null) {
      showToastNotification(
        context,
        title: trans("Oops"),
        description:
            trans("Please select add your billing/shipping address to proceed"),
        id: 'warning',
      );
      return;
    }

    if (checkoutSession.billingDetails?.billingAddress?.hasMissingFields() ??
        true) {
      showToastNotification(
        context,
        title: trans("Oops"),
        description: trans("Your billing/shipping details are incomplete"),
        id: 'warning',
      );
      return;
    }

    if (!(_wooSignalApp?.disableShipping ?? false) &&
        checkoutSession.shippingType == null) {
      showToastNotification(
        context,
        title: trans("Oops"),
        description: trans("Please select a shipping method to proceed"),
        id: 'warning',
      );
      return;
    }

    if (checkoutSession.paymentType == null) {
      showToastNotification(
        context,
        title: trans("Oops"),
        description: trans("Please select a payment method to proceed"),
        id: 'warning',
      );
      return;
    }

    bool appStatus = await (appWooSignalShopify((api) => api.checkAppStatus()));
    if (!mounted) return;

    if (!appStatus) {
      showToastNotification(context,
          title: trans("Sorry"),
          description: trans("Retry later"),
          id: 'info',
          duration: Duration(seconds: 3));
      return;
    }

    try {
      await checkoutSession.paymentType!.pay(context);
    } on Exception catch (e) {
      NyLogger.debug(e.toString());
    }
  }
}
