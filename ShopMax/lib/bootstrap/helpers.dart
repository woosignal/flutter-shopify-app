import 'package:flutter/material.dart';
import 'package:collection/collection.dart' show IterableExtension;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:woosignal_shopify_api/money_formatter/money_formatter.dart';
import '/bootstrap/status_alert/models/status_alert_media_configuration.dart';
import '/bootstrap/status_alert/status_alert.dart';
import '/app/models/cart.dart';
import '/app/models/notification_item.dart';
import '/app/models/billing_details.dart';
import '/app/models/checkout_session.dart' as shopify;
import '/app/models/payment_type.dart';
import '/bootstrap/app_helper.dart';
import '/bootstrap/enums/symbol_position_enums.dart';
import '/bootstrap/extensions.dart';
import '/config/currency.dart';
import '/config/payment_gateways.dart';
import '/config/storage_keys.dart';
import 'package:html/dom.dart' show Document;
import 'package:html/parser.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_customer_info.dart';
import 'package:woosignal_shopify_api/woosignal_shopify_api.dart';

/* Helpers
|--------------------------------------------------------------------------
| Add your helper methods here
|-------------------------------------------------------------------------- */

Future appWooSignalShopify(Function(WooSignalShopify api) api) async {
  return await api(WooSignalShopify.instance);
}

extension WooSignalDateTime on DateTime? {
  bool isNewProduct() {
    return isProductNew(this);
  }
}

bool isProductNew(DateTime? createdAt) {
  if (createdAt == null) return false;
  try {
    return createdAt.isBetween(
            DateTime.now().subtract(Duration(days: 2)), DateTime.now()) ??
        false;
  } on Exception catch (e) {
    NyLogger.error(e.toString());
  }
  return false;
}

Future<List<PaymentType?>> getShopifyPaymentTypes() async {
  List<PaymentType?> paymentTypes = [];

  if (!appPaymentGateways.contains('Stripe') &&
      AppHelper.instance.shopifyAppConfig?.stripeEnabled == true) {
    paymentTypes.add(paymentTypeList
        .firstWhereOrNull((element) => element.name == "Stripe"));
  }
  if (!appPaymentGateways.contains('PayPal') &&
      AppHelper.instance.shopifyAppConfig?.paypalEnabled == true) {
    paymentTypes.add(paymentTypeList
        .firstWhereOrNull((element) => element.name == "PayPal"));
  }
  if (!appPaymentGateways.contains('CashOnDelivery') &&
      AppHelper.instance.shopifyAppConfig?.codEnabled == true) {
    paymentTypes.add(paymentTypeList
        .firstWhereOrNull((element) => element.name == "CashOnDelivery"));
  }

  for (String appPaymentGateway in appPaymentGateways) {
    paymentTypes.add(paymentTypeList.firstWhereOrNull(
        (paymentTypeList) => paymentTypeList.name == appPaymentGateway));
  }

  return paymentTypes.where((v) => v != null).toList();
}

PaymentType addPayment(
        {required int id,
        required String name,
        required String description,
        required String assetImage,
        required Function pay}) =>
    PaymentType(
      id: id,
      name: name,
      desc: description,
      assetImage: assetImage,
      pay: pay,
    );

void showStatusAlert(BuildContext context,
    {required String title,
    required String subtitle,
    IconData? icon,
    int? duration}) {
  StatusAlert.show(
    context,
    duration: Duration(seconds: duration ?? 2),
    title: title,
    subtitle: subtitle,
    configuration: IconConfiguration(icon: icon ?? Icons.done, size: 50),
  );
}

String parseHtmlString(String? htmlString) {
  // parse() throws "Must be a String or List<int>" on null, and a Shopify
  // product with no body_html is common, so the description sheet asked for
  // exactly that.
  if (htmlString == null) {
    return "";
  }
  Document document = parse(htmlString);
  return parse(document.body!.text).documentElement!.text;
}

String moneyFormatter(double amount) {
  if (AppHelper.instance.shopifyAppConfig != null) {
    MoneyFormatter fmf = MoneyFormatter(
      amount: amount,
      settings: MoneyFormatterSettings(
          symbol:
              AppHelper.instance.shopifyAppConfig?.currencyMeta?.symbolNative,
          symbolAndNumberSeparator: ""),
    );
    if (appCurrencySymbolPosition == SymbolPositionType.left) {
      return fmf.output.symbolOnLeft;
    } else if (appCurrencySymbolPosition == SymbolPositionType.right) {
      return fmf.output.symbolOnRight;
    }
    return fmf.output.symbolOnLeft;
  }
  return "";
}

String formatDoubleCurrency({required double total}) {
  return moneyFormatter(total);
}

