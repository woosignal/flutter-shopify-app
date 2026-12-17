import 'package:flutter/material.dart';
import '/bootstrap/helpers.dart';
import '/resources/themes/color_styles.dart';
import 'package:nylo_framework/nylo_framework.dart';

/// [Text] Extensions
extension NyText on Text {
  Text setColor(
      BuildContext context, Color Function(ColorStyles color) newColor,
      {String? themeId}) {
    return copyWith(
        style: TextStyle(
            color: newColor(
                nyColorStyle<ColorStyles>(context, themeId: themeId))));
  }
}

/// [BuildContext] Extensions
///
/// NOTE: named [NyColorStyles], not `NyApp` - an extension called `NyApp`
/// shadows Nylo v7's `NyApp` class and breaks `NyApp.materialApp`.
extension NyColorStyles on BuildContext {
  /// Get the current theme color
  ColorStyles get color => nyColorStyle<ColorStyles>(this);
}

/// [TextStyle] Extensions
extension NyTextStyle on TextStyle {
  TextStyle? setColor(
      BuildContext context, Color Function(ColorStyles color) newColor,
      {String? themeId}) {
    return copyWith(
        color: newColor(nyColorStyle<ColorStyles>(context, themeId: themeId)));
  }
}

extension WooSignalUtil on String? {
  String toMoney() {
    return formatStringCurrency(total: this ?? "0");
  }
}

/// Check if the [Product] is new.
extension DateTimeExtension on DateTime? {
  bool? isAfterOrEqualTo(DateTime dateTime) {
    final date = this;
    if (date != null) {
      final bool isAtSameMomentAs = dateTime.isAtSameMomentAs(date);
      return isAtSameMomentAs | date.isAfter(dateTime);
    }
    return null;
  }

  bool? isBeforeOrEqualTo(DateTime dateTime) {
    final date = this;
    if (date != null) {
      final bool isAtSameMomentAs = dateTime.isAtSameMomentAs(date);
      return isAtSameMomentAs | date.isBefore(dateTime);
    }
    return null;
  }

  bool? isBetween(
    DateTime fromDateTime,
    DateTime toDateTime,
  ) {
    final date = this;
    if (date != null) {
      final bool isAfter = date.isAfterOrEqualTo(fromDateTime) ?? false;
      final bool isBefore = date.isBeforeOrEqualTo(toDateTime) ?? false;
      return isAfter && isBefore;
    }
    return null;
  }
}

extension ColorApp on Color {
  Color get contrastColor {
    final double luminance = computeLuminance();
    return luminance > 0.5 ? Colors.black : Colors.white;
  }

  /// Returns a new [Color] with the same RGB values but the specified [opacity].
  Color applyOpacity(double opacity) {
    assert(opacity >= 0.0 && opacity <= 1.0);
    return withAlpha((255.0 * opacity).round());
  }
}
