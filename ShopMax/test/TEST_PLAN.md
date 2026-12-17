# ShopMax test plan

`flutter test` runs the whole suite offline, on no device, in about 40 seconds, and fails loudly
when a change breaks behaviour a customer would notice. Everything below follows from that.

```
dart run nylo_framework:main make:env   # once, and after any .env change
flutter test                            # 463 tests, 20 files
flutter test test/cart_test.dart        # a single file
flutter test --coverage                 # coverage/lcov.info — 68% of lib/
```

`make:env` comes first: the tests read the same generated `lib/bootstrap/env.g.dart` the app does.

---

## How the suite reaches each layer

| Layer | How a test drives it |
|---|---|
| `Env` / `AppConfig` / `StorageKeysConfig` | the values compiled into `lib/bootstrap/env.g.dart` |
| Models, cart, checkout session, order payload, helpers | pure Dart + `NyStorage` on the mocked secure-storage channel |
| Routes and guards | `NyNavigator.instance.router`, and guards driven through `setRouteContext` + `onBefore` |
| Pages and widgets | `pumpNyWidgetAndWaitForInit` under `NyWidgetTest.configure` |
| `ApiService` (unused by the app; PayPal goes through WooSignal) | a **singleton** `ApiService` in `apiDecoders` whose Dio carries a mock interceptor |
| `woosignal_shopify_api` (including the PayPal calls) | the SDK's own `@visibleForTesting` `WooSignalShopify.instance.dio`, with a mock interceptor |
| `razorpay_flutter` | the platform channel, mocked with `setMockMethodCallHandler` |

Three things are worth knowing before adding a test:

1. **`NyMockApi` intercepts nothing.** In nylo_support 7.28.0 nothing in `DioApiService` consults it,
   so `NyMockApi.respond(...)` has no effect on a real request. Both API layers are mocked at the Dio
   level instead — `mockShopifyApi()` and `mockApiService()` in `test/support/fixtures.dart`. Neither
   needs a production change: the SDK exposes `dio` for exactly this, and `Nylo.addApiDecoders`
   accepts a ready-made service instance as well as a factory.
2. **`bootTestApp()` runs the boot phase, not just setup.** `EventProvider.boot()` is what calls
   `nylo.addEventBus()`, and without it every `updateState()` / `stateAction()` in the app silently
   logs "Event bus not defined" and returns — so the cart badge, the quantity steppers and the
   payment loader would all appear to do nothing.
3. **Toasts need real frames.** A toast animates in and then sits on a five-second timer, so
   `pumpAndSettle` never settles. Pump frames one at a time to see it, and run the timer out before
   the test ends (`settle` / `clearToasts` in `state_actions_test.dart`).

Nothing in the suite opens a socket. `WooSignalShopify.init()` builds its Dio and device meta from
the `FLUTTER_TEST` branch the SDK already has, and `bootTestApp()` turns off Google Fonts' runtime
font fetching.

---

## Files

| File | Tests | Area |
|---|---:|---|
| `test_app.dart` | — | boot harness: `bootTestApp()`, providers minus `WoosignalProvider` |
| `support/fixtures.dart` | — | store config, addresses, carts, checkout sessions, API payloads, auth seeding, the two API mocks |
| `example_test.dart` | 9 | smoke: env, routes, forms, storage, time travel |
| `router_test.dart` | 7 | every registered route resolves and builds; the not-found fallback |
| `checkout_tax_test.dart` | 34 | tax modes, the charged-equals-declared invariant, the phone fallback |
| `model_round_trip_test.dart` | 15 | `CartLineItem` / `CustomerAddress` / `User` / `NotificationItem` JSON |
| `models_test.dart` | 37 | every other model: defaults, nulls, and the behaviour on them |
| `cart_test.dart` | 23 | add / update / remove / clear / totals / the persisted `CART_SESSION` shape |
| `checkout_session_test.dart` | 20 | session lifecycle, remembered addresses, coupon and shipping, `total()` |
| `order_payload_test.dart` | 25 | `buildOrderShopify`: `financial_status`, line items, customer vs email, currency, and what it deliberately omits |
| `helpers_test.dart` | 40 | prices, formatting, strings, wishlist, notifications, gateways, push filtering |
| `config_test.dart` | 32 | `getEnv` semantics, `AppConfig`, storage keys, locales, `.env` ↔ `.env-example` |
| `translations_test.dart` | 26 | 12 files, identical keys, the full `nylo` block, placeholders, and the reviewed CTAs pinned by value |
| `routing_guards_test.dart` | 18 | every page has a route; both guards' pass/redirect cases and their destination data |
| `events_test.dart` | 18 | the registry, `LogoutEvent`, and the push-notification payload validation |
| `themes_test.dart` | 21 | both themes build; every grouped colour in light and dark; remote colour sourcing |
| `forms_test.dart` | 16 | fields, validators, `NyFormActions` parity, rendering and typing |
| `buttons_test.dart` | 11 | `Button.primary` / `.secondary` / `.textOnly` |
| `widgets_test.dart` | 32 | drawer, badges, checkout summary rows, cart line, the other five button variants, status alert |
| `pages_test.dart` | 35 | every page rendered for real, with its init() run |
| `state_actions_test.dart` | 25 | state actions, `setLoading` names, `lockRelease`, and the toast ids |

Two tests are `skip:`ped, each with the reason in its own message: one Indonesian sort-label
inconsistency, and one SDK auth-key mismatch that no change in this repo can fix.

## Rules the suite holds itself to

1. **No network, no device, no clock dependence.** Anything time-sensitive uses `NyTest.travel`.
2. **Singletons are reset per test.** `Cart`, `CheckoutSession` and `AppHelper` are global, so every
   test seeds them itself through `resetAppState()` / `seedCheckout()`.
3. **Assert behaviour, not implementation.** Toast *ids* matter — an error rendered with the green
   success tick is a real bug. The exact widget tree of a page is not.
4. **A failing test names the regression.** Test names read as the sentence a customer would say.
5. **No `dart format`.** New files match the old short Dart style of the files around them.