String formatStringCurrency({required String? total}) {
  double tmpVal = 0;
  if (total != null && total != "") {
    tmpVal = parseWcPrice(total);
  }
  return moneyFormatter(tmpVal);
}

String workoutSaleDiscount(
    {required String? salePrice, required String? priceBefore}) {
  double dSalePrice = parseWcPrice(salePrice);
  double dPriceBefore = parseWcPrice(priceBefore);
  return ((dPriceBefore - dSalePrice) * (100 / dPriceBefore))
      .toStringAsFixed(0);
}

/// Open [url] in the device's default browser app.
/// Delegates to Nylo's openUrl so the app has one URL mechanism;
/// [UrlLaunchModeType.externalApplication] is what
/// InAppBrowser.openWithSystemBrowser did before.
Future<void> openBrowserTab({required String url}) async {
  bool opened =
      await openUrl(url, mode: UrlLaunchModeType.externalApplication);
  if (!opened) {
    printError('Error opening url: $url');
  }
}

bool isNumeric(String? str) {
  if (str == null) {
    return false;
  }
  return double.tryParse(str) != null;
}

Future<dynamic> checkoutShopify(
    Function(String total, BillingDetails? billingDetails, Cart cart)
        completeCheckout) async {
  String cartTotal =
      await shopify.CheckoutSession.getInstance.total(withFormat: false);
  BillingDetails? billingDetails =
      shopify.CheckoutSession.getInstance.billingDetails;
  Cart cart = Cart.getInstance;
  return await completeCheckout(cartTotal, billingDetails, cart);
}

double parseWcPrice(String? price) => (double.tryParse(price ?? "0") ?? 0);

String truncateString(String data, int length) {
  return (data.length >= length) ? '${data.substring(0, length)}...' : data;
}

Future<List<String>> getWishlistProducts() async {
  // <String> is explicit on purpose: readCollection() only skips the model
  // decoder for a primitive T, and left to inference here T lands on Object?,
  // which asserts "modelDecoders must contain a decoder for Type: Object?" as
  // soon as the wishlist has anything in it.
  List<String> currentProductsJSON = await (NyStorage.readCollection<String>(
      StorageKeysConfig.wishlistProducts));

  return currentProductsJSON;
}

Future<bool> hasAddedWishlistProduct(int? productId) async {
  List<String> favouriteProducts = await getWishlistProducts();
  return favouriteProducts.contains(productId.toString());
}

Future<void> saveWishlistProduct({required String productId}) async {
  await NyStorage.addToCollection(StorageKeysConfig.wishlistProducts,
      item: productId, allowDuplicates: false);
}

Future<void> removeWishlistProduct({required String productId}) async {
  // Same reason as getWishlistProducts(): the where callback gives inference
  // nothing to go on, so T has to be named or the read inside asserts.
  await NyStorage.deleteFromCollectionWhere<String>(
      (value) => value == productId,
      key: StorageKeysConfig.wishlistProducts);
}

Future<BillingDetails> billingDetailsFromShopifyCustomerInfoResponse(
    AuthCustomerInfo customerInfo) async {
  BillingDetails billingDetails = BillingDetails();
  billingDetails.initSession();

  billingDetails.billingAddress?.firstName = customerInfo.firstName;
  billingDetails.billingAddress?.lastName = customerInfo.lastName;

  billingDetails.billingAddress?.addressLine =
      customerInfo.defaultAddress?.address1;
  billingDetails.billingAddress?.city = customerInfo.defaultAddress?.city;
  billingDetails.billingAddress?.phoneNumber =
      customerInfo.defaultAddress?.phone;
  billingDetails.billingAddress?.emailAddress = customerInfo.email;

  billingDetails.billingAddress?.customerCountry?.name =
      customerInfo.defaultAddress?.country;
  billingDetails.billingAddress?.customerCountry?.countryCode =
      customerInfo.defaultAddress?.countryCode?.toLowerCase();
  billingDetails.billingAddress?.customerCountry?.state?.name =
      customerInfo.defaultAddress?.province;
  billingDetails.billingAddress?.customerCountry?.state?.code =
      customerInfo.defaultAddress?.provinceCode;

  billingDetails.billingAddress?.postalCode = customerInfo.defaultAddress?.zip;

  return billingDetails;
}

bool shouldEncrypt() {
  String? encryptKey = getEnv('ENCRYPT_KEY', defaultValue: "");
  if (encryptKey == null || encryptKey == "") {
    return false;
  }
  String? encryptSecret = getEnv('ENCRYPT_SECRET', defaultValue: "");
  if (encryptSecret == null || encryptSecret == "") {
    return false;
  }
  return true;
}

