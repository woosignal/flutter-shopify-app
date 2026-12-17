//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import '/app/models/cart.dart';
import '/app/models/cart_line_item.dart';
import 'package:nylo_framework/nylo_framework.dart';

class CartQuantity extends StatefulWidget {
  const CartQuantity({super.key, this.childOfNavBar = false});

  final bool childOfNavBar;

  static String state = "cart_quantity";

  @override
  createState() => _CartQuantityState();
}

class _CartQuantityState extends NyState<CartQuantity> {
  /// Read once, then again on "refresh". Created in view() it was re-read on
  /// every rebuild, blanking the badge while the FutureWidget restarted.
  late Future<List<CartLineItem>> _cartLineItems = Cart.getInstance.getCart();

  _CartQuantityState() {
    stateName = CartQuantity.state;
  }

  @override
  Map<String, Function> get stateActions => {
        "refresh": () => setState(() {
              _cartLineItems = Cart.getInstance.getCart();
            }),
      };

  @override
  Widget view(BuildContext context) {
    return FutureWidget<List<CartLineItem>>(
      future: _cartLineItems,
      child: (BuildContext context, data) {
        if (data == null) {
          return SizedBox.shrink();
        }
        List<int?> cartItems = data.map((e) => e.quantity).toList();
        String cartValue = "0";
        if (cartItems.isNotEmpty) {
          cartValue = cartItems
              .reduce((value, element) => (value ?? 1) + (element ?? 1))
              .toString();
        }
        if (cartValue == "0" && widget.childOfNavBar == true) {
          return SizedBox.shrink();
        }
        return Text(
          cartValue,
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        );
      },
      loadingStyle: LoadingStyle.none(),
    );
  }
}
