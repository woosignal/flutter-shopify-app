//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// Serialization round trips for the two models that are persisted as JSON.
//
// Both were writing keys their own fromJson could not read back:
//
//   CartLineItem   toJson wrote 'meta_data' / 'app_meta', fromJson read
//                  'metaData'. Every cart save silently dropped both.
//   CustomerAddress toJson wrote a raw DefaultShippingState under 'state' plus
//                  a duplicate 'country', neither of which fromJson read.
//
// The rule these tests hold the models to: anything toJson writes, fromJson
// reads back, and jsonEncode/jsonDecode in between changes nothing.

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/app/models/cart_line_item.dart';
import 'package:flutter_app/app/models/customer_address.dart';
import 'package:flutter_app/app/models/customer_country.dart';
import 'package:flutter_app/app/models/default_shipping.dart';
import 'package:flutter_app/app/models/notification_item.dart';
import 'package:flutter_app/app/models/user.dart';
import 'package:flutter_app/bootstrap/decoders.dart';
import 'package:flutter_app/config/storage_keys.dart';

/// Sends [model] through the exact path `Cart.saveCartToPref` / `getCart` use.
Map<String, dynamic> encodeDecode(Map<String, dynamic> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // --------------------------------------------------------------------------
  // F-26 — Model subclasses carry a storage key
  // --------------------------------------------------------------------------
  group('Model subclasses can actually persist themselves', () {
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      Backpack.instance.save("nylo", Nylo());
    });

    // Without `super(key: key)` Model.save() takes the `_key == null` branch,
    // logs an error and writes nothing at all.
    test('a User saves and reads back', () async {
      await User.fromUserAuthResponse(userId: "42", token: "tok_abc").save();

      User? restored = await NyStorage.read<User>(User.key,
          modelDecoders: modelDecoders);

      expect(restored, isNotNull);
      expect(restored?.userId, "42");
      expect(restored?.token, "tok_abc");
    });

    test('a User is saved under the key the app already authenticates with',
        () {
      expect(User.key, StorageKeysConfig.auth);
    });

    // syncToBackpack returns false outright while the key is missing. It reads
    // through Model<T>, and User extends the ungenerified Model, so what lands
    // in the Backpack is the decoded payload rather than a User instance.
    test('a User can be synced into the Backpack', () async {
      await User.fromUserAuthResponse(userId: "42", token: "tok_abc").save();

      expect(await User().syncToBackpack(), isTrue);
      expect(Backpack.instance.read(User.key), {
        "token": "tok_abc",
        "user_id": "42",
      });
    });

    test('a NotificationItem saves into the notifications collection',
        () async {
      await NotificationItem(id: "n1", title: "Shipped", message: "On its way")
          .saveToCollection();

      List<NotificationItem> stored = await NyStorage.readCollection(
          NotificationItem.key,
          modelDecoders: modelDecoders);

      expect(stored.length, 1);
      expect(stored.first.title, "Shipped");
      expect(NotificationItem.key, StorageKeysConfig.appNotifications);
    });
  });

  // --------------------------------------------------------------------------
  // F-43 — CartLineItem
  // --------------------------------------------------------------------------
  group('CartLineItem survives a save/load round trip', () {
    CartLineItem buildItem() {
      CartLineItem item = CartLineItem(
          title: "Analytical Engine",
          productId: 101,
          variationId: 202,
          quantity: 2,
          inventoryPolicy: "continue",
          inventoryManagement: "shopify",
          inventoryQuantity: 9,
          price: "25.00",
          imageSrc: "https://example.com/engine.png",
          variationOptions: "Brass",
          taxable: true,
          weight: 1.5,
          metaData: {"engraving": "Ada"});
      item.appMeta = {"source": "product_page"};
      return item;
    }

    test('meta_data and app_meta come back after jsonEncode/jsonDecode', () {
      CartLineItem original = buildItem();

      CartLineItem restored =
          CartLineItem.fromJson(encodeDecode(original.toJson()));

      expect(restored.metaData, {"engraving": "Ada"});
      expect(restored.appMeta, {"source": "product_page"});
    });

    test('every other field survives the same round trip', () {
      CartLineItem original = buildItem();

      CartLineItem restored =
          CartLineItem.fromJson(encodeDecode(original.toJson()));

      expect(restored.title, original.title);
      expect(restored.productId, original.productId);
      expect(restored.variationId, original.variationId);
      expect(restored.quantity, original.quantity);
      expect(restored.inventoryPolicy, original.inventoryPolicy);
      expect(restored.inventoryManagement, original.inventoryManagement);
      expect(restored.inventoryQuantity, original.inventoryQuantity);
      expect(restored.price, original.price);
      expect(restored.imageSrc, original.imageSrc);
      expect(restored.variationOptions, original.variationOptions);
      expect(restored.taxable, original.taxable);
      expect(restored.weight, original.weight);
    });

    test('a second round trip is stable', () {
      CartLineItem once = CartLineItem.fromJson(encodeDecode(buildItem().toJson()));
      CartLineItem twice = CartLineItem.fromJson(encodeDecode(once.toJson()));

      expect(twice.toJson(), once.toJson());
    });

    // The WooSignal cart-check endpoint answers in the same snake_case shape
    // and echoes 'app_meta' straight back, so the response parses too.
    test('parses a cart-check response', () {
      CartLineItem restored = CartLineItem.fromJson({
        "title": "Analytical Engine",
        "product_id": 101,
        "variation_id": 202,
        "quantity": 2,
        "image_src": "https://example.com/engine.png",
        "variation_options": "Brass",
        "price": "25.00",
        "weight": 1.5,
        "weight_unit": "kg",
        "taxable": true,
        "app_meta": {"source": "product_page"}
      });

      expect(restored.title, "Analytical Engine");
      expect(restored.appMeta, {"source": "product_page"});
      expect(restored.metaData, isNull);
    });

    test('an absent app_meta leaves the default empty map', () {
      CartLineItem restored = CartLineItem.fromJson({"title": "Bare"});

      expect(restored.appMeta, isEmpty);
      expect(restored.metaData, isNull);
    });
  });

  // --------------------------------------------------------------------------
  // F-44 — CustomerAddress
  // --------------------------------------------------------------------------
  group('CustomerAddress survives a save/load round trip', () {
    CustomerAddress buildAddress() => CustomerAddress(
        firstName: "Ada",
        lastName: "Lovelace",
        addressLine: "1 Analytical Way",
        city: "London",
        postalCode: "E1 6AN",
        emailAddress: "ada@example.com",
        phoneNumber: "+447700900123",
        customerCountry: CustomerCountry(
            countryCode: "GB",
            name: "United Kingdom",
            state: DefaultShippingState(code: "ENG", name: "England")));

    test('country and state come back, through customer_country', () {
      CustomerAddress restored =
          CustomerAddress.fromJson(encodeDecode(buildAddress().toJson()));

      expect(restored.customerCountry?.countryCode, "GB");
      expect(restored.customerCountry?.name, "United Kingdom");
      expect(restored.customerCountry?.state?.code, "ENG");
      expect(restored.customerCountry?.state?.name, "England");
      expect(restored.addressFull(), "1 Analytical Way, London, E1 6AN, England, United Kingdom");
    });

    test('every other field survives the same round trip', () {
      CustomerAddress original = buildAddress();

      CustomerAddress restored =
          CustomerAddress.fromJson(encodeDecode(original.toJson()));

      expect(restored.firstName, original.firstName);
      expect(restored.lastName, original.lastName);
      expect(restored.addressLine, original.addressLine);
      expect(restored.city, original.city);
      expect(restored.postalCode, original.postalCode);
      expect(restored.emailAddress, original.emailAddress);
      expect(restored.phoneNumber, original.phoneNumber);
    });

    test('a second round trip is stable', () {
      CustomerAddress once =
          CustomerAddress.fromJson(encodeDecode(buildAddress().toJson()));
      CustomerAddress twice =
          CustomerAddress.fromJson(encodeDecode(once.toJson()));

      expect(twice.toJson(), once.toJson());
    });

    test('toJson writes no key fromJson cannot read', () {
      Map<String, dynamic> json = buildAddress().toJson();

      // 'state' held a raw DefaultShippingState and 'country' a bare name;
      // both were write-only duplicates of what customer_country carries.
      expect(json.containsKey('state'), isFalse);
      expect(json.containsKey('country'), isFalse);
      expect(json['customer_country'], isA<Map<String, dynamic>>());
    });

    test('an address with no country still encodes', () {
      CustomerAddress address = CustomerAddress(
          firstName: "Ada", lastName: "Lovelace", addressLine: "1 Analytical Way");

      expect(() => jsonEncode(address.toJson()), returnsNormally);

      CustomerAddress restored =
          CustomerAddress.fromJson(encodeDecode(address.toJson()));

      expect(restored.firstName, "Ada");
      expect(restored.customerCountry?.name, isNull);
    });

    test('an initialised empty address round trips', () {
      CustomerAddress address = CustomerAddress();
      address.initAddress();

      CustomerAddress restored =
          CustomerAddress.fromJson(encodeDecode(address.toJson()));

      expect(restored.hasMissingFields(), isTrue);
      expect(restored.customerCountry?.hasState(), isFalse);
    });
  });
}
