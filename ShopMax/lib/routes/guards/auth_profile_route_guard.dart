import 'package:woosignal_shopify_api/woosignal_shopify_api.dart';
import '/resources/pages/account_landing_page.dart';
import '/resources/pages/login_page.dart';
import 'package:nylo_framework/nylo_framework.dart';

/* AuthProfile Route Guard
|-------------------------------------------------------------------------- */

class AuthProfileRouteGuard extends NyRouteGuard {
  @override
  Future<GuardResult> onBefore(RouteContext context) async {
    bool isLoggedIn = WooSignalShopify.authUserLoggedIn();

    if (!isLoggedIn) {
      return redirect(LoginPage.path,
          data: {"showBackButton": true, "redirect": _redirectAfterLogin()});
    }

    return next();
  }

  /// Where the customer lands once they have signed in.
  /// Defaults to the page they were heading for, but a caller can override it
  /// with route data - the cart passes the checkout route so a guest who logs
  /// in carries on to checkout rather than landing on their account page.
  String _redirectAfterLogin() {
    dynamic routeData = data;
    if (routeData is Map && routeData["redirect"] is String) {
      return routeData["redirect"];
    }
    return AccountLandingPage.path.name;
  }
}
