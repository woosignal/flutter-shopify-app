import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '/bootstrap/extensions.dart';
import '/config/design.dart';
import '/resources/themes/color_styles.dart';
import 'default_text_theme.dart';
import 'package:nylo_framework/nylo_framework.dart';

/* Base Theme Builder
|--------------------------------------------------------------------------
| Shared theme configuration for the light and dark themes.
| Theme Config - bootstrap/theme.dart
|
| Every field below reproduces what light_theme.dart / dark_theme.dart
| produced before they were merged here - the [isDark] branches mark the
| only places the two themes ever differed.
|-------------------------------------------------------------------------- */

ThemeData buildAppTheme(ColorStyles color, {required Brightness brightness}) {
  final bool isDark = brightness == Brightness.dark;

  TextTheme textTheme = getAppTextTheme(
      DesignConfig.appFont, defaultTextTheme.merge(_textTheme(color, isDark)));

  return ThemeData(
    useMaterial3: true,
    primaryColor: color.general.content,
    primaryColorLight: isDark ? null : color.general.primaryAccent,
    primaryColorDark: isDark ? color.general.content : null,
    focusColor: color.general.content,
    scaffoldBackgroundColor: color.general.background,
    hintColor: isDark ? null : color.general.primaryAccent,
    brightness: isDark ? Brightness.dark : null,
    dividerTheme:
        isDark ? null : DividerThemeData(color: Colors.grey[100]),
    appBarTheme: AppBarTheme(
      surfaceTintColor: Colors.transparent,
      backgroundColor: color.appBar.background,
      titleTextStyle:
          textTheme.titleLarge!.copyWith(color: color.appBar.content),
      iconTheme: IconThemeData(color: color.appBar.content),
      elevation: 1.0,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    buttonTheme: ButtonThemeData(
      buttonColor: isDark ? color.general.primaryAccent : color.button.content,
      colorScheme: ColorScheme.light(primary: color.button.background),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: color.general.content),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: TextButton.styleFrom(
          foregroundColor: color.button.content,
          backgroundColor: color.button.background),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: color.bottomTabBar.background,
      unselectedIconTheme:
          IconThemeData(color: color.bottomTabBar.iconUnselected),
      selectedIconTheme: IconThemeData(color: color.bottomTabBar.iconSelected),
      unselectedLabelStyle: TextStyle(color: color.bottomTabBar.labelUnselected),
      selectedLabelStyle: TextStyle(color: color.bottomTabBar.labelSelected),
      selectedItemColor: color.bottomTabBar.labelSelected,
    ),
    textTheme: textTheme,
    colorScheme: isDark
        ? ColorScheme.dark(
            primary: color.general.primaryAccent,
            onSurface: Colors.black,
          )
        : ColorScheme.light(
            surface: color.general.background,
            onSecondary: Colors.white,
            primary: color.general.primaryAccent,
          ),
  );
}

/* Text Theme
|-------------------------------------------------------------------------*/

TextTheme _textTheme(ColorStyles colors, bool isDark) {
  if (isDark) {
    TextTheme textTheme = const TextTheme().apply(
        displayColor: colors.general.content,
        bodyColor: colors.general.content);
    return textTheme.copyWith(
        titleLarge: TextStyle(color: colors.general.content.applyOpacity(0.8)),
        labelLarge: TextStyle(color: colors.general.content.applyOpacity(0.8)),
        bodySmall: TextStyle(color: colors.general.content.applyOpacity(0.8)),
        bodyMedium: TextStyle(color: colors.general.content.applyOpacity(0.8)));
  }

  TextTheme textTheme =
      const TextTheme().apply(displayColor: colors.general.content);
  return textTheme.copyWith(
      labelLarge: TextStyle(color: colors.general.content.applyOpacity(0.8)));
}
