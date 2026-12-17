import 'package:nylo_framework/nylo_framework.dart';

/* Register Form
|--------------------------------------------------------------------------
| Usage: https://nylo.dev/docs/7.x/forms#how-it-works
| Casts: https://nylo.dev/docs/7.x/forms#form-casts
| Validation Rules: https://nylo.dev/docs/7.x/validation#validation-rules
|-------------------------------------------------------------------------- */

class RegisterForm extends NyFormWidget {
  /// The name this form registers under. Kept as a constant so [actions] and
  /// the default `name:` cannot drift apart.
  static const String formId = "register";

  RegisterForm({
    super.key,
    super.header,
    super.footer,
    super.submitButton,
    super.onSubmit,
    super.onFailure,
    String? name,
  }) : super(name: name ?? formId);

  @override
  fields() => [
        [
          Field.text("First Name", validator: FormValidator.maxLength(100)),
          Field.text("Last Name", validator: FormValidator.maxLength(100)),
        ],
        Field.email("Email Address", validator: FormValidator.email()),
        Field.password("Password",
            viewable: true, validator: FormValidator.password()),
      ];

  static NyFormActions get actions => const NyFormActions(formId);
}
