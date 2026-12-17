//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// Guards lib/routes/router.dart.
//
// A route registered against a page that no longer builds is a crash the
// customer only finds by tapping the thing. These tests resolve every
// registered route the way the router does, so a broken one fails here first.
//
// The routes are read back from NyNavigator rather than from appRouter()'s
// return value on purpose: initialRoute() and unknownRoute() write their flags
// into the navigator's router, which is where the app reads them from too.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nylo_framework/nylo_framework.dart';

import 'package:flutter_app/resources/pages/not_found_page.dart';

import 'test_app.dart';

void main() {
  NyTest.init();

  late Map<String, NyRouterRoute> routes;

  nySetUpAll(() async {
    await bootTestApp();
    routes = NyNavigator.instance.router.getRegisteredRoutes();
  });

  nyTest('the router registers routes', () async {
    expect(routes, isNotEmpty);
  });

  nyTest('every registered route name is unique and well formed', () async {
    for (final String name in routes.keys) {
      expect(name, startsWith('/'), reason: '"$name" is not a path');
      expect(name.trim(), name, reason: '"$name" has surrounding whitespace');
    }

    expect(routes.keys.toSet().length, routes.length);
  });

  nyTest('every registered route is resolvable by name', () async {
    expect(Nylo.containsRoutes(routes.keys.toList()), isTrue);
  });

  nyWidgetTest('every registered route builds its page', (tester) async {
    late BuildContext context;

    await tester.pumpWidget(MaterialApp(home: Builder(builder: (ctx) {
      context = ctx;
      return const SizedBox.shrink();
    })));

    for (final MapEntry<String, NyRouterRoute> entry in routes.entries) {
      expect(
        () => entry.value.view(context),
        returnsNormally,
        reason: 'route "${entry.key}" did not build its page',
      );
      expect(entry.value.view(context), isA<Widget>(),
          reason: 'route "${entry.key}" built nothing');
    }
  });

  nyTest('exactly one initial route and one unknown route are declared',
      () async {
    // routeToInitial() and the not-found fallback each depend on there being
    // exactly one.
    int initial =
        routes.values.where((route) => route.getInitialRoute() == true).length;
    int unknown = NyNavigator.instance.router
        .getUnknownRoutes()
        .values
        .where((route) => route.getUnknownRoute() == true)
        .length;

    expect(initial, 1, reason: 'expected one initialRoute(), found $initial');
    expect(unknown, 1, reason: 'expected one unknown route, found $unknown');
  });

  // The not-found fallback is looked up in `_routeUnknownMappings`, a map that
  // only `router.add(X, unknownRoute: true)` writes to - the fluent
  // `router.add(X).unknownRoute()` the Nylo 7 boilerplate ships only flips a
  // flag on the route in the *registered* map, leaving the fallback empty.
  // These two assertions fail if router.dart ever drifts back to that form.
  nyTest('an unrecognised route name falls back to NotFoundPage', () async {
    expect(NyNavigator.instance.router.getUnknownRoutes(), isNotEmpty);
    expect(NyRouter.getUnknownRoute().name, NotFoundPage.path.name);
  });

  nyWidgetTest('the not-found fallback builds its page', (tester) async {
    late BuildContext context;

    await tester.pumpWidget(MaterialApp(home: Builder(builder: (ctx) {
      context = ctx;
      return const SizedBox.shrink();
    })));

    expect(() => NyRouter.getUnknownRoute().view(context), returnsNormally);
  });
}
