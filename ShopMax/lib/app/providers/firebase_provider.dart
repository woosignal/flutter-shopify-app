import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '/bootstrap/helpers.dart';
import '/bootstrap/app_helper.dart';
import '/firebase_options.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/woosignal_shopify_api.dart';

class FirebaseProvider implements NyProvider {
  @override
  setup(Nylo nylo) async {
    // Firebase is initialised in boot(), once the store config is known.
    return nylo;
  }

  @override
  boot(Nylo nylo) async {
    // Shopify
    if (AppHelper.instance.shopifyAppConfig == null) return;

    if (isFirebaseEnabled() == false) return;

    // DefaultFirebaseOptions.currentPlatform throws an UnsupportedError when
    // the store has FCM enabled but no Firebase config on woosignal.com.
    // That is an Error, not an Exception, so catch broadly here - a
    // misconfigured Firebase must never stop push notifications' host app.
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (e) {
      NyLogger.error("Firebase failed to initialize, push notifications "
          "are disabled for this session: $e");
      return;
    }

    FirebaseMessaging messaging = FirebaseMessaging.instance;
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      return;
    }

    String? token = await messaging.getToken();
    if (token != null) {
      WooSignalShopify.instance.setFcmToken(token);
    }
  }
}
