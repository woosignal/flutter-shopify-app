import 'package:flutter/material.dart';
import 'package:nylo_framework/nylo_framework.dart';

class _SubmitFormHolder {
  (dynamic, Function(dynamic data))? submitForm;
  Function(dynamic error)? onFailure;
  _SubmitFormHolder({this.submitForm, this.onFailure});
}

/* StatefulAppButton
|--------------------------------------------------------------------------
| Base class for every button in the app. It wires the button up to Nylo's
| [ButtonState] so an async `onPressed` (or a `submitForm` tuple) locks the
| button and swaps it for [loadingStyle] until the future completes.
|
| Two documented deviations from the Nylo boilerplate:
|   1. [buildButton] receives the `pressed` callback. ShopMax's buttons are
|      real ElevatedButton/InkWell widgets so they keep Material's ripple and
|      disabled styling, and they must own the tap themselves. The base only
|      hands `pressed` to the partial when no animation/splash wrapper is
|      installed, because those wrappers add their own tap handler.
|   2. [height] is nullable. The primary/secondary/text buttons size themselves
|      from the screen width, exactly as the pre-v7 buttons did.
|   3. [isLoading] is an app-level loading flag on top of [ButtonState]'s own
|      async lock, so the pages that drive a spinner from their own
|      `lockRelease`/`isLocked` pair keep doing exactly that.
|-------------------------------------------------------------------------- */
abstract class StatefulAppButton extends StatelessWidget with FormSubmittable {
  final String text;
  final VoidCallback? onPressed;
  final _SubmitFormHolder _submitHolder;
  final bool showToastError;

  /// App-level loading flag, on top of [ButtonState]'s own async lock.
  ///
  /// [ButtonState] locks itself while an `onPressed` that returns a `Future`
  /// runs, but that lock cannot span work which starts elsewhere - a form
  /// submit's `onSuccess`, or a `confirmAction` dialog, both return before the
  /// request they trigger has finished.
  ///
  /// Pass `isLoading: isLocked('<name>')` and the button swaps its label for
  /// `AppLoaderWidget()` for as long as the page holds that lock, exactly as
  /// the pre-v7 `WooSignalButton`'s `isLoading:` did.
  final bool isLoading;
  final LoadingStyle? loadingStyle;
  final double? width;
  final double? height;
  final ButtonAnimationStyle? animationStyle;
  final ButtonSplashStyle? splashStyle;

  (dynamic, Function(dynamic data))? get submitForm => _submitHolder.submitForm;
  Function(dynamic error)? get onFailure => _submitHolder.onFailure;

  StatefulAppButton({
    super.key,
    required this.text,
    this.onPressed,
    (dynamic, Function(dynamic data))? submitForm,
    Function(dynamic error)? onFailure,
    this.showToastError = true,
    this.isLoading = false,
    this.loadingStyle,
    this.width,
    this.height,
    this.animationStyle,
    this.splashStyle,
  }) : _submitHolder =
            _SubmitFormHolder(submitForm: submitForm, onFailure: onFailure);

  @override
  Widget withSubmitForm(
    (dynamic, Function(dynamic data)) submitForm, {
    Function(dynamic error)? onFailure,
  }) {
    _submitHolder.submitForm = submitForm;
    if (onFailure != null) _submitHolder.onFailure = onFailure;
    return this;
  }

  /// The height the pre-v7 `WooSignalButton` used: 55pt on regular screens,
  /// 49pt on small ones (under 385pt wide).
  static double responsiveHeight(BuildContext context) =>
      MediaQuery.of(context).size.width >= 385 ? 55.0 : 49.0;

  /// Max lines the button label may wrap to, matching the pre-v7 buttons.
  static int responsiveMaxLines(BuildContext context) =>
      MediaQuery.of(context).size.width >= 385 ? 2 : 1;

  /// Build the actual button widget.
  /// [pressed] is null when the button must not react to taps.
  Widget buildButton(BuildContext context, VoidCallback? pressed);

  /// Build the button as it looks while its action is running.
  /// Defaults to the button with its tap handler removed.
  Widget buildLoadingButton(BuildContext context) => buildButton(context, null);

  /// Make a purely visual button body respond to taps.
  /// Partials that already contain an ElevatedButton/InkWell do not need this.
  Widget tappable(VoidCallback? pressed, {required Widget child}) =>
      GestureDetector(
        onTap: pressed,
        behavior: HitTestBehavior.opaque,
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return ButtonState(
      onSubmit: isLoading ? null : (onPressed, submitForm),
      onFailure: onFailure,
      showToastError: showToastError,
      loadingStyle: loadingStyle ??
          LoadingStyle.normal(child: Builder(builder: buildLoadingButton)),
      child: (VoidCallback? pressed) {
        final bool hasAnimation = animationStyle != null &&
            animationStyle!.type != ButtonAnimationType.none;
        final bool hasSplash =
            splashStyle != null && splashStyle!.type != ButtonSplashType.none;

        Widget result =
            buildButton(context, (hasAnimation || hasSplash) ? null : pressed);

        // Apply splash styling to the button
        if (hasSplash) {
          Widget inkWell = InkWell(
            // Only add tap handler if no animation (animation wrapper handles tap otherwise)
            onTap: hasAnimation ? null : pressed,
            borderRadius:
                splashStyle?.borderRadius ?? BorderRadius.circular(14),
            splashColor: splashStyle?.getSplashColor(
                context, Theme.of(context).colorScheme.onSurface),
            highlightColor: splashStyle?.getHighlightColor(
                context, Theme.of(context).colorScheme.onSurface),
            splashFactory: splashStyle?.splashFactory,
            overlayColor: splashStyle?.getOverlayColor(),
            child: result,
          );
          result = Material(
            color: Colors.transparent,
            child: height == null
                ? inkWell
                : SizedBox(height: height, child: inkWell),
          );
        }

        // Apply animation wrapper (includes splash if both are set)
        if (hasAnimation) {
          return AnimatedButtonWrapper(
            animationStyle: animationStyle!,
            onPressed: pressed,
            child: result,
          );
        }

        return result;
      },
    );
  }
}
