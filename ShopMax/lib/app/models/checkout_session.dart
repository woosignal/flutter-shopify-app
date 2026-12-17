//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'dart:convert';
import '/app/models/cart.dart';
import '/app/models/shipping_type.dart';

import '/app/models/billing_details.dart';
import '/app/models/customer_address.dart';
import '/app/models/payment_type.dart';
import '/bootstrap/app_helper.dart';
import '/bootstrap/helpers.dart';
import '/config/storage_keys.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/discount_code.dart';
import 'package:woosignal_shopify_api/models/response/woosignal_app.dart';

class CheckoutSession {
  bool? shipToDifferentAddress = false;

  CheckoutSession._privateConstructor();
  static final CheckoutSession getInstance =
      CheckoutSession._privateConstructor();

  BillingDetails? billingDetails;
  ShippingType? shippingType;
  PaymentType? paymentType;
  DiscountCode? coupon;
  double? tax;
  String? taxName;

  void initSession() {
    billingDetails = BillingDetails();
    shippingType = null;
  }

  void clear() {
    billingDetails = null;
    shippingType = null;
    paymentType = null;
    coupon = null;
  }

  Future<void> saveBillingAddress() async {
    CustomerAddress? customerAddress =
        CheckoutSession.getInstance.billingDetails!.billingAddress;

    if (customerAddress == null) {
      return;
    }

    String billingAddress = jsonEncode(customerAddress.toJson());
    await NyStorage.save(StorageKeysConfig.customerBillingDetails, billingAddress);
  }

  Future<CustomerAddress?> getBillingAddress() async {
    String? strCheckoutDetails =
        await (NyStorage.read(StorageKeysConfig.customerBillingDetails));

    if (strCheckoutDetails != null && strCheckoutDetails != "") {
      return CustomerAddress.fromJson(jsonDecode(strCheckoutDetails));
    }
    return null;
  }

  Future<void> clearBillingAddress() async =>
      await NyStorage.delete(StorageKeysConfig.customerBillingDetails);

  Future<void> saveShippingAddress() async {
    CustomerAddress? customerAddress =
        CheckoutSession.getInstance.billingDetails?.shippingAddress;
    if (customerAddress == null) {
      return;
    }
    String shippingAddress = jsonEncode(customerAddress.toJson());
    await NyStorage.save(StorageKeysConfig.customerShippingDetails, shippingAddress);
  }

  Future<CustomerAddress?> getShippingAddress() async {
    String? strCheckoutDetails =
        await (NyStorage.read(StorageKeysConfig.customerShippingDetails));
    if (strCheckoutDetails != null && strCheckoutDetails != "") {
      return CustomerAddress.fromJson(jsonDecode(strCheckoutDetails));
    }
    return null;
  }

  Future<void> clearShippingAddress() async =>
      await NyStorage.delete(StorageKeysConfig.customerShippingDetails);

  Future<String> total({bool withFormat = false}) async {
    double totalCart = parseWcPrice(await Cart.getInstance.getTotal());
    double totalShipping = 0;
    double totalTax = 0;
    WooSignalApp? shopifyApp = AppHelper.instance.shopifyAppConfig;

    // Only tax-exclusive prices get tax added on top. When the prices already
    // include tax, adding it again would charge the customer for it twice.
    if (shopifyTaxMode(shopifyApp) == ShopifyTaxMode.added) {
      totalTax = parseWcPrice(await Cart.getInstance.taxAmount());
    }

    if (shippingType != null && shippingType?.shippingMethod != null) {
      totalShipping = parseWcPrice(shippingType?.shippingMethod?.price);
    }

    double total = (totalCart + totalTax + totalShipping);

    if (withFormat == true) {
      return formatDoubleCurrency(total: total);
    }
    return total.toStringAsFixed(2);
  }
}
