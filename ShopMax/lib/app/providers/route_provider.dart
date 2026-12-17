import '/routes/router.dart';
import 'package:nylo_framework/nylo_framework.dart';

class RouteProvider implements NyProvider {
  @override
  setup(Nylo nylo) async {
    nylo.addRouter(appRouter());

    // Optional
    // nylo.onDeepLink(_onDeepLink); // Handle deep links
    return nylo;
  }

  @override
  boot(Nylo nylo) async {
    nylo.initRoutes();
  }
}
