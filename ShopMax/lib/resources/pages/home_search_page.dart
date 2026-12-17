//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import 'package:flutter/material.dart';
import '/resources/pages/product_search_page.dart';
import '/bootstrap/app_helper.dart';
import '/resources/widgets/buttons/buttons.dart';
import '/resources/widgets/safearea_widget.dart';
import 'package:nylo_framework/nylo_framework.dart';
import '/resources/widgets/woosignal_ui.dart';

class HomeSearchPage extends NyStatefulWidget {
  static RouteView path = ("/home-search", (_) => HomeSearchPage());

  HomeSearchPage({super.key}) : super(child: () => _HomeSearchPageState());
}

class _HomeSearchPageState extends NyPage<HomeSearchPage> {
  final TextEditingController _txtSearchController = TextEditingController();

  void _actionSearch() {
    String search = _txtSearchController.text;
    check((validators) {
      validators.add(FormValidator.notEmpty().that(search, "search"));
    }, onValidationError: (_) {
      showToastSorry(description: trans("Please enter a search term"));
    }, onSuccess: () {
          routeTo(ProductSearchPage.path, data: search, onPop: (value) {
            if (["notic", "compo"]
                    .contains(AppHelper.instance.shopifyAppConfig?.theme) ==
                false) {
              Navigator.pop(context);
            }
          });
        });
  }

  @override
  Widget view(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: StoreLogo(height: 55),
        centerTitle: true,
      ),
      body: SafeAreaWidget(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              decoration: InputDecoration(
                prefixIcon: Icon(Icons.search),
                filled: true,
                fillColor: Colors.grey.shade100,
              ),
              controller: _txtSearchController,
              style: Theme.of(context).textTheme.displaySmall,
              keyboardType: TextInputType.text,
              autocorrect: false,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
            ),
            Container(
              margin: EdgeInsets.only(top: 10),
              child: Button.primary(
                text: trans("Search"),
                onPressed: _actionSearch,
              ),
            )
          ],
        ),
      ),
    );
  }
}
