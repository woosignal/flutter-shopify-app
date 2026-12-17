//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// lib/app/forms/.
//
// The login and register forms are the only two NyFormWidgets in the app, and
// both are submitted from a button that lives outside the form - through
// NyFormActions, addressed by name. example_test.dart already checks that the
// name on the actions matches the name the form registers under; this file
// covers what the form is made of: which fields, in what shape, with which
// validators, and what those validators actually accept.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/app/forms/login_form.dart';
import 'package:flutter_app/app/forms/register_form.dart';

import 'test_app.dart';

/// Flattens the form's field list: a nested list is one row of fields.
List<Field> allFields(List<dynamic> fields) {
  List<Field> flat = [];
  for (dynamic entry in fields) {
    if (entry is List) {
      flat.addAll(entry.cast<Field>());
    } else if (entry is Field) {
      flat.add(entry);
    }
  }
  return flat;
}

void main() {
  NyTest.init();

  nySetUpAll(() async {
    await bootTestApp();
  });

  // ==========================================================================
  // LoginForm
  // ==========================================================================

  nyGroup('LoginForm', () {
    nyTest('asks for an email and a password, in that order', () async {
      List<Field> fields = allFields(LoginForm().fields());

      expect(fields.map((field) => field.key).toList(),
          ["Email", "Password"]);
    });

    nyTest('both fields are on their own row', () async {
      expect(LoginForm().fields().every((entry) => entry is Field), isTrue);
    });

    nyTest('the email field validates as an email', () async {
      Field email = allFields(LoginForm().fields()).first;

      expect(email.validator, isNotNull);
      expect((email.validator as FormValidator).rules.first.validate(
          "ada@example.com"), isTrue);
      expect((email.validator as FormValidator).rules.first.validate(
          "ada@"), isFalse);
    });

    // Strength 1: at least one capital, one digit and eight characters. A
    // stricter rule here than the store's own would lock customers out of an
    // account they can sign into on the web.
    nyTest('the password field validates at strength one', () async {
      Field password = allFields(LoginForm().fields()).last;
      FormRule rule = (password.validator as FormValidator).rules.first;

      expect(rule.validate("Password1"), isTrue);
      expect(rule.validate("password"), isFalse);
      expect(rule.validate("Pass1"), isFalse);
    });

    // The submit button is rendered by the page, not the form, so it submits
    // by name. A form and its actions drifting apart makes the button do
    // nothing at all, silently.
    nyTest('is addressed by the same name its actions submit to', () async {
      expect(LoginForm().formName, LoginForm.formId);
      expect(LoginForm.actions.formName, LoginForm.formId);
      expect(LoginForm.formId, "login");
    });

    nyTest('an explicit name overrides the default', () async {
      expect(LoginForm(name: "checkout_login").formName, "checkout_login");
      expect(NyFormWidget.state("checkout_login"), "form_checkout_login");
    });
  });

  // ==========================================================================
  // RegisterForm
  // ==========================================================================

  nyGroup('RegisterForm', () {
    nyTest('asks for a name, an email and a password', () async {
      List<Field> fields = allFields(RegisterForm().fields());

      expect(fields.map((field) => field.key).toList(),
          ["First Name", "Last Name", "Email Address", "Password"]);
    });

    // The two name fields share a row; the rest are full width. Losing the
    // nesting turns a two-column row into two stacked fields.
    nyTest('the two names share one row', () async {
      List<dynamic> fields = RegisterForm().fields();

      expect(fields.length, 3);
      expect(fields.first, isA<List>());
      expect((fields.first as List).length, 2);
      expect(fields[1], isA<Field>());
      expect(fields[2], isA<Field>());
    });

    nyTest('the names are capped at a hundred characters', () async {
      for (Field field in (RegisterForm().fields().first as List).cast<Field>()) {
        FormRule rule = (field.validator as FormValidator).rules.first;

        expect(rule.validate("Ada"), isTrue);
        expect(rule.validate("A" * 100), isTrue);
        expect(rule.validate("A" * 101), isFalse);
      }
    });

    nyTest('the email field validates as an email', () async {
      Field email = allFields(RegisterForm().fields())[2];
      FormRule rule = (email.validator as FormValidator).rules.first;

      expect(rule.validate("ada@example.com"), isTrue);
      expect(rule.validate("not an email"), isFalse);
    });

    // Registering is where the password is chosen, so the default strength
    // applies here rather than the relaxed login check.
    nyTest('the password field validates on registration', () async {
      Field password = allFields(RegisterForm().fields()).last;
      FormRule rule = (password.validator as FormValidator).rules.first;

      expect(rule.validate("Password1"), isTrue);
      expect(rule.validate("weak"), isFalse);
    });

    nyTest('is addressed by the same name its actions submit to', () async {
      expect(RegisterForm().formName, RegisterForm.formId);
      expect(RegisterForm.actions.formName, RegisterForm.formId);
      expect(RegisterForm.formId, "register");
    });

    nyTest('the two forms do not share a name', () async {
      expect(LoginForm.formId, isNot(RegisterForm.formId));
    });
  });

  // ==========================================================================
  // Rendering
  // ==========================================================================

  nyGroup('Rendering', () {
    nyWidgetTest('the login form renders its two fields and its footer',
        (tester) async {
      await tester.pumpNyWidgetSimple(Scaffold(
          body: LoginForm(footer: const Text("Login footer"))));

      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text("Email"), findsOneWidget);
      expect(find.text("Password"), findsOneWidget);
      expect(find.text("Login footer"), findsOneWidget);
    });

    nyWidgetTest('the register form renders its four fields',
        (tester) async {
      await tester.pumpNyWidgetSimple(Scaffold(
          body: SingleChildScrollView(
              child: RegisterForm(footer: const Text("Register footer")))));

      expect(find.byType(TextField), findsNWidgets(4));
      expect(find.text("First Name"), findsOneWidget);
      expect(find.text("Last Name"), findsOneWidget);
      expect(find.text("Email Address"), findsOneWidget);
      expect(find.text("Register footer"), findsOneWidget);
    });

    nyWidgetTest('a form can be typed into', (tester) async {
      await tester.pumpNyWidgetSimple(Scaffold(body: LoginForm()));

      await tester.enterText(find.byType(TextField).first, "ada@example.com");
      await tester.pump();

      expect(find.text("ada@example.com"), findsOneWidget);
    });
  });
}