Map<String, dynamic>? getThemeColorForTemplate() {
  return AppHelper.instance.shopifyAppConfig?.themeColors ?? {};
}

class NyNotification {
  static String storageKey() => StorageKeysConfig.appNotifications;

  /// Add a notification
  static Future<void> addNotification(String title, String message,
      {String? id, Map<String, dynamic>? meta}) async {
    NotificationItem notificationItem = NotificationItem.fromJson({
      "id": id,
      "title": title,
      "message": message,
      "meta": meta,
      "has_read": false,
      "created_at": DateTime.now().toDateTimeString()
    });
    await NyStorage.addToCollection(storageKey(),
        item: notificationItem, allowDuplicates: false);
  }

  /// Get all notifications
  static Future<List<NotificationItem>> allNotifications() async {
    List<NotificationItem> notifications =
        await NyStorage.readCollection(storageKey());
    String? userId = await WooSignalShopify.authUserId();
    notifications.removeWhere((notification) {
      if (notification.meta != null &&
          notification.meta!.containsKey('user_id')) {
        if (notification.meta?['user_id'] != userId) {
          return true;
        }
      }
      return false;
    });

    await NyStorage.saveCollection(storageKey(), notifications);

    return notifications;
  }

  /// Get all notifications not read
  static Future<List<NotificationItem>> allNotificationsNotRead() async {
    List<NotificationItem> notifications = await allNotifications();
    return notifications.where((element) => element.hasRead == false).toList();
  }

  /// Mark notification as read by index
  static Future<void> markReadByIndex(int index) async {
    await NyStorage.updateCollectionByIndex(index, (item) {
      item as NotificationItem;
      item.hasRead = true;
      return item;
    }, key: storageKey());
  }

  /// Mark all notifications as read
  static Future<void> markReadAll() async {
    List<NotificationItem> notifications = await allNotifications();
    for (var i = 0; i < notifications.length; i++) {
      await markReadByIndex(i);
    }
  }

  /// Clear all notifications
  static Future<void> clearAllNotifications() async {
    await NyStorage.delete(storageKey());
  }

  /// Render notifications
  ///
  /// Pass [notifications] from a State field that holds [allNotifications].
  /// Calling it while building re-reads the stored notifications, and restarts
  /// the loader, on every rebuild.
  static Widget renderNotifications(
      Future<List<NotificationItem>> notifications,
      Widget Function(List<NotificationItem> notificationItems) child) {
    return FutureWidget(
        future: notifications,
        child: (context, data) {
          if (data == null) {
            return SizedBox.shrink();
          }
          return child(data);
        },
        loadingStyle: LoadingStyle.normal());
  }

  /// Render list of notifications
  ///
  /// See [renderNotifications] for where [notifications] should come from.
  static Widget renderListNotifications(
      Future<List<NotificationItem>> notifications,
      Widget Function(NotificationItem notificationItems) child) {
    return FutureWidget(
        future: notifications,
        child: (context, data) {
          if (data == null) {
            return SizedBox.shrink();
          }
          return CollectionView(builder: (context, item) {
            return child(item.data as NotificationItem);
          }, data: () async {
            return data.reversed.toList();
          });
        },
        loadingStyle: LoadingStyle.normal());
  }

  /// Render list of notifications
  ///
  /// See [renderNotifications] for where [notifications] should come from.
  static Widget renderListNotificationsWithSeparator(
      Future<List<NotificationItem>> notifications,
      Widget Function(NotificationItem notificationItems) child) {
    return FutureWidget(
        future: notifications,
        child: (context, data) {
          if (data == null) {
            return SizedBox.shrink();
          }
          return CollectionView.separated(
            builder: (context, item) {
              return child(item.data as NotificationItem);
            },
            data: () async {
              return data.reversed.toList();
            },
            separatorBuilder: (context, index) {
              return Divider(
                color: Colors.grey.shade100,
              );
            },
          );
        },
        loadingStyle: LoadingStyle.normal());
  }
}

Future<bool> canSeeRemoteMessage(RemoteMessage message) async {
  if (!message.data.containsKey('user_id')) {
    return true;
  }

  String userId = message.data['user_id'];

  if (WooSignalShopify.authUserLoggedIn() != true) {
    return false;
  }

  String? currentUserId = await WooSignalShopify.authUserId();
  if (currentUserId != userId) {
    return false;
  }
  return true;
}

bool isFirebaseEnabled() {
  bool? firebaseFcmIsEnabled =
      AppHelper.instance.shopifyAppConfig?.firebaseFcmIsEnabled;
  firebaseFcmIsEnabled ??= getEnv('FCM_ENABLED', defaultValue: false);

  return firebaseFcmIsEnabled == true;
}
