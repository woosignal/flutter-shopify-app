import 'package:flutter/material.dart';
import '../../../bootstrap/helpers.dart';
import '/resources/themes/color_styles.dart';
import 'package:nylo_framework/nylo_framework.dart';

/* Light Theme Colors
|--------------------------------------------------------------------------
| The colours read from themeColor(...) are set on your store's WooSignal
| dashboard, do not hardcode them.
|-------------------------------------------------------------------------- */

class LightThemeColors extends ColorStyles {
  Map<String, dynamic>? get colors => getThemeColorForTemplate();

  Color themeColor(String key) {
    if (colors == null || (colors?.isEmpty ?? false)) {
      return Colors.white;
    }

    return Color(int.parse(colors?['light'][key]));
  }

  // general
  @override
  GeneralColors get general => GeneralColors(
        background: themeColor('background'),
        content: themeColor('primary_text'),
        primaryAccent: const Color(0xFF0045a0),
        surface: Colors.white,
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
        background: Colors.white,
        iconSelected: Colors.blue,
        iconUnselected: Colors.black54,
        labelSelected: Colors.black,
        labelUnselected: Colors.black45,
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
      const ContainerColors(background: Colors.white);

  // toast notification
  @override
  ToastNotificationColors get toastNotification =>
      const ToastNotificationColors(background: Colors.white);
}
