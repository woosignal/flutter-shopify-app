//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import '/bootstrap/extensions.dart';
import '/resources/pages/product_detail_page.dart';
import '/resources/widgets/safearea_widget.dart';
import 'package:woosignal_shopify_api/models/product.dart';
import '/bootstrap/helpers.dart';
import '/resources/widgets/cached_image_widget.dart';
import 'package:nylo_framework/nylo_framework.dart';

class WishlistPage extends NyStatefulWidget {
  static RouteView path = ("/wishlist", (_) => WishlistPage());

  /// State name of the wishlist [CollectionView].
  /// (Not `state` - NyStatefulWidget already defines an instance `state`.)
  static String collectionState = "wishlist_products";

  WishlistPage({super.key}) : super(child: () => _WishlistPageState());
}

class _WishlistPageState extends NyPage<WishlistPage> {
  @override
  Widget view(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(trans("Wishlist")),
      ),
      body: SafeAreaWidget(
        child: CollectionView.separated(
          stateName: WishlistPage.collectionState,
          separatorBuilder: (context, index) => Divider(
            height: 1,
            color: Colors.grey.shade100,
          ),
          data: () async {
            List<String> favouriteProducts = await getWishlistProducts();
            if (favouriteProducts.isEmpty) {
              return [];
            }
            List<Product>? products = await (appWooSignalShopify(
                (api) => api.getProductsRestApi(ids: favouriteProducts)));
            return products;
          },
          builder: (context, item) {
            final product = item.data as Product;
            return Container(
              height: 160,
              margin: EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  SizedBox(
                    width: MediaQuery.of(context).size.width / 3.5,
                    height: 160,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: CachedImageWidget(
                        image: product.image?.src ??
                            getEnv("PRODUCT_PLACEHOLDER_IMAGE"),
                        fit: BoxFit.cover,
                        width: double.infinity,
                      ),
                    ),
                  ).paddingOnly(right: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              alignment: Alignment.topRight,
                              icon: Icon(
                                Icons.favorite,
                                color: Colors.red,
                              ),
                              onPressed: () =>
                                  _removeFromWishlist(product.id.toString()),
                            ),
                          ],
                        ),
                        Text(
                          product.title ?? "",
                          style: textTheme.headlineSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          product.price.toMoney(),
                          style: textTheme.bodyLarge,
                        ).fontWeightBold().paddingOnly(top: 14),
                      ],
                    ),
                  ),
                ],
              ),
            ).onTapRoute(ProductDetailPage.path, data: product.id);
          },
          empty: Center(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.favorite,
                  size: 40,
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                ),
                Text(trans("No items found"),
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge!
                        .setColor(context, (color) => color.general.content))
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _removeFromWishlist(String productId) async {
    await removeWishlistProduct(productId: productId);
    if (!mounted) return;
    showToastNotification(
      context,
      title: trans('Success'),
      description: trans('Item removed'),
    );
    CollectionView.stateActions(WishlistPage.collectionState)
        .refreshData();
  }
}
