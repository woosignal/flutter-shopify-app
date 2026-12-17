<p align="center">
  <img width="200" height="125" src="https://woosignal.com/images/woosignal_logo_stripe_blue.png" alt="WooSignal logo">
</p>

# Shopify App: ShopMax

### ShopMax

[Official WooSignal Shopify App](https://woosignal.com)

![alt text](https://woosignal.com/images/woocommerce_app_preview_2.png "Shopify app checkout experience")

![alt text](https://woosignal.com/images/woocommerce_app_preview_3.png "Shopify app Login/Register for customers via Shopify")

![alt text](https://woosignal.com/images/woocommerce_app_preview_1.png "Full integration with Shopify")

![alt text](https://woosignal.com/images/mock_dark_light_mode.png "Dark and light mode shopping")

### About ShopMax

ShopMax is an App Template for Shopify stores. Your customers will be able to browse products, make orders and login via Shopify. You can also customise the look and feel of the app in the WooSignal dashboard.

You can upload the app to the IOS app store and Google play store using Flutter.

### Requirements

- Shopify Store
- Android Studio/VSCode (for running the app)
- Flutter installed

### Getting Started

1. Download/Clone this repository
2. Sign up for free on [WooSignal](https://woosignal.com) and link your Shopify store
3. Add your app key to **`WOOSIGNAL_APP_KEY`** in the **.env** file
4. Run `dart run nylo_framework:main make:env` to generate `lib/bootstrap/env.g.dart`
5. Hit play (with Android Studio) to build the app 🥳

> **Note:** Nylo v7 reads your environment from the generated `lib/bootstrap/env.g.dart`, not from
> `.env` at runtime. Re-run `dart run nylo_framework:main make:env` after **any** change to `.env`.
> The file is gitignored, so it is never committed. If `make:env` reports a missing `APP_KEY`, run
> `dart run nylo_framework:main make:key` first — `APP_KEY` is Nylo's encryption key and is separate
> from your WooSignal app key.

### Running the tests

ShopMax ships with a test suite that runs offline, on no device, in about 40 seconds. It covers the
models, the cart and checkout maths, the Shopify order payload, the routes and their guards, every
page rendering, the translations and the payment gateways — so you can change the template and know
straight away whether you broke something a customer would notice.

```bash
dart run nylo_framework:main make:env   # once, and again after any .env change
flutter test                            # the whole suite
flutter test test/cart_test.dart        # one file
flutter test --coverage                 # writes coverage/lcov.info
```

`make:env` comes first because the tests read the same generated `lib/bootstrap/env.g.dart` your app
does. Nothing in the suite reaches the network or needs a WooSignal account: the Shopify API and the
app's own API service are both answered from fixtures in `test/support/fixtures.dart`.

`test/TEST_PLAN.md` explains how the suite is laid out and where to add your own tests.

Full documentation this available [here](https://woosignal.com/docs/app/shopmax)

## Some features integrated

- App Store Ready
- Simple configuration
- Browse products, make orders, customer login (via Shopify)
- Change app name, logo, customize default language, currency + more
- Light and dark mode
- Stripe, PayPal, RazorPay
- Localized for en, es, pt, it, hi, fr, zh, tr, nl, de, th, id
- Orders show as normal in Shopify

## Security Vulnerabilities
If you discover a security vulnerability within WooSignal, please send an e-mail support@woosignal.com

## Uploading to the app stores

- [IOS - Deployment](https://flutter.dev/docs/deployment/ios)
- [Android - Deployment](https://flutter.dev/docs/deployment/android)

## Licence
The ShopMax framework is open-sourced software licensed under the MIT license.
