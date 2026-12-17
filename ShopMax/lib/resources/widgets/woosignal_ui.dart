//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:woosignal_shopify_api/models/response/product_search.dart';
import '/bootstrap/app_helper.dart';
import '/bootstrap/extensions.dart';
import '/bootstrap/helpers.dart';
import '../pages/product_detail_page.dart';
import '/resources/widgets/cached_image_widget.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/shopify_product_response.dart';

class CheckoutRowLine extends StatelessWidget {
  const CheckoutRowLine(
      {super.key,
      required this.heading,
      required this.leadImage,
      required this.leadTitle,
      required this.action,
      this.showBorderBottom = true});

  final String heading;
  final String? leadTitle;
  final Widget leadImage;
  final Function() action;
  final bool showBorderBottom;

  @override
  Widget build(BuildContext context) => Container(
        height: 125,
        padding: EdgeInsets.all(8),
        decoration: showBorderBottom == true
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.black12, width: 1),
                ),
              )
            : BoxDecoration(),
        child: InkWell(
          onTap: action,
          borderRadius: BorderRadius.circular(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  heading,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .copyWith(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              Flexible(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: <Widget>[
                          leadImage,
                          Expanded(
                            child: Container(
                              padding: EdgeInsets.only(left: 15),
                              margin: EdgeInsets.only(right: 10),
                              child: Text(
                                leadTitle!,
                                style: Theme.of(context).textTheme.titleMedium,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                softWrap: false,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios),
                  ],
                ),
              )
            ],
          ),
        ),
      );
}

class TextEditingRow extends StatelessWidget {
  const TextEditingRow(
      {super.key,
      this.heading,
      this.controller,
      this.shouldAutoFocus,
      this.keyboardType,
      this.obscureText,
      this.dummyData});

  final String? heading;
  final TextEditingController? controller;
  final bool? shouldAutoFocus;
  final TextInputType? keyboardType;
  final bool? obscureText;
  final String? dummyData;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(2),
        height: heading == null ? 50 : 88,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (heading != null)
              Flexible(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 2),
                  child: AutoSizeText(
                    heading!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyLarge!
                        .copyWith(color: context.color.general.content),
                  ),
                ),
              ),
            Flexible(
              child: InputField(
                controller: controller!,
                style: Theme.of(context).textTheme.titleMedium,
                keyboardType: keyboardType ?? TextInputType.text,
                autoFocus: shouldAutoFocus ?? false,
                obscureText: obscureText ?? false,
                textCapitalization: TextCapitalization.sentences,
                dummyData: dummyData,
              ),
            )
          ],
        ),
      );
}

class CheckoutMetaLine extends StatelessWidget {
  const CheckoutMetaLine({super.key, this.title, this.amount});

  final String? title, amount;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              flex: 3,
              child: AutoSizeText(title!,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .copyWith(fontWeight: FontWeight.bold)),
            ),
            Flexible(
              flex: 3,
              child:
                  Text(amount!, style: Theme.of(context).textTheme.bodyLarge),
            )
          ],
        ),
      );
}

List<BoxShadow> wsBoxShadow({double? blurRadius}) => [
      BoxShadow(
        color: Color(0xFFE8E8E8),
        blurRadius: blurRadius ?? 15.0,
        spreadRadius: 0,
        offset: Offset(
          0,
          0,
        ),
      )
    ];

class ProductItem extends StatelessWidget {
  const ProductItem({
    super.key,
    this.featureImage,
    this.name,
    this.price,
    this.productAddedAt,
    this.onTap,
    this.comparePrice,
    this.productId,
    this.height = 280,
  });

  /// Create a product item from a [ShopifyProduct] object.
  ProductItem.fromShopifyProduct(ShopifyProduct product,
      {super.key, this.onTap, this.height = 280})
      : featureImage = product.featuredImage?.url,
        name = product.title,
        price = product.priceRange?.minVariantPrice?.amount,
        productId = product.uId.toString(),
        comparePrice = product.compareAtPriceRange?.minVariantPrice?.amount,
        productAddedAt = product.createdAt.toDateTime();

  ProductItem.fromShopifyProductSearch(ProductSearch product,
      {super.key, this.onTap, this.height = 280})
      : featureImage = product.featuredImage?.url,
        name = product.title,
        price = product.priceRange?.minVariantPrice?.amount,
        productId = product.uId.toString(),
        comparePrice = product.compareAtPriceRange?.minVariantPrice?.amount,
        productAddedAt = product.createdAt.toDateTime();

  bool get isOnSale =>
      double.parse(comparePrice ?? "0") > double.parse(price ?? "0");

