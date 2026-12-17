import 'package:flutter/material.dart';
import 'package:nylo_framework/theme/helper/ny_theme.dart';
import 'package:nylo_framework/nylo_framework.dart';

class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    bool isThemeDark = context.isThemeDark;

    if (context.isDeviceInDarkMode) {
      return Container(
        width: double.infinity,
        margin: EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text("Dark Mode".tr(), textAlign: TextAlign.center)
                .fontWeightBold(),
            Text(
                "Your device is in Dark Mode, turn off Dark Mode from your device settings to change the theme"
                    .tr(),
                textAlign: TextAlign.center),
          ],
        ),
      );
    }

    return Column(
      children: [
        Switch(
            value: isThemeDark,
            onChanged: (_) {
              NyTheme.set(context,
                  id: isThemeDark != true
                      ? "default_dark_theme"
                      : "default_light_theme");
            }),
        Text(isThemeDark ? "Dark Mode".tr() : "Light Mode".tr()),
      ],
    );
  }
}
