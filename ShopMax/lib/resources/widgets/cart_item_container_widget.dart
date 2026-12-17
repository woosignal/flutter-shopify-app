//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import '/resources/widgets/cached_image_widget.dart';
import '/app/models/cart_line_item.dart';
import 'package:nylo_framework/nylo_framework.dart';
import '/bootstrap/helpers.dart';
import '/resources/pages/cart_page.dart';

class CartItemContainer extends StatelessWidget {
  const CartItemContainer({
    super.key,
    required this.cartLineItem,
    required this.index,
  });

  final CartLineItem cartLineItem;
  final int index;

  /// The [CartPage] owns the cart list, so the +/-/remove taps are sent to it
  /// as state actions rather than as callbacks that only exist to rebuild it.
  void _incrementQuantity() =>
      stateAction("increment_quantity", state: CartPage.path,
          data: cartLineItem);

  void _decrementQuantity() =>
      stateAction("decrement_quantity", state: CartPage.path,
          data: cartLineItem);

  void _removeItem() =>
      stateAction("remove_item", state: CartPage.path, data: index);

  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsets.only(bottom: 7),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: Colors.black12,
              width: 1,
            ),
          ),
        ),
        padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        child: Column(
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  flex: 2,
                  child: CachedImageWidget(
                    image: (cartLineItem.imageSrc?.isEmpty ?? true
                        ? getEnv("PRODUCT_PLACEHOLDER_IMAGE")
                        : cartLineItem.imageSrc),
                    width: 100,
                    height: 100,
                    fit: BoxFit.contain,
                  ),
                ),
                Flexible(
                  flex: 5,
                  child: Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          cartLineItem.title ?? "",
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium!
                              .copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 3,
                        ),
                        (cartLineItem.variationOptions != null
                            ? Text(cartLineItem.variationOptions!,
                                style: Theme.of(context).textTheme.bodyLarge)
                            : Container()),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              (!cartLineItem.inStock()
                                  ? trans("Out of stock")
                                  : trans("In Stock")),
                              style: (!cartLineItem.inStock()
                                  ? Theme.of(context).textTheme.bodySmall
                                  : Theme.of(context).textTheme.bodyMedium),
                            ),
                            Text(
                              formatDoubleCurrency(
                                total:
                                    parseWcPrice(cartLineItem.getCartTotal()),
                              ),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium!
                                  .copyWith(fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            )
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    IconButton(
                      icon: Icon(Icons.remove_circle_outline),
                      onPressed: _decrementQuantity,
                      highlightColor: Colors.transparent,
                    ),
                    Text((cartLineItem.quantity ?? 1).toString(),
                        style: Theme.of(context).textTheme.titleLarge),
                    IconButton(
                      icon: Icon(Icons.add_circle_outline),
                      onPressed: _incrementQuantity,
                      highlightColor: Colors.transparent,
                    ),
                  ],
                ),
                IconButton(
                  alignment: Alignment.centerRight,
                  icon: Icon(Icons.delete_outline,
                      color: Colors.deepOrangeAccent, size: 20),
                  onPressed: _removeItem,
                  highlightColor: Colors.transparent,
                ),
              ],
            )
          ],
        ),
      );
}
