// The rooms list warms the connection to the stream hosts while it is IN FRONT of the user: it asks the kit after the frame, keeps asking
// inside the kit window, and stops when the list goes away, is covered, is kept alive behind another tab, or the app is in the
// background. A kit that fails or never answers costs the list nothing.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/stream_config.dart';
import 'package:general/src/features/room/presentation/home/room_home_nav_tab.dart';
import 'package:general/src/features/room/presentation/home_rooms/room_list_warm_gate.dart';
import 'package:general/src/features/room/presentation/home_rooms/room_list_warmer.dart';

void main() {
  late int warmed;
  late int stopped;

  setUp(() {
    warmed = 0;
    stopped = 0;
  });

  RoomListWarmer make(Future<void> Function() warm) => RoomListWarmer(
        warm: () {
          warmed++;
          return warm();
        },
        stop: () => stopped++,
      );

  group('the warmer', () {
    test('asks again every 30 seconds by default (inside the kit window of 45)', () {
      expect(RoomListWarmer().every, const Duration(seconds: 30));
    });

    testWidgets('shown warms once, after the current frame, and again every 30 seconds while the list is up', (tester) async {
      final warmer = make(() async {});
      warmer.shown();
      expect(warmed, 0, reason: 'not inside the frame that shows the list');
      await tester.pump();
      expect(warmed, 1);
      await tester.pump(const Duration(seconds: 31));
      expect(warmed, 2);
      await tester.pump(const Duration(seconds: 30));
      expect(warmed, 3);
      warmer.left();
    });

    testWidgets('left stops the kit warm-up and the asking', (tester) async {
      final warmer = make(() async {});
      warmer.shown();
      await tester.pump();
      warmer.left();
      expect(stopped, 1);
      expect(warmer.isWarming, isFalse);
      await tester.pump(const Duration(minutes: 2));
      expect(warmed, 1, reason: 'nothing asks after the list went');
    });

    testWidgets('a kit that never answers holds nothing, and shown again does not stack timers', (tester) async {
      final warmer = make(() => Completer<void>().future);
      warmer.shown();
      warmer.shown();
      await tester.pump();
      expect(warmed, 2);
      await tester.pump(const Duration(seconds: 31));
      expect(warmed, 3, reason: 'one timer, not two');
      warmer.left();
    });

    testWidgets('a kit that throws (sync or async) never reaches the list', (tester) async {
      var warmer = RoomListWarmer(warm: () => throw StateError('sync'), stop: () => throw StateError('stop'));
      warmer.shown();
      await tester.pump();
      warmer.left();
      warmer = make(() async => throw StateError('async'));
      warmer.shown();
      await tester.pump();
      warmer.left();
      expect(tester.takeException(), isNull);
    });

    testWidgets('the kit is asked to warm the RTC edge while the list is up (no token host: the device does not call one)', (tester) async {
      var asked = 0;
      final previousKit = RoomListWarmer.kit;
      addTearDown(() => RoomListWarmer.kit = previousKit);
      RoomListWarmer.kit = () async => asked++;
      final warmer = RoomListWarmer(stop: () {});

      warmer.shown();
      await tester.pump();
      await tester.pump(const Duration(seconds: 31));
      warmer.left();

      expect(asked, greaterThanOrEqualTo(2));
    });
  });

  group('the gate (what "in front of the user" means)', () {
    late ValueNotifier<AppLifecycleState> lifecycle;
    late RoomListWarmer warmer;

    setUp(() {
      lifecycle = ValueNotifier(AppLifecycleState.resumed);
      warmer = make(() async {});
    });

    Widget page({bool enabled = true}) => RoomListWarmGate(enabled: enabled, warmer: warmer, lifecycle: lifecycle, child: const SizedBox());

    testWidgets('on screen and in the foreground: warming', (tester) async {
      await tester.pumpWidget(MaterialApp(home: page()));
      await tester.pump();
      expect(warmer.isWarming, isTrue);
      expect(warmed, 1);
      warmer.left();
    });

    testWidgets('the app goes to the background: stops; back to the foreground: warms again; a transient inactive changes nothing', (tester) async {
      await tester.pumpWidget(MaterialApp(home: page()));
      await tester.pump();

      lifecycle.value = AppLifecycleState.inactive;
      await tester.pump();
      expect(warmer.isWarming, isTrue);

      lifecycle.value = AppLifecycleState.paused;
      await tester.pump();
      expect(warmer.isWarming, isFalse);
      expect(stopped, 1);

      lifecycle.value = AppLifecycleState.resumed;
      await tester.pump();
      expect(warmer.isWarming, isTrue);
      expect(warmed, 2);
      warmer.left();
    });

    testWidgets('kept alive behind another tab of the shell: not warming until the rooms tab is the one in front', (tester) async {
      final inFront = ValueNotifier<bool>(false);
      await tester.pumpWidget(MaterialApp(
        home: RoomListWarmGate(warmer: warmer, lifecycle: lifecycle, tabInFront: inFront, child: const SizedBox()),
      ));
      await tester.pump();
      expect(warmer.isWarming, isFalse, reason: 'mounted (kept alive) but another tab is the one shown');
      expect(warmed, 0);

      inFront.value = true;
      await tester.pump();
      expect(warmer.isWarming, isTrue);

      inFront.value = false;
      await tester.pump();
      expect(warmer.isWarming, isFalse);
      expect(stopped, 1);
    });

    test('the rooms tab says when it enters and leaves the bar front', () {
      RoomTabInFront.value.value = true;
      roomHomeNavTab.onLeft!();
      expect(RoomTabInFront.value.value, isFalse);
      roomHomeNavTab.onEntered!();
      expect(RoomTabInFront.value.value, isTrue);
    });

    testWidgets('a room (any screen) pushed over the list stops it, and coming back starts it again', (tester) async {
      await tester.pumpWidget(MaterialApp(home: page()));
      await tester.pump();
      expect(warmer.isWarming, isTrue);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('room')))));
      await tester.pumpAndSettle();
      expect(warmer.isWarming, isFalse, reason: 'a room is open in front of the list');

      navigator.pop();
      await tester.pumpAndSettle();
      expect(warmer.isWarming, isTrue);
      warmer.left();
    });

    testWidgets('a home without a rooms tab never warms; closing the page stops it', (tester) async {
      await tester.pumpWidget(MaterialApp(home: page(enabled: false)));
      await tester.pump();
      expect(warmed, 0);

      await tester.pumpWidget(MaterialApp(home: page()));
      await tester.pump();
      expect(warmer.isWarming, isTrue);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(warmer.isWarming, isFalse);
    });
  });

  group('every home look carries the gate', () {
    String read(String path) => File(path).readAsStringSync().replaceAll('\r' + '\n', '\n');

    test('the default and sticky home (HomePage) and the three themed homes (ThemedHomePage: asri, zujaji, mico) are wrapped', () {
      expect(read('lib/src/features/room/presentation/home/view/home_page.dart'), contains("RoomListWarmGate(enabled: homeTabShown('rooms')"));
      final themed = read('lib/src/features/room/home_looks/shared/themed_home_page.dart');
      expect(themed, contains("RoomListWarmGate(" + '\n' + "        enabled: homeTabShown('rooms')"));
      for (final look in ['header_tabs/header_tabs_home_page.dart', 'chip_filters/chip_filters_home_page.dart', 'mico/mico_home_page.dart']) {
        expect(read('lib/src/features/room/home_looks/$look'), contains('ThemedHomePage('), reason: look);
      }
    });

    test('the old per-tab hooks no longer warm (the gate is the one place)', () {
      expect(read('lib/src/features/room/presentation/home_rooms/rooms_home_tabs.dart'), isNot(contains('roomListWarmer')));
    });
  });
}
