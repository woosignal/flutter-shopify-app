//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import '/bootstrap/helpers.dart';
import 'account_landing_page.dart';
import '/resources/widgets/buttons/buttons.dart';
import '/resources/widgets/woosignal_ui.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_customer_info.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_customer_updated_response.dart';

class AccountProfileUpdatePage extends NyStatefulWidget {
  static RouteView path =
      ("/account-update", (_) => AccountProfileUpdatePage());

  AccountProfileUpdatePage({super.key})
      : super(child: () => _AccountProfileUpdatePageState());
}

class _AccountProfileUpdatePageState extends NyPage<AccountProfileUpdatePage> {
  final TextEditingController _tfFirstName = TextEditingController(),
      _tfLastName = TextEditingController();

  @override
  get init => () async {
        await _fetchUserDetails();
      };

  @override
  LoadingStyle loadingStyle = LoadingStyle.skeletonizer(
      child: Scaffold(
    appBar: AppBar(
      title: Text(
        trans("Update Details"),
        style: TextStyle(
          fontSize: 20,
        ),
      ),
      centerTitle: true,
      elevation: 1,
    ),
    body: SafeArea(
      child: Column(
        children: <Widget>[
          Expanded(
            child: Container(
              margin: EdgeInsets.all(8),
              padding: EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: <Widget>[
                  Flexible(
                    child: Row(
                      children: <Widget>[
                        Flexible(child: Container()),
                        Flexible(child: Container()),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: 5),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: 10),
                  ),
                  Button.primary(
                    text: trans("Update Details"),
                  )
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  ));

  Future<void> _fetchUserDetails() async {
    AuthCustomerInfo? authCustomerInfo =
        await appWooSignalShopify((api) => api.authCustomer());
    _tfFirstName.text = authCustomerInfo?.firstName ?? "";
    _tfLastName.text = authCustomerInfo?.lastName ?? "";
  }

  @override
  Widget view(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          trans("Update Details"),
          style: TextStyle(
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        elevation: 1,
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: Container(
                margin: EdgeInsets.all(8),
                padding: EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: <Widget>[
                    Flexible(
                      child: Row(
                        children: <Widget>[
                          Flexible(
                            child: TextEditingRow(
                              heading: trans("First Name"),
                              controller: _tfFirstName,
                              keyboardType: TextInputType.text,
                            ),
                          ),
                          Flexible(
                            child: TextEditingRow(
                              heading: trans("Last Name"),
                              controller: _tfLastName,
                              keyboardType: TextInputType.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(top: 5),
                    ),
                    Padding(
                      padding: EdgeInsets.only(top: 10),
                    ),
                    Button.primary(
                      text: trans("Update Details"),
                      isLoading: isLocked('update_details'),
                      onPressed: _updateDetails,
                    )
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _updateDetails() async {
    String firstName = _tfFirstName.text;
    String lastName = _tfLastName.text;

    // check() calls onSuccess without awaiting it (ny_base_state.dart), so a
    // lockRelease wrapped around check() would release before the request ran.
    // Validate first, then lock the request itself, so that
    // isLocked('update_details') is live and the button cannot be
    // double-submitted.
    bool isValid = check((validators) {
      validators.add(FormValidator.notEmpty().that(firstName, "First name"));
      validators.add(FormValidator.notEmpty().that(lastName, "Last name"));
    }, onValidationError: (_) {
      showToastSorry(description: trans("Please check your details"));
    }).isValid;
    if (!isValid) return;

    await lockRelease('update_details', perform: () async {
      AuthCustomerUpdateResponse? authCustomerUpdateResponse =
          await appWooSignalShopify((api) => api.authCustomerUpdate(
              firstName: firstName, lastName: lastName));

      if (authCustomerUpdateResponse == null) {
        showToastOops(description: 'Failed to update account');
        return;
      }

      if (authCustomerUpdateResponse.status != 200) {
        showToastOops(description: 'Failed to update account');
        return;
      }

      stateAction("refresh", state: AccountLandingPage.path);

      if (!mounted) return;
      showToastNotification(context,
          title: trans("Success"),
          description: trans("Account updated"),
          id: 'success');
      pop();
    });
  }
}
