//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// A starting point for your own tests.
//
// Run every test:      flutter test
// Run just this file:  flutter test test/example_test.dart
//
// Documentation: https://nylo.dev/docs/7.x/testing

import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/app/forms/login_form.dart';
import 'package:flutter_app/app/forms/register_form.dart';
import 'package:flutter_app/config/app.dart';
import 'package:flutter_app/config/storage_keys.dart';
import 'package:flutter_app/resources/pages/home_page.dart';
import 'package:flutter_app/resources/pages/login_page.dart';

import 'test_app.dart';

void main() {
  // Sets up the test bindings, mocks the platform channels and stops
  // Google Fonts from reaching the network.
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
  });

  // ==========================================================================
  // Environment
  // ==========================================================================

  nyGroup('Environment', () {
    nyTest('the generated env is readable', () async {
      expectEnvSet('APP_NAME');
      expectEnvSet('APP_ENV');
      expectEnvSet('WOOSIGNAL_APP_KEY');
    });

    nyTest('AppConfig reads through to the env', () async {
      expect(AppConfig.appName, getEnv('APP_NAME'));
      expect(AppConfig.assetPath, "assets");
      expect(AppConfig.apiBaseUrl, isNotEmpty);
    });

    nyTest('is in test mode', () async {
      expectTestMode();
    });
  });

  // ==========================================================================
  // Routing
  // ==========================================================================

  nyGroup('Routing', () {
    nyTest('the routes the app navigates to are registered', () async {
      expectRoutesExist([
        HomePage.path.name,
        LoginPage.path.name,
      ]);
    });
  });

  // ==========================================================================
  // Forms
  // ==========================================================================

  nyGroup('Forms', () {
    // NyFormActions carries the form's name, so a page can submit without
    // repeating the string. If the two ever drift, submit() silently does
    // nothing - hence the assertion.
    nyTest('form actions address the form that is actually registered',
        () async {
      expect(LoginForm.actions.formName, LoginForm().formName);
      expect(RegisterForm.actions.formName, RegisterForm().formName);
    });

    nyTest('a form keeps its name when one is passed explicitly', () async {
      expect(LoginForm(name: "checkout_login").formName, "checkout_login");
    });
  });

  // ==========================================================================
  // Storage
  // ==========================================================================

  nyGroup('Storage', () {
    nyTest('can seed the Backpack with test data', () async {
      NyTest.seedBackpack({
        'onboarding_complete': true,
      });

      expectBackpackContains('onboarding_complete', value: true);
    });

    nyTest('a storage key round trips', () async {
      await NyStorage.save(StorageKeysConfig.userToken, "tok_abc");

      expect(await NyStorage.read(StorageKeysConfig.userToken), "tok_abc");
    });
  });

  // ==========================================================================
  // Time travel
  // ==========================================================================

  nyGroup('Time travel', () {
    nyTest('can freeze time', () async {
      NyTest.travel(DateTime(2025, 6, 15, 10, 30));

      expect(NyTime.now().year, 2025);
      expect(NyTime.now().month, 6);
      expect(NyTime.now().day, 15);

      NyTest.travelBack();
    });
  });
}
