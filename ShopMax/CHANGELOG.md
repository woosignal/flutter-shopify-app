## [3.0.0] - 2026-12-18

### Security

* **PayPal now goes through WooSignal.** The app used to call PayPal itself with your PayPal secret,
  which meant the secret was inside every build (and, in a web build, served as a plain file) where
  anyone could extract it. WooSignal now creates and executes PayPal payments with the credentials
  saved for your store, so the app never holds a PayPal secret.
* `PAYPAL_CLIENT_ID`, `PAYPAL_SECRET_KEY` and `PAYPAL_LIVE_MODE` were removed from `.env`. Add your
  PayPal client ID and secret, and choose sandbox or live, on https://woosignal.com/dashboard.
* Requires `woosignal_shopify_api` 2.5.0.
* **If you have released an app with a PayPal secret in it, rotate the secret** in your PayPal
  developer dashboard and save the new one on WooSignal.

### Breaking

* Upgraded the project to **Nylo 7.x**. See https://nylo.dev/docs/7.x/upgrade-guide for the
  framework-level changes.
* Your WooSignal app key moved from `APP_KEY` to **`WOOSIGNAL_APP_KEY`** in `.env`. Nylo 7 reserves
  `APP_KEY` for encrypting your environment.
* `.env` is no longer read at runtime. After editing `.env` — and after every later change to it —
  run `dart run nylo_framework:main make:env` to regenerate `lib/bootstrap/env.g.dart`
  (gitignored, never committed). If it reports a missing `APP_KEY`, run
  `dart run nylo_framework:main make:key` first.
* `LIGHT_THEME_ID` / `DARK_THEME_ID` were removed from `.env`. Theme ids now live in code, in
  `lib/bootstrap/theme.dart`.
* **`public/` is now `assets/`.** Move any images you added, and update `ASSET_PATH` in `.env`.
* Colour styles are grouped: `context.color.background` is now `context.color.general.background`,
  `context.color.appBarBackground` is `context.color.appBar.background`, and the app's own colours
  live under `context.color.button.*`, `context.color.container.*` and
  `context.color.toastNotification.*`. `ColorStyles` extends the framework's `ThemeColor`, so
  `hide ThemeColor` is no longer needed on the `nylo_framework` import.
* Config classes replaced the old top-level variables: `AppConfig`, `DesignConfig`,
  `LocalizationConfig`, `StorageKeysConfig` and `ToastNotificationConfig`. Framework files moved to
  `lib/bootstrap/` and `lib/config/` per the Nylo 7 structure, and `lib/bootstrap/app.dart` is now
  `lib/resources/widgets/main_widget.dart`.
* Dropped as direct dependencies (all still available through `nylo_framework`): `flutter_dotenv`,
  `pretty_dio_logger`, `url_launcher`, `path_provider`, `flutter_local_notifications`. `rename` is
  no longer a dev dependency — install it with `dart pub global activate rename` if you need it.
* **Minimum iOS version is now 15.0** (`ios/Podfile`, the Runner deployment target and
  `AppFrameworkInfo.plist`). `firebase_core` 4.x and `stripe_ios` require it; iOS 12–14 devices are
  no longer supported.
* **`lib/resources/widgets/buttons.dart` was removed**, and with it `PrimaryButton`,
  `SecondaryButton`, `LinkButton` and `WooSignalButton`. Use the Nylo 7 button system in
  `lib/resources/widgets/buttons/` instead: `Button.primary(...)`, `Button.secondary(...)` and
  `Button.textOnly(...)` (plus `outlined`, `icon`, `gradient`, `rounded` and `transparency`).
  `title:` is now `text:` and `action:` is now `onPressed:`; `isLoading:` still works the same way.
  The three replacements are styled to look exactly like the buttons they replace, and an
  `onPressed` that returns a `Future` now locks the button and shows the app loader inside it while
  it runs. See https://nylo.dev/docs/7.x/button.

### Added

* Route guards. `HomePage` is guarded by `StoreConnectedRouteGuard`, which redirects to the
  no-connection page when the store config cannot be reached; the account pages are guarded by
  `AuthProfileRouteGuard`, which sends a signed-out customer to login and returns them to where
  they were going.
* `assets/images/logo.png` ships as a placeholder — replace it with your own logo.
* Every `lang/*.json` now carries the framework's `nylo.*` strings, so `CollectionView`,
  `confirmAction`, the language switcher and the not-found page are translated in all 12 locales.

### Changed

* **`financial_status` is now `paid` instead of `authorized`** on orders created after a successful
  charge (`lib/bootstrap/data/order_shopify.dart`). Stripe, PayPal and RazorPay all call
  `buildOrderShopify(markPaid: true)`, so in practice every real order is affected. The money has
  genuinely been captured by that point, so `paid` is the more truthful value, but it changes how
  orders appear in Shopify admin and anything keyed on financial status (Flow automations, payout
  reconciliation, reporting). `authorized` is still sent when `markPaid: false`.
