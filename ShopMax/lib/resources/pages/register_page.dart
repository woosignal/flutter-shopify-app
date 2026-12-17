//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import '/app/forms/register_form.dart';
import '/app/events/login_event.dart';
import '/bootstrap/app_helper.dart';
import '/bootstrap/helpers.dart';
import '/resources/pages/home_page.dart';
import '/resources/pages/login_page.dart';
import '/resources/widgets/buttons/buttons.dart';
import '/resources/widgets/safearea_widget.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_user.dart';
import 'package:woosignal_shopify_api/models/response/woosignal_app.dart';

class RegisterPage extends NyStatefulWidget {
  static RouteView path = ("/register", (_) => RegisterPage());

  RegisterPage({super.key}) : super(child: () => _RegisterPageState());
}

class _RegisterPageState extends NyPage<RegisterPage> {
  final WooSignalApp? _wooSignalApp = AppHelper.instance.shopifyAppConfig;

  /// Where the customer lands after registering. Forwarded by [LoginPage],
  /// which gets it from [AuthProfileRouteGuard].
  String get redirectTo {
    dynamic routeData = data();
    if (routeData is Map && routeData["redirect"] is String) {
      return routeData["redirect"];
    }
    return HomePage.path.name;
  }

  @override
  Widget view(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(trans("Register")),
        centerTitle: true,
      ),
      resizeToAvoidBottomInset: false,
      body: SafeAreaWidget(
        child: RegisterForm(
          footer: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            Padding(
              padding: EdgeInsets.only(top: 10),
              child: Button.primary(
                text: trans("Sign up"),
                isLoading: isLocked('register_user'),
                onPressed: _signUpTapped,
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: InkWell(
                onTap: _viewTOSModal,
                child: RichText(
                  text: TextSpan(
                    text:
                        '${trans("By tapping \"Register\" you agree to ")} ${AppHelper.instance.shopifyAppConfig?.appName!}\'s ',
                    children: <TextSpan>[
                      TextSpan(
                          text: trans("terms and conditions"),
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      TextSpan(text: '  ${trans("and")}  '),
                      TextSpan(
                          text: trans("privacy policy"),
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                    style: TextStyle(
                        color:
                            (Theme.of(context).brightness == Brightness.light)
                                ? Colors.black45
                                : Colors.white70),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }

  Future<void> _signUpTapped() async {
    // The lock lives inside onSuccess: the form submit is fire-and-forget,
    // so locking around it would release before the request is made.
    RegisterForm.actions.submit(onSuccess: (data) async {
      await lockRelease('register_user', perform: () async {
        String email = data['email'],
            password = data['password'],
            firstName = data['first_name'];

        if (email.isNotEmpty) {
          email = email.trim();
        }

        AuthCustomer? authCustomer =
            await appWooSignalShopify((api) => api.authCustomerRegister(
                  email: email,
                  password: password,
                  loginUser: true,
                ));

        if (authCustomer == null) {
          showToastOops(
              description: "Please check your details and try again".tr());
          return;
        }

        event<LoginEvent>(data: {'authCustomer': authCustomer});

        if (!mounted) return;
        showToastNotification(context,
            title: "${trans("Hello")} $firstName",
            description: trans("you're now logged in"),
            id: 'success');

        routeTo(redirectTo,
            navigationType: NavigationType.pushAndRemoveUntil,
            removeUntilPredicate: LoginPage.authPagesRemoved);
      });
    });
  }

  Future<void> _viewTOSModal() async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(trans("Actions")),
        content: Text(trans("View Terms and Conditions or Privacy policy")),
        actions: <Widget>[
          MaterialButton(
            onPressed: _viewTermsConditions,
            child: Text(trans("Terms and Conditions")),
          ),
          MaterialButton(
            onPressed: _viewPrivacyPolicy,
            child: Text(trans("Privacy Policy")),
          ),
          Divider(),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: Text("Close".tr()),
          ),
        ],
      ),
    );
  }

  void _viewTermsConditions() {
    Navigator.pop(context);
    openBrowserTab(url: _wooSignalApp!.appTermsLink!);
  }

  void _viewPrivacyPolicy() {
    Navigator.pop(context);
    openBrowserTab(url: _wooSignalApp!.appPrivacyLink!);
  }
}
