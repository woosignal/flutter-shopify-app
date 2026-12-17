import 'package:flutter/material.dart';
import '/bootstrap/helpers.dart';
import '/resources/widgets/buttons/buttons.dart';
import '/resources/widgets/woosignal_ui.dart';
import 'package:nylo_framework/nylo_framework.dart';
import '/bootstrap/extensions.dart';

class ForgotPasswordPage extends NyStatefulWidget {
  static RouteView path = ("/forgot-password", (_) => ForgotPasswordPage());

  ForgotPasswordPage({super.key})
      : super(child: () => _ForgotPasswordPageState());
}

class _ForgotPasswordPageState extends NyPage<ForgotPasswordPage> {
  final TextEditingController _tfEmailController = TextEditingController();

  @override
  Widget view(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.start,
                children: <Widget>[
                  StoreLogo(height: 100),
                  Flexible(
                    child: Container(
                      height: 70,
                      padding: EdgeInsets.only(bottom: 20),
                      margin: EdgeInsets.symmetric(horizontal: 20),
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        "Forgot Password".tr(),
                        textAlign: TextAlign.left,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium!
                            .copyWith(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      boxShadow:
                          (Theme.of(context).brightness == Brightness.light)
                              ? wsBoxShadow()
                              : null,
                      color: context.color.container.background,
                    ),
                    padding: EdgeInsets.symmetric(vertical: 18, horizontal: 8),
                    margin: EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        InputField.emailAddress(
                          controller: _tfEmailController,
                          formValidator: FormValidator.email(
                              message: "Invalid email address".tr()),
                        ),
                        Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: Button.primary(
                            text: "Send Reset Email".tr(),
                            isLoading: isLocked('send_reset_email'),
                            onPressed: _sendResetEmail,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(),
            Button.textOnly(
              text: trans("Back"),
              onPressed: pop,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendResetEmail() async {
    String emailAddress = _tfEmailController.text;
    // check() calls onSuccess without awaiting it (ny_base_state.dart), so a
    // lockRelease wrapped around check() would release before the request ran.
    // Validate first, then lock the request itself, so that
    // isLocked('send_reset_email') is live and the button cannot be
    // double-submitted.
    bool isValid = check((validators) {
      validators.add(FormValidator.email().that(emailAddress, "Email"));
    }, onValidationError: (_) {
      showToastSorry(description: "Invalid email address".tr());
    }).isValid;
    if (!isValid) return;

    await lockRelease('send_reset_email', perform: () async {
      bool successful = await appWooSignalShopify((api) =>
          api.authCustomerForgotPassword(email: _tfEmailController.text));
      if (!successful) {
        showToastDanger(description: "Failed to send reset email".tr());
        return;
      }
      if (successful) {
        showToastSuccess(description: "Password reset email sent".tr());
        pop();
      }
    });
  }
}
