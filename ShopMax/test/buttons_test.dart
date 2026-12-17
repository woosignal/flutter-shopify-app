//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// Guards lib/resources/widgets/buttons/.
//
// Button.primary / Button.secondary / Button.textOnly replaced the store's
// pre-v7 PrimaryButton / SecondaryButton / LinkButton, and they are supposed to
// be pixel-for-pixel the same. These tests pin the properties that made those
// buttons look the way they do - the 55/49pt responsive height, the 12pt
// radius, no elevation and no shadow, the AutoSizeText label - so a later
// re-sync with the Nylo boilerplate cannot quietly restyle every button in the
// app. They also pin the loading behaviour the pages depend on.

import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/resources/widgets/app_loader_widget.dart';
import 'package:flutter_app/resources/widgets/buttons/buttons.dart';

import 'test_app.dart';

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
  });

  /// Pump [child] at a given screen width, so the responsive height rule can
  /// be exercised on both sides of the 385pt breakpoint.
  Future<void> pumpAt(WidgetTester tester, Widget child,
      {required double width}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: child)),
    ));
    await tester.pump();
  }

  // ==========================================================================
  // Button.primary - reproduces the pre-v7 PrimaryButton / WooSignalButton
  // ==========================================================================

  nyGroup('Button.primary', () {
    nyWidgetTest('is 55pt tall and full width on a regular screen',
        (tester) async {
      await pumpAt(tester, Button.primary(text: 'Checkout', onPressed: () {}),
          width: 420);

      Size size = tester.getSize(find.byType(ElevatedButton));
      expect(size.height, 55.0);
      expect(size.width, 420.0, reason: 'the button should span the screen');
    });

    nyWidgetTest('drops to 49pt on a screen narrower than 385pt',
        (tester) async {
      await pumpAt(tester, Button.primary(text: 'Checkout', onPressed: () {}),
          width: 360);

      expect(tester.getSize(find.byType(ElevatedButton)).height, 49.0);
    });

    nyWidgetTest('has a 12pt radius, no elevation and no shadow',
        (tester) async {
      await pumpAt(tester, Button.primary(text: 'Checkout', onPressed: () {}),
          width: 420);

      ElevatedButton button = tester.widget(find.byType(ElevatedButton));
      ButtonStyle style = button.style!;
      Set<WidgetState> none = <WidgetState>{};

      expect(style.shape?.resolve(none),
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)));
      expect(style.elevation?.resolve(none), 0);
      expect(style.shadowColor?.resolve(none), Colors.transparent);
      expect(style.padding?.resolve(none), EdgeInsets.all(8));
    });

    nyWidgetTest('labels with AutoSizeText, 2 lines wide / 1 line narrow',
        (tester) async {
      await pumpAt(tester, Button.primary(text: 'Checkout', onPressed: () {}),
          width: 420);
      expect(tester.widget<AutoSizeText>(find.byType(AutoSizeText)).maxLines, 2);

      await pumpAt(tester, Button.primary(text: 'Checkout', onPressed: () {}),
          width: 360);
      expect(tester.widget<AutoSizeText>(find.byType(AutoSizeText)).maxLines, 1);
    });

    nyWidgetTest('isLoading swaps the label for the app loader and disables it',
        (tester) async {
      await pumpAt(
          tester,
          Button.primary(text: 'Checkout', onPressed: () {}, isLoading: true),
          width: 420);

      expect(find.byType(AppLoaderWidget), findsOneWidget);
      expect(find.text('Checkout'), findsNothing);
      expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
          isNull);
    });

    nyWidgetTest('an async onPressed locks the button and shows the loader',
        (tester) async {
      bool ran = false;

      await pumpAt(
          tester,
          Button.primary(
              text: 'Checkout',
              onPressed: () async {
                ran = true;
                await Future.delayed(const Duration(milliseconds: 50));
              }),
          width: 420);

      expect(find.byType(AppLoaderWidget), findsNothing);

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      expect(ran, isTrue);
      // The in-button loader, not a skeleton, is what this app shows.
      expect(find.byType(AppLoaderWidget), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AppLoaderWidget), findsNothing);
      expect(find.text('Checkout'), findsOneWidget);
    });
  });

  // ==========================================================================
  // Button.secondary - reproduces the pre-v7 SecondaryButton
  // ==========================================================================

  nyGroup('Button.secondary', () {
    nyWidgetTest('keeps the legacy 0xFFF6F6F9 / black87 pair', (tester) async {
      await pumpAt(
          tester, Button.secondary(text: 'Select country', onPressed: () {}),
          width: 420);

      ElevatedButton button = tester.widget(find.byType(ElevatedButton));
      expect(button.style?.backgroundColor?.resolve(<WidgetState>{}),
          const Color(0xFFF6F6F9));

      AutoSizeText label = tester.widget(find.byType(AutoSizeText));
      expect(label.style?.color, Colors.black87);
    });

    nyWidgetTest('shares the primary button\'s box', (tester) async {
      await pumpAt(
          tester, Button.secondary(text: 'Select country', onPressed: () {}),
          width: 420);

      expect(tester.getSize(find.byType(ElevatedButton)).height, 55.0);
      expect(
          tester
              .widget<ElevatedButton>(find.byType(ElevatedButton))
              .style
              ?.elevation
              ?.resolve(<WidgetState>{}),
          0);
    });
  });

  // ==========================================================================
  // Button.textOnly - reproduces the pre-v7 LinkButton
  // ==========================================================================

  nyGroup('Button.textOnly', () {
    nyWidgetTest('is a transparent full-width InkWell of plain text',
        (tester) async {
      await pumpAt(tester, Button.textOnly(text: 'Back', onPressed: () {}),
          width: 420);

      expect(find.byType(InkWell), findsOneWidget);
      // The link button never used AutoSizeText.
      expect(find.byType(AutoSizeText), findsNothing);
      expect(find.text('Back'), findsOneWidget);
      expect(tester.getSize(find.byType(InkWell)).height, 55.0);
    });

    nyWidgetTest('follows the same 49pt narrow-screen rule', (tester) async {
      await pumpAt(tester, Button.textOnly(text: 'Back', onPressed: () {}),
          width: 360);

      expect(tester.getSize(find.byType(InkWell)).height, 49.0);
    });

    nyWidgetTest('shows no loader while an async action runs', (tester) async {
      await pumpAt(
          tester,
          Button.textOnly(
              text: 'Retry',
              onPressed: () async {
                await Future.delayed(const Duration(milliseconds: 50));
              }),
          width: 420);

      await tester.tap(find.byType(InkWell));
      await tester.pump();

      // The legacy LinkButton never had a loading state - the label stays put,
      // only the tap is removed.
      expect(find.byType(AppLoaderWidget), findsNothing);
      expect(find.text('Retry'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
