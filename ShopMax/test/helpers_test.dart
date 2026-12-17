//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// lib/bootstrap/helpers.dart and lib/bootstrap/extensions.dart.
//
// Small functions, but the ones every price on every screen goes through, plus
// the wishlist and notification stores. A silent change here shows up as wrong
// money or a lost wishlist rather than as a crash, so each is pinned to the
// exact output the UI renders.

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_customer_info.dart';

import 'package:flutter_app/app/models/billing_details.dart';
import 'package:flutter_app/app/models/notification_item.dart';
import 'package:flutter_app/app/models/payment_type.dart';
import 'package:flutter_app/bootstrap/extensions.dart';
import 'package:flutter_app/bootstrap/helpers.dart';
import 'package:flutter_app/config/storage_keys.dart';

import 'support/fixtures.dart';
import 'test_app.dart';

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
  });

  nySetUp(() async {
    await resetAppState();
  });

  // ==========================================================================
  // Prices
  // ==========================================================================

  nyGroup('parseWcPrice', () {
    // Shopify sends prices as strings and sometimes as nothing at all. Every
    // total in the app funnels through here, so it must never throw.
    nyTest('reads a decimal string', () async {
      expect(parseWcPrice("25.00"), 25.0);
      expect(parseWcPrice("0.99"), 0.99);
      expect(parseWcPrice("-5"), -5.0);
    });

    nyTest('reads nothing as zero rather than throwing', () async {
      expect(parseWcPrice(null), 0);
      expect(parseWcPrice(""), 0);
      expect(parseWcPrice("free"), 0);
      expect(parseWcPrice("1,299.00"), 0);
    });
  });

  nyGroup('Currency formatting', () {
    nyTest('puts the store symbol on the left', () async {
      expect(formatDoubleCurrency(total: 25), r"$25.00");
      expect(formatStringCurrency(total: "25.00"), r"$25.00");
      expect(moneyFormatter(1234.5), r"$1,234.50");
    });

    nyTest('an empty or missing price formats as zero', () async {
      expect(formatStringCurrency(total: null), r"$0.00");
      expect(formatStringCurrency(total: ""), r"$0.00");
    });

    nyTest('uses the symbol the store config carries', () async {
      useStoreConfig(storeConfig(currencyCode: "gbp", currencySymbol: "£"));

      expect(formatDoubleCurrency(total: 25), "£25.00");
    });

    // Every screen builds before the store config lands. Returning "" beats
    // throwing on a null config.
    nyTest('formats to an empty string before the store config arrives',
        () async {
      useNoStoreConfig();

      expect(moneyFormatter(25), "");
      expect(formatStringCurrency(total: "25.00"), "");
    });

    nyTest('the String toMoney extension formats through the same path',
        () async {
      expect("25.00".toMoney(), r"$25.00");
      expect((null as String?).toMoney(), r"$0.00");
    });
  });

  nyGroup('workoutSaleDiscount', () {
    nyTest('is the percentage off, rounded to a whole number', () async {
      expect(workoutSaleDiscount(salePrice: "75.00", priceBefore: "100.00"),
          "25");
      expect(workoutSaleDiscount(salePrice: "66.67", priceBefore: "100.00"),
          "33");
    });

    nyTest('a zero price before gives no percentage, not a crash', () async {
      expect(() => workoutSaleDiscount(salePrice: "10", priceBefore: "0"),
          returnsNormally);
    });
  });

  // ==========================================================================
  // Strings
  // ==========================================================================

  nyGroup('String helpers', () {
    nyTest('truncateString cuts and ellipsises at the limit', () async {
      expect(truncateString("Analytical Engine", 10), "Analytical...");
      expect(truncateString("Engine", 10), "Engine");
      // The boundary is inclusive: a string exactly at the limit is cut.
      expect(truncateString("0123456789", 10), "0123456789...");
    });

    nyTest('isNumeric answers for anything double.tryParse can read',
        () async {
      expect(isNumeric("25"), isTrue);
      expect(isNumeric("25.50"), isTrue);
      expect(isNumeric("-3"), isTrue);
      expect(isNumeric("25 USD"), isFalse);
      expect(isNumeric(""), isFalse);
      expect(isNumeric(null), isFalse);
    });

    // Shopify product descriptions arrive as HTML. The product page renders
    // the text, so the markup has to come out.
    nyTest('parseHtmlString strips markup and decodes entities', () async {
      expect(parseHtmlString("<p>Hello <b>world</b></p>"), "Hello world");
      expect(parseHtmlString("Tom &amp; Jerry"), "Tom & Jerry");
      expect(parseHtmlString(null), "");
      expect(parseHtmlString(""), "");
    });
  });

  // ==========================================================================
  // Product age
  // ==========================================================================

  nyGroup('isProductNew', () {
    // isProductNew reads DateTime.now() rather than NyTime.now(), so the
    // dates here are relative to the real clock rather than time-travelled.
    nyTest('a product created in the last two days is new', () async {
      expect(isProductNew(DateTime.now().subtract(Duration(hours: 12))),
          isTrue);
      expect(isProductNew(DateTime.now().subtract(Duration(days: 1, hours: 23))),
          isTrue);
    });

    nyTest('a product created more than two days ago is not', () async {
      expect(isProductNew(DateTime.now().subtract(Duration(days: 3))), isFalse);
    });

    // A createdAt in the future is not "new", it is wrong - and the window is
    // closed at both ends so it does not read as one.
    nyTest('a product dated in the future is not new', () async {
      expect(isProductNew(DateTime.now().add(Duration(days: 1))), isFalse);
    });

    nyTest('an older product is not', () async {
      expect(isProductNew(DateTime(2020, 1, 1)), isFalse);
    });

    nyTest('a product with no date is not new', () async {
      expect(isProductNew(null), isFalse);
      expect((null as DateTime?).isNewProduct(), isFalse);
    });
  });

  // ==========================================================================
  // Encryption gate
  // ==========================================================================

  nyGroup('shouldEncrypt', () {
    // The shipped .env leaves both keys as null, so a stock build must not ask
    // the API for an encrypted payload it has no key to decrypt.
    nyTest('is off unless BOTH env keys carry a value', () async {
      expect(shouldEncrypt(), isFalse);
      expect(getEnv('ENCRYPT_KEY', defaultValue: ""), anyOf(isNull, ""));
      expect(getEnv('ENCRYPT_SECRET', defaultValue: ""), anyOf(isNull, ""));
    });
  });

  // ==========================================================================
  // Theme colours from the store
  // ==========================================================================

  nyGroup('getThemeColorForTemplate', () {
    nyTest('hands back the store colour map', () async {
      expect(getThemeColorForTemplate()?['light']['background'], '0xFFFFFFFF');
    });

    nyTest('is an empty map, not null, when the store sent none', () async {
      useStoreConfig(storeConfig(themeColors: {}));

      expect(getThemeColorForTemplate(), isEmpty);
    });
  });

  // ==========================================================================
  // Wishlist
  // ==========================================================================

  nyGroup('Wishlist', () {
    nyTest('a product can be added, found and removed', () async {
      expect(await hasAddedWishlistProduct(101), isFalse);

      await saveWishlistProduct(productId: "101");

      expect(await hasAddedWishlistProduct(101), isTrue);
      expect(await getWishlistProducts(), ["101"]);

      await removeWishlistProduct(productId: "101");

      expect(await hasAddedWishlistProduct(101), isFalse);
      expect(await getWishlistProducts(), isEmpty);
    });

    nyTest('adding the same product twice keeps one entry', () async {
      await saveWishlistProduct(productId: "101");
      await saveWishlistProduct(productId: "101");

      expect(await getWishlistProducts(), ["101"]);
    });

    nyTest('lives under the legacy CS_WISHLIST_PRODUCTS key', () async {
      expect(StorageKeysConfig.wishlistProducts, "CS_WISHLIST_PRODUCTS");
    });
  });

  // ==========================================================================
  // Notifications
  // ==========================================================================

  nyGroup('NyNotification', () {
    nyTest('writes into the app_notifications collection', () async {
      expect(NyNotification.storageKey(), "app_notifications");
      expect(NyNotification.storageKey(), StorageKeysConfig.appNotifications);
    });

    nyTest('a new notification is stored unread', () async {
      await NyNotification.addNotification("Shipped", "On its way");

      List<NotificationItem> all = await NyNotification.allNotifications();

      expect(all.length, 1);
      expect(all.first.title, "Shipped");
      expect(all.first.message, "On its way");
      expect(all.first.hasRead, isFalse);
      expect(all.first.createdAt, isNotNull);
      expect((await NyNotification.allNotificationsNotRead()).length, 1);
    });

    nyTest('marking all read empties the unread list', () async {
      await NyNotification.addNotification("Shipped", "On its way");
      await NyNotification.addNotification("Delivered", "At your door");

      await NyNotification.markReadAll();

      expect((await NyNotification.allNotificationsNotRead()), isEmpty);
      expect((await NyNotification.allNotifications()).length, 2);
    });

    nyTest('marking one read leaves the others alone', () async {
      await NyNotification.addNotification("Shipped", "On its way");
      await NyNotification.addNotification("Delivered", "At your door");

      await NyNotification.markReadByIndex(0);

      expect((await NyNotification.allNotificationsNotRead()).length, 1);
    });

    nyTest('clearing removes them all', () async {
      await NyNotification.addNotification("Shipped", "On its way");

      await NyNotification.clearAllNotifications();

      expect(await NyNotification.allNotifications(), isEmpty);
    });

    // A notification addressed to another customer must not survive into this
    // customer's list - a shared device would otherwise leak order titles.
    nyTest('drops notifications addressed to a different customer', () async {
      await NyNotification.addNotification("Yours", "for this device",
          meta: {"user_id": null});
      await NyNotification.addNotification("Theirs", "for someone else",
          meta: {"user_id": "999"});

      List<NotificationItem> all = await NyNotification.allNotifications();

      expect(all.map((n) => n.title).toList(), ["Yours"]);
    });

    nyTest('keeps notifications with no addressee', () async {
      await NyNotification.addNotification("Store wide", "for everyone");

      expect((await NyNotification.allNotifications()).length, 1);
    });
  });

  // ==========================================================================
  // Push message filtering
  // ==========================================================================

  nyGroup('canSeeRemoteMessage', () {
    nyTest('a broadcast with no user_id is for everyone', () async {
      expect(await canSeeRemoteMessage(RemoteMessage(data: {})), isTrue);
    });

    nyTest('a targeted message is hidden from a guest', () async {
      logoutTestCustomer();

      expect(
          await canSeeRemoteMessage(RemoteMessage(data: {"user_id": "42"})),
          isFalse);
    });
  });

  nyGroup('isFirebaseEnabled', () {
    nyTest('follows the store config when it says so', () async {
      useStoreConfig(storeConfig(firebaseFcmIsEnabled: true));
      expect(isFirebaseEnabled(), isTrue);

      useStoreConfig(storeConfig(firebaseFcmIsEnabled: false));
      expect(isFirebaseEnabled(), isFalse);
    });

    // A store that never answered leaves the flag null, and then FCM_ENABLED
    // in .env decides. The shipped .env has it as null, i.e. off.
    nyTest('falls back to the env flag when the store said nothing', () async {
      useStoreConfig(storeConfig(firebaseFcmIsEnabled: null));

      expect(isFirebaseEnabled(), getEnv('FCM_ENABLED', defaultValue: false) == true);
      expect(isFirebaseEnabled(), isFalse);
    });
  });

  // ==========================================================================
  // Payment gateway resolution
  // ==========================================================================

  nyGroup('getShopifyPaymentTypes', () {
    nyTest('a store with nothing enabled offers no payment methods',
        () async {
      useStoreConfig(storeConfig());

      expect(await getShopifyPaymentTypes(), isEmpty);
    });

    nyTest('offers the gateways the store switched on', () async {
      useStoreConfig(storeConfig(stripeEnabled: true, paypalEnabled: true));

      List<PaymentType?> paymentTypes = await getShopifyPaymentTypes();

      expect(paymentTypes.map((p) => p?.name).toList(), ["Stripe", "PayPal"]);
    });

    // Cash on delivery is advertised by the API flag but the app has no COD
    // entry in payment_gateways.dart, so enabling it in the dashboard adds
    // nothing. Pinned so adding COD later is a deliberate change.
    nyTest('cash on delivery is not offered even when the store enables it',
        () async {
      useStoreConfig(storeConfig(codEnabled: true));

      expect(await getShopifyPaymentTypes(), isEmpty);
    });

    nyTest('every offered gateway carries a pay function', () async {
      useStoreConfig(
          storeConfig(stripeEnabled: true, paypalEnabled: true));

      for (PaymentType? paymentType in await getShopifyPaymentTypes()) {
        expect(paymentType?.pay, isNotNull);
        expect(paymentType?.assetImage, isNotEmpty);
      }
    });
  });

  // ==========================================================================
  // Shopify customer -> billing details
  // ==========================================================================

  nyGroup('billingDetailsFromShopifyCustomerInfoResponse', () {
    nyTest('fills the billing form from the customer\'s default address',
        () async {
      BillingDetails billingDetails =
          await billingDetailsFromShopifyCustomerInfoResponse(
              AuthCustomerInfo.fromJson({
        "email": "ada@example.com",
        "firstName": "Ada",
        "lastName": "Lovelace",
        "uid": "42",
        "defaultAddress": {
          "address1": "1 Analytical Way",
          "city": "London",
          "zip": "E1 6AN",
          "phone": "+447700900123",
          "country": "United Kingdom",
          "countryCode": "GB",
          "province": "England",
          "provinceCode": "ENG"
        }
      }));

      expect(billingDetails.billingAddress?.firstName, "Ada");
      expect(billingDetails.billingAddress?.lastName, "Lovelace");
      expect(billingDetails.billingAddress?.addressLine, "1 Analytical Way");
      expect(billingDetails.billingAddress?.city, "London");
      expect(billingDetails.billingAddress?.postalCode, "E1 6AN");
      expect(billingDetails.billingAddress?.phoneNumber, "+447700900123");
      expect(billingDetails.billingAddress?.emailAddress, "ada@example.com");
      expect(billingDetails.billingAddress?.customerCountry?.name,
          "United Kingdom");
      // Shopify sends an upper-case code; the countries list matches on
      // lower-case, so it is normalised on the way in.
      expect(billingDetails.billingAddress?.customerCountry?.countryCode, "gb");
      expect(billingDetails.billingAddress?.customerCountry?.state?.name,
          "England");
      expect(billingDetails.billingAddress?.customerCountry?.state?.code,
          "ENG");
    });

    nyTest('a customer with no address still produces a usable form',
        () async {
      BillingDetails billingDetails =
          await billingDetailsFromShopifyCustomerInfoResponse(
              AuthCustomerInfo.fromJson(
                  {"email": "ada@example.com", "firstName": "Ada"}));

      expect(billingDetails.billingAddress, isNotNull);
      expect(billingDetails.billingAddress?.addressLine, isNull);
      expect(billingDetails.shippingAddress, isNotNull);
    });
  });
}
