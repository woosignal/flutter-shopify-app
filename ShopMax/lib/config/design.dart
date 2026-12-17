import 'package:flutter/material.dart';
import '/resources/widgets/loader_widget.dart';
import '/resources/widgets/logo_widget.dart';
import 'package:google_fonts/google_fonts.dart';

/* Design
|--------------------------------------------------------------------------
| Application configuration settings.
| Learn more: https://nylo.dev/docs/7.x/configuration
| -------------------------------------------------------------------------
| You can access these config values throughout your app using:
| `DesignConfig.appFont`, `DesignConfig.logo`, etc.
|
| Toast notification styles live in config/toast_notification.dart and are
| registered with Nylo via configure(toastNotifications: ...).
|-------------------------------------------------------------------------- */

final class DesignConfig {
  // App Font - Google Fonts - https://pub.dev/packages/google_fonts
  // You can use any font from the Google Fonts library.
  static final TextStyle appFont = GoogleFonts.outfit();

  // App Logo - Use the `Logo()` widget or Nylo.getAppLogo() to display it
  // File: resources/widgets/logo_widget.dart
  static final Widget logo = const Logo();

  // App Loader - Use the `Loader()` widget or Nylo.getAppLoader() to display it
  // File: resources/widgets/loader_widget.dart
  static final Widget loader = const Loader();
}
