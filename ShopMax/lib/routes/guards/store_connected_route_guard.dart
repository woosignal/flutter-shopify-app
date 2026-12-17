import '/bootstrap/app_helper.dart';
import '/resources/pages/no_connection_page.dart';
import 'package:nylo_framework/nylo_framework.dart';

/* Store Connected Route Guard
|--------------------------------------------------------------------------
| Sends the customer to the "no connection" page when the WooSignal config
| could not be fetched, instead of rendering that page inside HomePage.
|
| Learn more https://nylo.dev/docs/7.x/router#route-guards
|-------------------------------------------------------------------------- */

class StoreConnectedRouteGuard extends NyRouteGuard {
  @override
  Future<GuardResult> onBefore(RouteContext context) async {
    if (AppHelper.instance.shopifyAppConfig?.appStatus == null) {
      // pushReplace (the default) so a broken home page is not left on the
      // stack behind it - NoConnectionPage.retry() calls routeToInitial().
      return redirect(NoConnectionPage.path);
    }

    return next();
  }
}
