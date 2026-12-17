import 'package:nylo_framework/nylo_framework.dart';

/* Storage Keys
|--------------------------------------------------------------------------
| Storage keys are used to read and write to local storage.
| E.g. static StorageKey coins = "SK_COINS";
| String coins = await StorageKeysConfig.coins.read();
|
| Learn more: https://nylo.dev/docs/7.x/storage#storage-keys
|-------------------------------------------------------------------------- */

final class StorageKeysConfig {
  // Define the keys you want to be synced on boot
  static Future<List<StorageKey>> Function() syncedOnBoot() => () async {
        return <StorageKey>[
          auth,
          // coins.defaultValue(10), // give the user 10 coins by default
        ];
      };

  static StorageKey auth = 'SK_USER';

  static StorageKey bearerToken = 'SK_BEARER_TOKEN';

  static String userToken = "USER_TOKEN";
  static const String cart = "CART_SESSION";
  static const String customerBillingDetails = "CS_BILLING_DETAILS";
  static const String customerShippingDetails = "CS_SHIPPING_DETAILS";
  static const String wishlistProducts = "CS_WISHLIST_PRODUCTS";
  static const String appNotifications = "app_notifications";

  // static StorageKey coins = 'SK_COINS';

  /// Add your storage keys here...
}