  final Function? onTap;
  final DateTime? productAddedAt;
  final String? name;
  final String? featureImage;
  final String? comparePrice;
  final String? productId;
  final double height;
  final String? price;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 280,
      child: ListView(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: 180,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3.0),
              child: Stack(
                children: [
                  Container(
                    color: Colors.grey[100],
                    height: double.infinity,
                    width: double.infinity,
                  ),
                  CachedImageWidget(
                    image:
                        (featureImage ?? getEnv("PRODUCT_PLACEHOLDER_IMAGE")),
                    fit: BoxFit.contain,
                    height: height,
                    width: double.infinity,
                  ),
                  if (productAddedAt.isNewProduct())
                    Container(
                      padding: EdgeInsets.all(4),
                      decoration: BoxDecoration(color: Colors.black),
                      child: Text(
                        "New",
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  if (isOnSale)
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white70,
                        ),
                        child: RichText(
                          textAlign: TextAlign.center,
                          text: TextSpan(
                            text: '',
                            style: Theme.of(context).textTheme.bodyLarge,
                            children: <TextSpan>[
                              TextSpan(
                                text:
                                    "${workoutSaleDiscount(salePrice: price, priceBefore: comparePrice)}% ${trans("off")}",
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyLarge!
                                    .copyWith(
                                      color: Colors.black,
                                      fontSize: 13,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 50,
            child: Text(
              name ?? "",
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(fontSize: 15),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            padding: EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                AutoSizeText(
                  "${price.toMoney()} ",
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge!
                      .copyWith(fontWeight: FontWeight.w800),
                  textAlign: TextAlign.left,
                ),
                if (isOnSale)
                  RichText(
                    text: TextSpan(children: [
                      TextSpan(
                        text: '${trans("Was")}: ',
                        style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                              fontSize: 11,
                            ),
                      ),
                      TextSpan(
                        text: comparePrice.toMoney(),
                        style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                              decoration: TextDecoration.lineThrough,
                              color: Colors.grey,
                              fontSize: 11,
                            ),
                      ),
                    ]),
                  ),
              ].toList(),
            ),
          ),
        ],
      ),
    ).onTap(() => routeTo(ProductDetailPage.path, data: productId));
  }
}

void wsModalBottom(BuildContext context,
    {String? title, Widget? bodyWidget, Widget? extraWidget}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (builder) {
      return SafeArea(
        child: Container(
          height: double.infinity,
          width: double.infinity,
          color: Colors.transparent,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: context.color.general.background,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(10.0),
                topRight: const Radius.circular(10.0),
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    title!,
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.left,
                  ),
                ),
                Expanded(
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      boxShadow:
                          (Theme.of(context).brightness == Brightness.light)
                              ? wsBoxShadow()
                              : null,
                      color: context.color.general.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: bodyWidget,
                  ),
                ),
                ?extraWidget
              ],
            ),
          ),
        ),
      );
    },
  );
}

class ShopifyCheckoutTotal extends StatelessWidget {
  const ShopifyCheckoutTotal({super.key, this.title, required this.total});

  final String? title;

  /// The formatted checkout total, e.g. from `CheckoutSession.total()`.
  /// Kept by the caller so a rebuild does not re-read it and blank the row.
  final Future<String> total;

  @override
  Widget build(BuildContext context) => FutureWidget<String>(
        future: total,
        child: (BuildContext context, data) => Padding(
          padding: EdgeInsets.only(bottom: 0, top: 15),
          child: CheckoutMetaLine(title: title, amount: data),
        ),
        loadingStyle: LoadingStyle.none(),
      );
}

class ShopifyCheckoutTaxTotal extends StatelessWidget {
  const ShopifyCheckoutTaxTotal({super.key, required this.taxAmount});

  /// The unformatted tax amount, e.g. from `Cart.taxAmount()`. Kept by the
  /// caller so a rebuild does not re-read it and blank the row.
  final Future<String> taxAmount;

  @override
  Widget build(BuildContext context) {
    return FutureWidget<String>(
      future: taxAmount,
      child: (BuildContext context, data) {
        if (parseWcPrice(data) <= 0) {
          return SizedBox.shrink();
        }
        return Padding(
          padding: EdgeInsets.only(bottom: 0, top: 0),
          child: CheckoutMetaLine(
            title: trans("Tax"),
            amount: formatStringCurrency(total: data),
          ),
        );
      },
      // Matches the total and subtotal rows either side of it: no spinner
      // flash on the checkout summary.
      loadingStyle: LoadingStyle.none(),
    );
  }
}

class ShopifyCheckoutSubtotal extends StatelessWidget {
  const ShopifyCheckoutSubtotal(
      {super.key, this.title, required this.subtotal});

  final String? title;

  /// The formatted subtotal, e.g. from `Cart.getSubtotal()`. Kept by the
  /// caller so a rebuild does not re-read it and blank the row.
  final Future<String> subtotal;

  @override
  Widget build(BuildContext context) => FutureWidget<String>(
        future: subtotal,
        child: (BuildContext context, data) => Padding(
          padding: EdgeInsets.only(bottom: 0, top: 0),
          child: CheckoutMetaLine(
            title: title,
            amount: data,
          ),
        ),
        loadingStyle: LoadingStyle.none(),
      );
}

class StoreLogo extends StatelessWidget {
  const StoreLogo(
      {super.key,
      this.height = 100,
      this.width = 100,
      this.showBgWhite = true});

  final bool showBgWhite;
  final double height;
  final double width;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
            color: showBgWhite ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(5)),
        child: CachedImageWidget(
          image: AppHelper.instance.shopifyAppConfig?.appLogo,
          height: height,
          placeholder: SizedBox(height: height, width: width),
        ),
      );
}
