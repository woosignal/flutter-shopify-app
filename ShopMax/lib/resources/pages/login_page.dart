//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import '/app/forms/login_form.dart';
import '/resources/widgets/buttons/buttons.dart';
import '/app/events/login_event.dart';
import 'forgot_password_page.dart';
import '/bootstrap/helpers.dart';
import '/resources/pages/home_page.dart';
import '/resources/pages/register_page.dart';
import '/resources/widgets/woosignal_ui.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_user.dart';
import '/bootstrap/extensions.dart';

class LoginPage extends NyStatefulWidget {
  static RouteView path = ("/login", (_) => LoginPage());

  /// Predicate for [NavigationType.pushAndRemoveUntil]: clears the login and
  /// register pages off the stack, so a customer who signs in lands on their
  /// destination with the page they came from still underneath it.
  static bool authPagesRemoved(Route<dynamic> route) =>
      route.settings.name != path.name &&
      route.settings.name != RegisterPage.path.name;

  LoginPage({super.key}) : super(child: () => _LoginPageState());
}

class _LoginPageState extends NyPage<LoginPage> {
  /// Route data set by [AuthProfileRouteGuard].
  Map get _routeData {
    dynamic routeData = data();
    return routeData is Map ? routeData : {};
  }

  bool get showBackButton => _routeData["showBackButton"] == true;

  /// Where the customer lands after signing in.
  String get redirectTo {
    dynamic redirect = _routeData["redirect"];
    return redirect is String ? redirect : HomePage.path.name;
  }

  @override
  Widget view(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            StoreLogo(height: 100),
            Container(
              height: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: (Theme.of(context).brightness == Brightness.light)
                    ? wsBoxShadow()
                    : null,
                color: context.color.container.background,
              ),
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(horizontal: 8),
              margin: EdgeInsets.symmetric(horizontal: 16),
              child: LoginForm(
                footer: Button.primary(text: trans("Login"), submitForm: (
                  LoginForm.actions.formName,
                  (data) async {
                    await _loginUser(data['email'], data['password']);
                  }
                )),
              ),
            ),
            Expanded(child: Container()),
            TextButton(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.account_circle,
                    color: (Theme.of(context).brightness == Brightness.light)
                        ? Colors.black38
                        : Colors.white70,
                  ),
                  Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: Text(
                      trans("Create an account"),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  )
                ],
              ),
              onPressed: () =>
                  routeTo(RegisterPage.path, data: {"redirect": redirectTo}),
            ),
            Button.textOnly(
                text: trans("Forgot Password"),
                onPressed: () {
                  routeTo(ForgotPasswordPage.path);
                }),
            showBackButton
                ? Column(
                    children: [
                      Divider(),
                      Button.textOnly(
                        text: trans("Back"),
                        onPressed: pop,
                      ),
                    ],
                  )
                : Padding(
                    padding: EdgeInsets.only(bottom: 20),
                  )
          ],
        ),
      ),
    );
  }

  Future<void> _loginUser(String email, String password) =>
      lockRelease('login', perform: () async => await _login(email, password));

  Future<void> _login(String email, String password) async {
    if (email.isNotEmpty) {
      email = email.trim();
    }

    AuthCustomer? authCustomer = await appWooSignalShopify((api) => api
        .authCustomerLogin(email: email, password: password, loginUser: true));
    if (authCustomer == null) {
      showToastOops(description: 'Invalid email or password'.tr());
      return;
    }

    event<LoginEvent>(data: {'authCustomer': authCustomer});

    if (!mounted) return;
    showToastNotification(context,
        title: trans("Hello"),
        description: trans("Welcome back"),
        id: 'success');
    routeTo(redirectTo,
        navigationType: NavigationType.pushAndRemoveUntil,
        removeUntilPredicate: LoginPage.authPagesRemoved);
  }
}
