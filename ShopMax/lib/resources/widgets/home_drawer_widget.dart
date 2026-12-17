//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import '/resources/pages/browse_categories_page.dart';
import 'package:woosignal_shopify_api/models/response/collection_item_response.dart';
import '/bootstrap/app_helper.dart';
import '/bootstrap/helpers.dart';
import '/resources/pages/account_landing_page.dart';
import '/resources/pages/cart_page.dart';
import '/resources/pages/wishlist_page.dart';
import '/resources/widgets/app_version_widget.dart';
import '/resources/widgets/cached_image_widget.dart';
import '/resources/widgets/woosignal_ui.dart';
import 'package:nylo_framework/theme/helper/ny_theme.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/menu_link.dart';
import 'package:woosignal_shopify_api/models/response/woosignal_app.dart';
import '/bootstrap/extensions.dart';

class HomeDrawerWidget extends StatefulWidget {
  const HomeDrawerWidget(
      {super.key, required this.wooSignalApp, required this.collections});

  final WooSignalApp? wooSignalApp;
  final List<Collections> collections;

  @override
  createState() => _HomeDrawerWidgetState();
}

class _HomeDrawerWidgetState extends NyState<HomeDrawerWidget> {
  List<MenuLink> _menuLinks = [];
  String? _themeType;
  Color? get iconStyle => color(light: Colors.black, dark: Colors.white);

  @override
  get init => () {
        _menuLinks = AppHelper.instance.shopifyAppConfig?.menuLinks ?? [];
        _themeType = AppHelper.instance.shopifyAppConfig?.theme;
      };

  @override
  Widget view(BuildContext context) {
    bool isDark = (Theme.of(context).brightness == Brightness.dark);
    return Drawer(
      // Material rather than Container: a ColoredBox between the Drawer's own
      // Material and these ListTiles hides their ink splash, and Flutter
      // asserts on it in debug. Same painted background either way.
      child: Material(
        color: context.color.general.background,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            DrawerHeader(
              decoration: BoxDecoration(
                color: context.color.general.background,
              ),
              child: Center(child: StoreLogo()),
            ),
            if (widget.collections.isNotEmpty)
              Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(left: 16, top: 8, bottom: 8),
                      child: Text(
                        trans("Categories"),
                        style: Theme.of(context).textTheme.titleSmall!.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                        textAlign: TextAlign.left,
                      ),
                    ),
                    ...widget.collections.map((collection) {
                      return ListTile(
                        title: Text(
                          collection.title ?? "",
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium!
                              .copyWith(fontSize: 16),
                        ),
                        trailing: Icon(Icons.keyboard_arrow_right_rounded,
                            color: iconStyle),
                        onTap: () {
                          routeTo(BrowseCategoriesPage.path, data: collection);
                        },
                      );
                    })
                  ]),
            if (["compo"].contains(_themeType) == false)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(left: 16, top: 8, bottom: 8),
                    child: Text(
                      trans("Menu"),
                    ).titleSmall(
                        fontWeight: FontWeight.w600,
                        color: color(light: Colors.black, dark: Colors.white)),
                  ),
                  ListTile(
                    title: Text(
                      trans("Profile"),
                    ).bodyMedium(fontSize: 16),
                    leading: Icon(Icons.account_circle, color: iconStyle),
                    onTap: _actionProfile,
                  ),
                  if (widget.wooSignalApp?.wishlistEnabled == true)
                    ListTile(
                      title: Text(
                        trans("Wishlist"),
                      ).bodyMedium(fontSize: 16),
                      leading: Icon(Icons.favorite_border, color: iconStyle),
                      onTap: _actionWishlist,
                    ),
                  ListTile(
                    title: Text(
                      trans("Cart"),
                    ).bodyMedium(fontSize: 16),
                    leading: Icon(Icons.shopping_cart, color: iconStyle),
                    onTap: _actionCart,
                  ),
                ],
              ),
            if (widget.wooSignalApp?.appTermsLink != null &&
                widget.wooSignalApp?.appPrivacyLink != null)
              Padding(
                padding: EdgeInsets.only(left: 16, top: 8, bottom: 8),
                child: Text(
                  trans("About Us"),
                ).titleSmall(fontWeight: FontWeight.w600, color: iconStyle),
              ),
            if (widget.wooSignalApp?.appTermsLink != null &&
                (widget.wooSignalApp?.appTermsLink?.isNotEmpty ?? false))
              ListTile(
                title: Text(
                  trans("Terms and conditions"),
                ).bodyMedium(fontSize: 16),
                leading: Icon(Icons.menu_book_rounded, color: iconStyle),
                trailing:
                    Icon(Icons.keyboard_arrow_right_rounded, color: iconStyle),
                onTap: _actionTerms,
              ),
            if (widget.wooSignalApp?.appPrivacyLink != null &&
                (widget.wooSignalApp?.appPrivacyLink?.isNotEmpty ?? false))
              ListTile(
                title: Text(
                  trans("Privacy policy"),
                ).bodyMedium(fontSize: 16),
                trailing: Icon(Icons.keyboard_arrow_right_rounded),
                leading: Icon(Icons.account_balance, color: iconStyle),
                onTap: _actionPrivacy,
              ),
            ListTile(
              title: Text(trans((isDark ? "Light Mode" : "Dark Mode")))
                  .bodyMedium(fontSize: 16),
              leading: Icon(Icons.brightness_4_rounded, color: iconStyle),
              onTap: () {
                // NyTheme.set rebuilds the tree itself (NyThemeProvider listens
                // on NyThemeManager.themeNotifier) - no setState needed.
                NyTheme.set(context,
                    id: isDark ? "default_light_theme" : "default_dark_theme");
              },
            ),
            if (_menuLinks.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(left: 16, top: 8, bottom: 8),
                child: Text(
                  trans("Social"),
                ).titleSmall(),
              ),
            ..._menuLinks
                .where((element) => element.label != "")
                .map((menuLink) => ListTile(
                      title: Text(menuLink.label,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium!
                              .copyWith(fontSize: 16)),
                      leading: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: CachedImageWidget(
                          image: menuLink.iconUrl,
                          width: 40,
                        ),
                      ),
                      onTap: () async => await openUrl(menuLink.linkUrl,
                          mode: UrlLaunchModeType.platformDefault),
                    )),
            ListTile(
              title: Text(
                "Change language".tr(),
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .copyWith(fontSize: 16),
              ),
              leading: Icon(Icons.language, color: iconStyle),
              onTap: () {
                LanguageSwitcher.showBottomModal(context);
              },
            ),
            ListTile(
              title: AppVersionWidget(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _actionTerms() =>
      openBrowserTab(url: widget.wooSignalApp!.appTermsLink!);

  Future<void> _actionPrivacy() =>
      openBrowserTab(url: widget.wooSignalApp!.appPrivacyLink!);

  Future<void> _actionProfile() async {
    Navigator.pop(context);
    routeTo(AccountLandingPage.path);
  }

  Future<void> _actionWishlist() async {
    Navigator.pop(context);
    routeTo(WishlistPage.path);
  }

  void _actionCart() {
    Navigator.pop(context);
    routeTo(CartPage.path);
  }
}