* **Orders now carry a phone number.** `billing.phone` and `shipping.phone` were previously sent as
  an empty string; they now carry the number collected on the billing form, trimmed, or `null` when
  none was given. Shipping falls back to the billing number, because checkout only ever collects one.
* **`taxes_included` is omitted when the store's tax mode is unknown**, instead of being asserted
  from a possibly-missing remote config. Tax then falls to the store's own settings.
* The tax amount is parsed with `parseWcPrice` instead of `double.parse`, which used to throw on an
  empty or locale-formatted value.

### Fixed

* PayPal: the checkout view no longer uses the upstream author's own social-media links as its
  return and cancel URLs — it uses `APP_URL` — and the live/sandbox hosts were corrected to
  `api-m.paypal.com` / `api-m.sandbox.paypal.com`.
* RazorPay: the native payment listener is now cleared on every path out of checkout, instead of
  leaking on each attempt. The external-wallet path no longer leaves the "One moment…" screen up
  forever.
* The account shipping details page now writes the address it just saved into the checkout
  session, so checkout shows the new address instead of the previous one.
* A cart line item's `meta_data` and `app_meta` survive being saved and reloaded; a customer
  address no longer writes a duplicate `state` / `country` that could not be read back.
* Product notification and order notification taps no longer crash on a malformed payload, and
  open the right page.
* Notification badges now repaint when a push arrives, and the product detail total updates with
  the quantity.
* An unrecognised route now lands on the app's own not-found page. It was registered with the
  fluent `router.add(NotFoundPage.path).unknownRoute()`, which does not populate the map the
  fallback is looked up in, so unknown routes fell through instead.

## [2.4.0] - 2025-07-17

* pubspec.yaml updates

## [2.3.0] - 2025-05-28

* Upgrade project
* pubspec.yaml updates

## [2.2.0] - 2025-02-07

* pubspec.yaml updates

## [2.1.0] - 2025-01-05

* pubspec.yaml updates

## [2.0.0] - 2024-12-31

* Update project for Nylo 6.x
* pubspec.yaml updates

## [1.4.12] - 2024-07-18

* pubspec.yaml updates

## [1.4.11] - 2024-06-15

* remove pubspec.lock

## [1.4.10] - 2024-06-15

* pubspec.yaml updates

## [1.4.9] - 2024-06-01

* pubspec.yaml updates

## [1.4.8] - 2024-05-21

* pubspec.yaml updates

## [1.4.7] - 2024-05-09

* pubspec.yaml updates

## [1.4.6] - 2024-05-02

* pubspec.yaml updates

## [1.4.5] - 2024-04-27

* pubspec.yaml updates

## [1.4.4] - 2024-04-24

* Remove math_expressions dependency
* Refactor helpers.dart
* pubspec.yaml updates

## [1.4.3] - 2024-04-14

* pubspec.yaml updates

## [1.4.2] - 2024-04-09

* pubspec.yaml updates

## [1.4.1] - 2024-04-04

* pubspec.yaml updates

## [1.4.0] - 2024-03-28

* Update store logo
* Small tweak to api service

## [1.3.0] - 2024-03-28

* Small refactor

## [1.2.1] - 2024-03-27

* Update signing team for IOS

## [1.2.0] - 2024-03-27

* Ability to click notifications and deep link to the product page or order detail page
* Ability to Change language from home drawer
* New notification center
* Bug fixes
* pubspec.yaml updates

## [1.1.8] - 2024-03-08

* Update android config that fixes https://github.com/nylo-core/nylo/issues/112
* pubspec.yaml updates

## [1.1.7] - 2024-03-07

* pubspec.yaml updates

## [1.1.6] - 2024-03-04

* Add missing translations
* Refactor pages
* pubspec.yaml updates

## [1.1.5] - 2024-02-26

* Fix the Controller on the `CheckoutStatus` page

## [1.1.4] - 2024-02-26

* pubspec.yaml updates

## [1.1.3] - 2024-02-25

* Fix Checkout shipping page
* pubspec.yaml updates

## [1.1.2] - 2024-02-23

* Refactor project

## [1.1.1] - 2024-02-22

* Refactor pages
* pubspec.yaml updates

## [1.1.0] - 2024-02-21

* Ability to add, reorder and show Shopify Collections selected from the WooSignal dashboard
* Refactor `ForgotPassword` page
* New `BrowseCategories` page
* Add missing translations
* Refactor `Wishlist` page
* pubspec.yaml updates

## [1.0.5] - 2024-02-17

* Add missing translations
* Migrate to newer Android and IOS project structure
* pubspec.yaml updates

## [1.0.4] - 2024-02-15

* Fix Wishlist page
* pubspec.yaml updates

## [1.0.3] - 2024-02-15

* Tweaks to the Mello Template
* Format project
* pubspec.yaml updates

## [1.0.2] - 2024-02-13

* pubspec.yaml updates

## [1.0.1] - 2024-02-12

* Update langs for id, th

## [1.0.0] - 2024-02-12

* Initial Release
