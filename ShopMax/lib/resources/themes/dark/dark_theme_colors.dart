import 'package:flutter/material.dart';
import '../../../bootstrap/helpers.dart';
import '/resources/themes/color_styles.dart';
import 'package:nylo_framework/nylo_framework.dart';

/* Dark Theme Colors
|--------------------------------------------------------------------------
| The colours read from themeColor(...) are set on your store's WooSignal
| dashboard, do not hardcode them.
|-------------------------------------------------------------------------- */

class DarkThemeColors extends ColorStyles {
  Map<String, dynamic>? get colors => getThemeColorForTemplate();

  Color themeColor(String key) {
    if (colors == null || (colors?.isEmpty ?? false)) {
      return Colors.white;
    }

    return Color(int.parse(colors?['dark'][key]));
  }

  // general
  @override
  GeneralColors get general => GeneralColors(
        background: themeColor('background'),
        content: themeColor('primary_text'),
        primaryAccent: const Color(0xffa0baff),
        surface: Colors.white70,
        surfaceContent: Colors.black,
      );

  // app bar
  @override
  AppBarColors get appBar => AppBarColors(
        background: themeColor('app_bar_background'),
        content: themeColor('app_bar_text'),
      );

  // bottom tab bar
  @override
  BottomTabBarColors get bottomTabBar => const BottomTabBarColors(
        background: Color(0xFF232c33),
        iconSelected: Colors.white70,
        iconUnselected: Colors.white60,
        labelSelected: Colors.white,
        labelUnselected: Colors.white54,
      );

  // buttons
  @override
  ButtonColors get button => ButtonColors(
        background: themeColor('button_background'),
        content: themeColor('button_text'),
        secondaryBackground: const Color(0xFFF6F6F9),
        secondaryContent: Colors.black87,
      );

  // containers
  @override
  ContainerColors get container =>
      const ContainerColors(background: Color(0xFF4a4a4a));

  // toast notification
  @override
  ToastNotificationColors get toastNotification =>
      const ToastNotificationColors(background: Color(0xff3e4447));
}
