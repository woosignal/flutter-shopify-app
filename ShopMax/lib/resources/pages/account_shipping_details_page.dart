//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_customer_address_updated.dart'
    as auth_customer_address_updated;
import '/app/models/billing_details.dart';
import '/app/models/checkout_session.dart';
import '/app/models/customer_address.dart';
import '/app/models/customer_country.dart';
import '/app/models/default_shipping.dart';
import '/resources/pages/customer_countries_page.dart';
import '/bootstrap/helpers.dart';
import '/resources/widgets/app_loader_widget.dart';
import '/resources/widgets/buttons/buttons.dart';
import '/resources/widgets/customer_address_input.dart';
import '/resources/widgets/safearea_widget.dart';
import '/resources/widgets/switch_address_tab.dart';
import '/resources/widgets/woosignal_ui.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_customer_info.dart';
import '/bootstrap/extensions.dart';

class AccountShippingDetailsPage extends NyStatefulWidget {
  static RouteView path =
      ("/account-shipping-details", (_) => AccountShippingDetailsPage());

  AccountShippingDetailsPage({super.key})
      : super(child: () => _AccountShippingDetailsPageState());
}

class _AccountShippingDetailsPageState
    extends NyPage<AccountShippingDetailsPage> {
  _AccountShippingDetailsPageState();

  int activeTabIndex = 0;

  // TEXT CONTROLLERS
  final TextEditingController
      // billing
      _txtBillingFirstName = TextEditingController(),
      _txtBillingLastName = TextEditingController(),
      _txtBillingAddressLine = TextEditingController(),
      _txtBillingCity = TextEditingController(),
      _txtBillingPostalCode = TextEditingController(),
      _txtBillingEmailAddress = TextEditingController(),
      _txtBillingPhoneNumber = TextEditingController(),
      // shipping
      _txtShippingFirstName = TextEditingController(),
      _txtShippingLastName = TextEditingController(),
      _txtShippingAddressLine = TextEditingController(),
      _txtShippingCity = TextEditingController(),
      _txtShippingPostalCode = TextEditingController();

  CustomerCountry? _billingCountry, _shippingCountry;

  Widget? activeTab;

  Widget tabShippingDetails() => CustomerAddressInput(
      txtControllerFirstName: _txtShippingFirstName,
      txtControllerLastName: _txtShippingLastName,
      txtControllerAddressLine: _txtShippingAddressLine,
      txtControllerCity: _txtShippingCity,
      txtControllerPostalCode: _txtShippingPostalCode,
      customerCountry: _shippingCountry,
      onTapCountry: () => _navigateToSelectCountry(type: "shipping"));

  Widget tabBillingDetails() => CustomerAddressInput(
        txtControllerFirstName: _txtBillingFirstName,
        txtControllerLastName: _txtBillingLastName,
        txtControllerAddressLine: _txtBillingAddressLine,
        txtControllerCity: _txtBillingCity,
        txtControllerPostalCode: _txtBillingPostalCode,
        txtControllerEmailAddress: _txtBillingEmailAddress,
        txtControllerPhoneNumber: _txtBillingPhoneNumber,
        customerCountry: _billingCountry,
        onTapCountry: () => _navigateToSelectCountry(type: "billing"),
      );

  @override
  get init => () async {
        await _fetchUserDetails();
      };

  void _setFieldsFromCustomerAddress(CustomerAddress? customerAddress,
      {required String type}) {
    assert(type != "");
    if (customerAddress == null) {
      return;
    }
    _setFields(
      firstName: customerAddress.firstName,
      lastName: customerAddress.lastName,
      addressLine: customerAddress.addressLine,
      city: customerAddress.city,
      postalCode: customerAddress.postalCode,
      emailAddress: customerAddress.emailAddress,
      phoneNumber: customerAddress.phoneNumber,
      customerCountry: customerAddress.customerCountry,
      type: type,
    );
  }

  void _setFields(
      {required String? firstName,
      required String? lastName,
      required String? addressLine,
      required String? city,
      required String? postalCode,
      required String? emailAddress,
      required String? phoneNumber,
      required CustomerCountry? customerCountry,
      String? type}) {
    if (type == "billing") {
      _txtBillingFirstName.text = firstName ?? "";
      _txtBillingLastName.text = lastName ?? "";
      _txtBillingAddressLine.text = addressLine ?? "";
      _txtBillingCity.text = city ?? "";
      _txtBillingPostalCode.text = postalCode ?? "";
      _txtBillingPhoneNumber.text = phoneNumber ?? "";
      _txtBillingEmailAddress.text = emailAddress ?? "";
      _billingCountry = customerCountry;
    } else if (type == "shipping") {
      _txtShippingFirstName.text = firstName ?? "";
      _txtShippingLastName.text = lastName ?? "";
      _txtShippingAddressLine.text = addressLine ?? "";
      _txtShippingCity.text = city ?? "";
      _txtShippingPostalCode.text = postalCode ?? "";
      _shippingCountry = customerCountry;
    }
  }

  @override
  Widget view(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text(
          trans("Billing & Shipping Details"),
        ),
        centerTitle: true,
      ),
      body: SafeAreaWidget(
        child: afterLoad(
            loading: AppLoaderWidget(),
            child: () => GestureDetector(
                onTap: () => FocusScope.of(context).requestFocus(FocusNode()),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Container(
                            margin: EdgeInsets.symmetric(vertical: 0),
                            height: 60,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: <Widget>[
                                Padding(
                                  padding: EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: <Widget>[
                                      SwitchAddressTab(
                                          title: trans("Billing Details"),
                                          currentTabIndex: activeTabIndex,
                                          type: "billing",
                                          onTapAction: () => setState(() {
                                                activeTabIndex = 0;
                                                activeTab = tabBillingDetails();
                                              })),
                                      SwitchAddressTab(
                                          title: trans("Shipping Address"),
                                          currentTabIndex: activeTabIndex,
                                          type: "shipping",
                                          onTapAction: () => setState(() {
                                                activeTabIndex = 1;
                                                activeTab =
                                                    tabShippingDetails();
                                              })),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Container(
                                decoration: BoxDecoration(
                                  color: context.color.container.background,
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: (Theme.of(context).brightness ==
                                          Brightness.light)
                                      ? wsBoxShadow()
                                      : null,
                                ),
                                padding:
                                    EdgeInsets.only(left: 8, right: 8, top: 8),
                                margin: EdgeInsets.only(top: 8),
                                child: (activeTab ?? tabBillingDetails())),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      margin: EdgeInsets.only(top: 16),
                      height: 160,
                      child: Column(
                        children: <Widget>[
                          Button.primary(
                            text: trans("USE DETAILS"),
                            onPressed: _useDetailsTapped,
                            isLoading: isLocked('update_details'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
      ),
    );
  }

  Future<void> _useDetailsTapped() async {
    String billingEmail = _txtBillingEmailAddress.text;

    // check() calls onSuccess without awaiting it (ny_base_state.dart), so a
    // lockRelease wrapped around check() would release before the request ran.
    // Validate first, then lock the request itself, so that
    // isLocked('update_details') is live and the button cannot be
    // double-submitted.
    bool isValid = check((validators) {
      validators.add(FormValidator.email(
              message: trans("Please enter a valid shipping email"))
          .that(billingEmail, "Billing email address"));
    }, onValidationError: (_) {
      showToastSorry(
          description: trans("Please enter a valid shipping email"));
    }).isValid;
    if (!isValid) return;

    await lockRelease('update_details', perform: () async {
      CustomerAddress userBillingAddress = _setCustomerAddress(
            firstName: _txtBillingFirstName.text,
            lastName: _txtBillingLastName.text,
            addressLine: _txtBillingAddressLine.text,
            city: _txtBillingCity.text,
            postalCode: _txtBillingPostalCode.text,
            phoneNumber: _txtBillingPhoneNumber.text,
            emailAddress: _txtBillingEmailAddress.text.trim(),
            customerCountry: _billingCountry,
          ),
          userShippingAddress = _setCustomerAddress(
            firstName: _txtShippingFirstName.text,
            lastName: _txtShippingLastName.text,
            addressLine: _txtShippingAddressLine.text,
            city: _txtShippingCity.text,
            postalCode: _txtShippingPostalCode.text,
            customerCountry: _shippingCountry,
          );

      auth_customer_address_updated.AuthCustomerAddressUpdated?
          authCustomerAddressUpdated =
          await appWooSignalShopify((api) => api.authCustomerUpdateAddress(
                address1: _txtBillingAddressLine.text,
                city: _txtBillingCity.text,
                country: _billingCountry?.name,
                firstName: _txtBillingFirstName.text,
                lastName: _txtBillingLastName.text,
                phone: _txtBillingPhoneNumber.text,
                zip: _txtBillingPostalCode.text,
              ));

      if (authCustomerAddressUpdated == null) {
        showToastWarning(description: trans("Something went wrong"));
        return;
      }

      if (authCustomerAddressUpdated.isSuccessful() == false) {
        showToastWarning(description: trans("Something went wrong"));
        return;
      }

      // Keep the local checkout session in step with the address that was
      // just saved remotely, the same way checkout_details_page does.
      // The session only exists once the customer has been through the
      // cart, so it is created here when they came from the account menu.
      CheckoutSession.getInstance.billingDetails ??= BillingDetails();
      CheckoutSession.getInstance.billingDetails!.billingAddress =
          userBillingAddress;
      CheckoutSession.getInstance.billingDetails!.shippingAddress =
          userShippingAddress;

      if (!mounted) return;
      showToastNotification(context,
          title: trans("Success"),
          description: trans("Account updated"),
          id: 'success');
    });
  }

  CustomerAddress _setCustomerAddress(
      {required String firstName,
      required String lastName,
      required String addressLine,
      required String city,
      required String postalCode,
      String? emailAddress,
      String? phoneNumber,
      required CustomerCountry? customerCountry}) {
    CustomerAddress customerShippingAddress = CustomerAddress();
    customerShippingAddress.firstName = firstName;
    customerShippingAddress.lastName = lastName;
    customerShippingAddress.addressLine = addressLine;
    customerShippingAddress.city = city;
    customerShippingAddress.postalCode = postalCode;
    if (phoneNumber != null && phoneNumber != "") {
      customerShippingAddress.phoneNumber = phoneNumber;
    }
    customerShippingAddress.customerCountry = customerCountry;
    customerShippingAddress.emailAddress = emailAddress;
    return customerShippingAddress;
  }

  void _navigateToSelectCountry({required String type}) {
    routeTo(CustomerCountriesPage.path, onPop: (value) {
      if (value == null) {
        return;
      }

      if (type == "billing") {
        _billingCountry = CustomerCountry.fromDefaultShipping(
            defaultShipping: value as DefaultShipping);
        activeTab = tabBillingDetails();
      } else if (type == "shipping") {
        _shippingCountry = CustomerCountry.fromDefaultShipping(
            defaultShipping: value as DefaultShipping);
        activeTab = tabShippingDetails();
      }
      setState(() {});
    });
  }

  Future<void> _fetchUserDetails() async {
    AuthCustomerInfo? authCustomerInfo =
        await appWooSignalShopify((api) => api.authCustomer());
    if (!mounted) return;

    if (authCustomerInfo == null) {
      showToastNotification(
        context,
        title: trans("Oops!"),
        description: trans("Something went wrong"),
        id: 'danger',
      );
      pop();
      return;
    }

    BillingDetails billingDetails =
        await billingDetailsFromShopifyCustomerInfoResponse(authCustomerInfo);

    _setFieldsFromCustomerAddress(billingDetails.shippingAddress,
        type: "shipping");
    _setFieldsFromCustomerAddress(billingDetails.billingAddress,
        type: "billing");

    setState(() {});
  }
}
