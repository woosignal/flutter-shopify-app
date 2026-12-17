//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// lib/bootstrap/theme.dart and lib/resources/themes/.
//
// The migration regrouped a flat list of colours into GeneralColors,
// AppBarColors, ButtonColors and friends. That is a refactor a customer would
// only notice as a wrong colour, so every group is checked against the value
// it is meant to produce, in both themes.
//
// The other thing worth pinning is where those values come from: the light and
// dark colours are getters that re-read the store's own colour map, so a
// merchant changing their brand colour in the WooSignal dashboard still
// repaints the app.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/bootstrap/theme.dart';
import 'package:flutter_app/resources/themes/color_styles.dart';
import 'package:flutter_app/resources/themes/dark/dark_theme_colors.dart';
import 'package:flutter_app/resources/themes/light/light_theme_colors.dart';

import 'support/fixtures.dart';
import 'test_app.dart';

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
  });

  nySetUp(() async {
    await resetAppState();
  });

  // ==========================================================================
  // Registration
  // ==========================================================================

  nyGroup('Registered themes', () {
    // These two ids are what the app already used. Adopting the boilerplate's
    // "light_theme" / "dark_theme" instead would reset every customer who has
    // already picked a mode, because the saved id would no longer match.
    nyTest('are the app\'s own ids, one light and one dark', () async {
      expect(appThemes.map((theme) => theme.id).toList(),
          ["default_light_theme", "default_dark_theme"]);
      expect(appThemes.map((theme) => theme.type).toList(),
          [NyThemeType.light, NyThemeType.dark]);
    });

    nyTest('both build a ThemeData', () async {
      for (BaseThemeConfig<ColorStyles> theme in appThemes) {
        expect(() => theme.theme(theme.colors), returnsNormally,
            reason: '${theme.id} did not build');
        expect(theme.theme(theme.colors), isA<ThemeData>());
      }
    });

    nyTest('the light theme is light and the dark theme is dark', () async {
      expect(appThemes.first.theme(appThemes.first.colors).brightness,
          Brightness.light);
      expect(appThemes.last.theme(appThemes.last.colors).brightness,
          Brightness.dark);
    });

    nyTest('Nylo knows about both of them', () async {
      expect(Nylo.getThemes().map((theme) => theme.id).toList(),
          ["default_light_theme", "default_dark_theme"]);
    });
  });

  // ==========================================================================
  // Grouped colours — light
  // ==========================================================================

  nyGroup('Light theme colours', () {
    late LightThemeColors colors;

    nySetUp(() {
      colors = LightThemeColors();
    });

    nyTest('general reads the store background and text colours', () async {
      expect(colors.general.background, const Color(0xFFFFFFFF));
      expect(colors.general.content, const Color(0xFF000000));
      expect(colors.general.primaryAccent, const Color(0xFF0045a0));
      expect(colors.general.surface, Colors.white);
      expect(colors.general.surfaceContent, Colors.black);
    });

    nyTest('the app bar reads its own two store colours', () async {
      expect(colors.appBar.background, const Color(0xFFFFFFFF));
      expect(colors.appBar.content, const Color(0xFF3a3d40));
    });

    nyTest('the bottom tab bar is fixed, not store-driven', () async {
      expect(colors.bottomTabBar.background, Colors.white);
      expect(colors.bottomTabBar.iconSelected, Colors.blue);
      expect(colors.bottomTabBar.iconUnselected, Colors.black54);
      expect(colors.bottomTabBar.labelSelected, Colors.black);
      expect(colors.bottomTabBar.labelUnselected, Colors.black45);
    });

    // The primary button follows the store's brand colour; the secondary one
    // reproduces the hard-coded pair the legacy SecondaryButton painted.
    nyTest('buttons take the store colour for primary, the legacy pair for '
        'secondary', () async {
      expect(colors.button.background, const Color(0xFF529cda));
      expect(colors.button.content, const Color(0xFFFFFFFF));
      expect(colors.button.secondaryBackground, const Color(0xFFF6F6F9));
      expect(colors.button.secondaryContent, Colors.black87);
    });

    nyTest('containers and toasts sit on white', () async {
      expect(colors.container.background, Colors.white);
      expect(colors.toastNotification.background, Colors.white);
    });
  });

  // ==========================================================================
  // Grouped colours — dark
  // ==========================================================================

  nyGroup('Dark theme colours', () {
    late DarkThemeColors colors;

    nySetUp(() {
      colors = DarkThemeColors();
    });

    nyTest('general reads the store\'s dark background and text', () async {
      expect(colors.general.background, const Color(0xFF212121));
      expect(colors.general.content, const Color(0xFFE1E1E1));
      expect(colors.general.primaryAccent, const Color(0xffa0baff));
      expect(colors.general.surface, Colors.white70);
    });

    nyTest('the app bar reads its own two store colours', () async {
      expect(colors.appBar.background, const Color(0xFF2C2C2C));
      expect(colors.appBar.content, const Color(0xFFFFFFFF));
    });

    nyTest('the bottom tab bar has its own dark palette', () async {
      expect(colors.bottomTabBar.background, const Color(0xFF232c33));
      expect(colors.bottomTabBar.iconSelected, Colors.white70);
      expect(colors.bottomTabBar.labelSelected, Colors.white);
    });

    // Deliberately the same secondary pair as the light theme: the legacy
    // SecondaryButton painted those two colours theme-independently.
    nyTest('buttons keep the same secondary pair as the light theme',
        () async {
      expect(colors.button.background, const Color(0xFFFFFFFF));
      expect(colors.button.content, const Color(0xFF232c33));
      expect(colors.button.secondaryBackground, const Color(0xFFF6F6F9));
      expect(colors.button.secondaryContent, Colors.black87);
    });

    nyTest('containers and toasts sit on their own greys', () async {
      expect(colors.container.background, const Color(0xFF4a4a4a));
      expect(colors.toastNotification.background, const Color(0xff3e4447));
    });
  });

  // ==========================================================================
  // Where the colours come from
  // ==========================================================================

  nyGroup('Remote theme colours', () {
    // Each group is a getter, not a field, so it re-reads
    // getThemeColorForTemplate() every time. A merchant changing their brand
    // colour in the WooSignal dashboard repaints the app on the next fetch
    // rather than on the next reinstall.
    nyTest('follow the store config, not a snapshot of it', () async {
      LightThemeColors colors = LightThemeColors();

      expect(colors.button.background, const Color(0xFF529cda));

      useStoreConfig(storeConfig(themeColors: {
        'light': {
          'background': '0xFF101010',
          'primary_text': '0xFF202020',
          'button_background': '0xFFFF0000',
          'button_text': '0xFF303030',
          'app_bar_background': '0xFF404040',
          'app_bar_text': '0xFF505050',
        },
        'dark': defaultThemeColors()['dark']
      }));

      expect(colors.button.background, const Color(0xFFFF0000));
      expect(colors.general.background, const Color(0xFF101010));
      expect(colors.appBar.content, const Color(0xFF505050));
    });

    // Before the store answers there is no colour map at all, and every page
    // still has to build.
    nyTest('fall back to white when the store sent no colours', () async {
      useStoreConfig(storeConfig(themeColors: {}));

      expect(LightThemeColors().general.background, Colors.white);
      expect(DarkThemeColors().appBar.background, Colors.white);
    });

    nyTest('the themes still build on that fallback', () async {
      useStoreConfig(storeConfig(themeColors: {}));

      for (BaseThemeConfig<ColorStyles> theme in appThemes) {
        expect(() => theme.theme(theme.colors), returnsNormally);
      }
    });
  });

  // ==========================================================================
  // What the built ThemeData carries through
  // ==========================================================================

  nyGroup('The built ThemeData', () {
    nyTest('paints the scaffold and app bar in the store colours', () async {
      ThemeData light = appThemes.first.theme(appThemes.first.colors);

      expect(light.scaffoldBackgroundColor, const Color(0xFFFFFFFF));
      expect(light.appBarTheme.backgroundColor, const Color(0xFFFFFFFF));
      expect(light.appBarTheme.iconTheme?.color, const Color(0xFF3a3d40));
      expect(light.appBarTheme.elevation, 1.0);
    });

    nyTest('gives the elevated button the store button colours', () async {
      ThemeData light = appThemes.first.theme(appThemes.first.colors);
      ButtonStyle? style = light.elevatedButtonTheme.style;

      expect(style?.backgroundColor?.resolve({}), const Color(0xFF529cda));
      expect(style?.foregroundColor?.resolve({}), const Color(0xFFFFFFFF));
    });

    nyTest('the dark theme paints its own scaffold', () async {
      ThemeData dark = appThemes.last.theme(appThemes.last.colors);

      expect(dark.scaffoldBackgroundColor, const Color(0xFF212121));
      expect(dark.appBarTheme.backgroundColor, const Color(0xFF2C2C2C));
    });

    nyTest('both themes carry a full text theme', () async {
      for (BaseThemeConfig<ColorStyles> theme in appThemes) {
        ThemeData data = theme.theme(theme.colors);

        expect(data.textTheme.bodyMedium, isNotNull);
        expect(data.textTheme.titleLarge, isNotNull);
        expect(data.textTheme.headlineMedium, isNotNull);
      }
    });
  });
}
