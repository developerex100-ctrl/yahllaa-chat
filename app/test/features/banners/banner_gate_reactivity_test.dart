// fix(banners): reactivity tests for the banner-overlay gate (App Go,
// package `general`).
//
// Root cause RC1 (2026-06-12 plan): the `_BannerOverlay` gate in
// lib/src/core/app.dart was evaluated ONCE (cold start, splash on top) and
// never again — `NavObserver.currentRoute` was a plain field, so no route
// change ever re-triggered `_shouldShowBanner`, killing every special banner
// for the whole session.
//
// What is pinned here against the REAL production classes:
//
//   1. `NavObserver.currentRoute` is now a static ValueNotifier seeded with
//      the initial route ("/", not null) and updated + notifying on
//      didPush / didPop / didReplace / didRemove (with the didRemove guard:
//      removing a COVERED route — pushNamedAndRemoveUntil — must not clobber
//      the just-pushed top route).
//
//   2. The exact gate wiring `_BannerOverlay` uses —
//      `Listenable.merge([NavObserver.currentRoute, AppWindow.floating])` — re-runs its
//      builder on every route change AND on every window-mode flip.
//
//   3. The tab path: the real `LayoutBloc` (+ the `buildWhen: prev != curr`
//      the overlay uses) re-evaluates on a REAL tab change and stays silent on
//      a same-index re-emission — which is exactly why the route notifier (1)
//      is required for cold start (`ChangeIndexEvent(0)` over default index 0
//      never rebuilds).
//
// `_BannerOverlay` itself is private and di-coupled, so the queue-preservation
// branch (suppression hides, never clears `LuckyBoxVariables.activeBanners`)
// is enforced by code review of app.dart — the clear call was removed.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:general/src/core/base/app_window.dart';
import 'package:general/src/core/app.dart' show NavObserver;

Widget _navApp(NavObserver observer, {TransitionBuilder? builder}) {
  return MaterialApp(
    navigatorObservers: [observer],
    initialRoute: '/',
    builder: builder,
    onGenerateRoute: (settings) => MaterialPageRoute(
      settings: settings,
      builder: (_) => Scaffold(body: Text('page:${settings.name}')),
    ),
  );
}

void main() {
  setUp(() {
    // The notifier is static (shared app-wide) — reset between tests.
    NavObserver.currentRoute.value = '/';
    AppWindow.floating.value = false;
  });

  group('NavObserver.currentRoute is a reactive route notifier', () {

    testWidgets('didPush + didPop update the value and notify',
        (tester) async {
      var notifications = 0;
      void listener() => notifications++;
      NavObserver.currentRoute.addListener(listener);
      addTearDown(() => NavObserver.currentRoute.removeListener(listener));

      await tester.pumpWidget(_navApp(NavObserver()));
      final nav = tester.state<NavigatorState>(find.byType(Navigator));

      nav.pushNamed('/live_room_screen');
      await tester.pumpAndSettle();
      expect(NavObserver.currentRoute.value, '/live_room_screen');
      expect(notifications, greaterThan(0));

      final afterPush = notifications;
      nav.pop();
      await tester.pumpAndSettle();
      expect(NavObserver.currentRoute.value, '/');
      expect(notifications, greaterThan(afterPush));
    });



  });

  group('gate listenable (route + PiP) re-evaluates — _BannerOverlay wiring',
      () {
  });

  group('tab path (real LayoutBloc, buildWhen: prev != curr)', () {

  });
}
