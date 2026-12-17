//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:bubble_tab_indicator/bubble_tab_indicator.dart';
import 'package:flutter/material.dart';
import '/bootstrap/helpers.dart';
import '/resources/widgets/account_detail_orders_widget.dart';
import '/resources/widgets/account_detail_settings_widget.dart';
import '/resources/widgets/safearea_widget.dart';
import '/resources/widgets/woosignal_ui.dart';
import 'package:nylo_framework/nylo_framework.dart';
import 'package:woosignal_shopify_api/models/response/auth/auth_customer_info.dart';
import '/bootstrap/extensions.dart';

class AccountLandingPage extends NyStatefulWidget {
  static RouteView path = ("/account-landing", (_) => AccountLandingPage());

  AccountLandingPage({super.key})
      : super(child: () => _AccountLandingPageState());
}

class _AccountLandingPageState extends NyPage<AccountLandingPage>
    with SingleTickerProviderStateMixin {
  bool showLeadingBackButton = false;
  TabController? _tabController;

  int _currentTabIndex = 0;
  AuthCustomerInfo? _customerInfo;

  @override
  bool get stateManaged => true;

  @override
  Map<String, Function> get stateActions => {
        "refresh": () async {
          await _fetchCustomer();
          setState(() {});
        },
      };

  @override
  get init => () async {
        await _fetchCustomer();
        _tabController = TabController(vsync: this, length: 2);
      };

  Future<void> _fetchCustomer() async {
    _customerInfo = await appWooSignalShopify((api) => api.authCustomer());
  }

  @override
  Widget view(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: showLeadingBackButton
            ? Container(
                margin: EdgeInsets.only(left: 0),
                child: IconButton(
                  icon: Icon(Icons.arrow_back_ios),
                  onPressed: () => Navigator.pop(context),
                ),
              )
            : Container(),
        title: Text(trans("Account")),
        centerTitle: true,
      ),
      resizeToAvoidBottomInset: false,
      body: SafeAreaWidget(
        child: Column(
          children: <Widget>[
            Container(
              margin: EdgeInsets.only(top: 10, bottom: 10),
              padding: EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: (Theme.of(context).brightness == Brightness.light)
                    ? wsBoxShadow()
                    : null,
                color: context.color.container.background,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: <Widget>[
                      Container(
                        margin: EdgeInsets.only(top: 10),
                        height: 90,
                        width: 90,
                        child: Icon(
                          Icons.account_circle_rounded,
                          size: 65,
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: 16),
                          child: Text(
                            // `||` here was always true, so a customer whose
                            // name Shopify did not return - or whose details
                            // failed to load - saw the literal "null null".
                            [_customerInfo?.firstName, _customerInfo?.lastName]
                                .where((t) => (t != null && t != ""))
                                .toList()
                                .join(" "),
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: TabBar(
                      tabs: [
                        Tab(text: trans("Orders")),
                        Tab(text: trans("Settings")),
                      ],
                      controller: _tabController,
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelColor: Colors.white,
                      unselectedLabelColor: Colors.black87,
                      indicator: BubbleTabIndicator(
                        indicatorHeight: 30.0,
                        indicatorRadius: 5,
                        indicatorColor: Colors.black87,
                        tabBarIndicatorSize: TabBarIndicatorSize.tab,
                      ),
                      onTap: _tabsTapped,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _currentTabIndex,
                children: [
                  AccountDetailOrders(),
                  AccountDetailSettings(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  void _tabsTapped(int i) {
    setState(() {
      _currentTabIndex = i;
    });
  }
}
