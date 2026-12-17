import 'package:flutter/material.dart';
import '/resources/widgets/app_loader_widget.dart';
import '/resources/widgets/buttons/abstract/app_button.dart';

/// A flat, borderless action - "Cancel", "Back to Home", "Retry".
/// Renders the same InkWell the pre-v7 `LinkButton` did.
class TextOnlyButton extends StatefulAppButton {
  final Color? contentColor;

  TextOnlyButton({
    super.key,
    required super.text,
    super.onPressed,
    super.submitForm,
    super.onFailure,
    super.showToastError = true,
    super.isLoading,
    super.loadingStyle,
    super.animationStyle,
    super.splashStyle,
    this.contentColor,
    super.width,
    super.height,
  });

  @override
  Widget buildButton(BuildContext context, VoidCallback? pressed) =>
      _build(context, pressed);

  Widget _build(BuildContext context, VoidCallback? pressed,
      {bool forceLoading = false}) {
    final bool showLoader = forceLoading || isLoading;
    TextStyle? textStyle = Theme.of(context).textTheme.bodyLarge;
    if (contentColor != null) {
      textStyle = textStyle?.copyWith(color: contentColor);
    }
    return InkWell(
      onTap: showLoader ? null : pressed,
      child: Container(
        height: height ?? StatefulAppButton.responsiveHeight(context),
        width: width ?? double.infinity,
        decoration: BoxDecoration(
          color: Colors.transparent,
        ),
        child: Center(
            child: showLoader
                ? AppLoaderWidget()
                : Text(
                    text,
                    textAlign: TextAlign.center,
                    style: textStyle,
                  )),
      ),
    );
  }
}
