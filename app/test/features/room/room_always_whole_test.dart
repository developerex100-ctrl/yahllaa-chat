import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/widgets/person_placeholder.dart';
import 'package:general/src/features/room/presentation/component/widgets/room_background.dart';
import 'package:general/src/features/room/presentation/engine_state/room_engine_overlay.dart';
import 'package:general/src/features/room/presentation/engine_state/room_engine_state.dart';
import 'package:general/src/features/room/presentation/engine_state/room_offline_bottom_bar.dart';
import 'package:general/src/features/room/room_panel.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

/// Owner 2026-11-10 (v29/v30 on appgo-test, no engine keys): the room must look whole in every state. The kit draws its connecting skeleton (grey
/// circles, no bottom bar) until the engine token comes; on appgo-test the token answers 503, so the user stayed on the skeleton with a grey
/// background and a person placeholder in the middle.

/// A source file with its line ends as LF: a tree with autocrlf has CRLF, and a search for a line end must not depend on that.
String source(String path) => File(path).readAsStringSync().replaceAll('\r\n', '\n');

void main() {
  Widget host(Widget child) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: Stack(children: [child]))),
      );

  setUp(() {
    RoomBackground.imgBackground.value = '';
    RoomPanel.defaultBackground = '';
  });

  group('the background', () {
    testWidgets('with no address (no room picture, no default from the admin) the room draws no picture at all: no built-in one, no person placeholder', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(const RoomBackground()));

      expect(find.byType(Image), findsNothing);
      expect(find.byType(PersonPlaceholder), findsNothing);
    });

    test('the app ships no background of its own: no file, no declaration, no name for it', () {
      expect(File('lib/src/features/room/assets/images/room_default_background.webp').existsSync(), isFalse);
      expect(source('lib/src/features/room/assets.yaml'), isNot(contains('room_default_background')));
      expect(source('pubspec.yaml'), isNot(contains('room_default_background')));
      expect(source('lib/src/features/room/room_assets.dart'), isNot(contains('defaultBackground')));
    });

    test('an address that is there is drawn, and a picture that fails draws nothing, not a built-in picture or a placeholder', () {
      RoomBackground.imgBackground.value = 'https://example.test/bg.jpg';
      expect(RoomBackground.addressToDraw(), 'https://example.test/bg.jpg');
      final background = source('lib/src/features/room/presentation/component/widgets/room_background.dart');
      final flat = background.replaceAll(RegExp(r'\s+'), '');
      expect(flat, contains('fallbackBuilder:(_)=>constSizedBox.shrink()'));
      expect(flat, isNot(contains('Image.asset')));
      expect(flat, isNot(contains('builtIn')));
    });
  });

  group('the engine state', () {
    test('trying again twice only counts: the room is asked for the engine again, never entered again', () {
      final state = RoomEngineState()..failed();
      state.retry();
      state.retry();

      expect(state.attempt, 2);
      expect(state.status, RoomEngineStatus.connecting);
      final screen = source('lib/src/features/room/presentation/room_screen.dart');
      final start = screen.indexOf('void _retryEngine()');
      final end = screen.indexOf('\n  }\n', start);
      expect(start, isNonNegative, reason: '_retryEngine is in the room screen');
      expect(end, greaterThan(start), reason: 'the end of _retryEngine is found');
      final body = screen.substring(start, end);
      for (final enters in ['navigateToRoom', 'EnterRoom', 'enterRoom', 'setupRoomAndUser', 'RoomEntryRequest']) {
        expect(body, isNot(contains(enters)), reason: 'retry must not enter the room again ($enters)');
      }
      state.dispose();
    });

    test('a connect that neither succeeds nor fails turns into a failed one after the timeout', () {
      fakeAsync((async) {
        final state = RoomEngineState(connectTimeout: const Duration(seconds: 20))..startConnecting();
        async.elapse(const Duration(seconds: 19));
        expect(state.status, RoomEngineStatus.connecting);
        async.elapse(const Duration(seconds: 2));
        expect(state.status, RoomEngineStatus.failed);
        state.dispose();
      });
    });

    test('a connect that succeeds is not turned into a failed one', () {
      fakeAsync((async) {
        final state = RoomEngineState()..startConnecting();
        state.connected();
        async.elapse(const Duration(minutes: 1));
        expect(state.status, RoomEngineStatus.connected);
        state.dispose();
      });
    });

    test('the connect error handler no longer ends in the English toast: it says so inside the room', () {
      final screen = source('lib/src/features/room/presentation/room_screen.dart');
      final start = screen.indexOf('onConnectError:');
      final handler = screen.substring(start, screen.indexOf('config: UTDAudioRoomConfig', start));
      expect(handler, contains('_engine.failed()'));
      expect(handler, isNot(contains('liveServiceUnavailable')));
      expect(handler, isNot(contains('AppToast')));
    });
  });

  group('the room when the engine is not reachable', () {
    UTDRoomMode mode() => const UTDRoomMode(id: '3', seatCount: 9, rows: [
          [0],
          [1, 2, 3, 4],
          [5, 6, 7, 8],
        ]);

    testWidgets('shows the message, the try-again button, the seats and the bottom bar, and throws nothing', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = RoomEngineState()..failed();
      var retried = 0;
      await tester.pumpWidget(host(RoomEngineOverlay(
        state: state,
        mode: mode(),
        topOffset: () => 100,
        onRetry: () => retried++,
        bottomBar: const RoomOfflineBottomBar(),
      )));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('room_engine_notice')), findsOneWidget);
      expect(find.text(RoomStrings.engineUnavailableTitle), findsOneWidget);
      expect(find.text(RoomStrings.engineUnavailableSub), findsOneWidget);
      expect(find.byKey(const ValueKey('room_offline_bottom_bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('room_built_in_background')), findsNothing, reason: 'the app has no background of its own');

      await tester.tap(find.text(RoomStrings.engineRetry));
      await tester.tap(find.text(RoomStrings.engineRetry));
      expect(retried, 2);
      state.dispose();
    });

    testWidgets('draws the instant layer (no failure notice) while the first connect waits, and nothing once the kit body is up', (tester) async {
      final state = RoomEngineState()..startConnecting();
      await tester.pumpWidget(host(RoomEngineOverlay(
        state: state,
        mode: mode(),
        topOffset: () => 100,
        onRetry: () {},
        bottomBar: const RoomOfflineBottomBar(),
      )));

      expect(find.byKey(const ValueKey('room_engine_instant')), findsOneWidget);
      expect(find.byKey(const ValueKey('room_engine_failed')), findsNothing);
      expect(find.byKey(const ValueKey('room_engine_notice')), findsNothing, reason: 'nothing has failed');
      expect(find.byKey(const ValueKey('room_offline_bottom_bar')), findsOneWidget);
      state.bodyReady();
      await tester.pump();
      expect(find.byKey(const ValueKey('room_engine_instant')), findsNothing);
      expect(find.byKey(const ValueKey('room_engine_failed')), findsNothing);
      state.dispose();
    });

    testWidgets('a connected room draws nothing, and a retry brings the layer back as the failure one', (tester) async {
      final state = RoomEngineState()..startConnecting();
      await tester.pumpWidget(host(RoomEngineOverlay(
        state: state,
        mode: mode(),
        topOffset: () => 100,
        onRetry: () {},
        bottomBar: const RoomOfflineBottomBar(),
      )));
      state.connected();
      await tester.pump();
      expect(find.byKey(const ValueKey('room_engine_instant')), findsNothing);
      state.retry();
      await tester.pump();
      expect(find.byKey(const ValueKey('room_engine_failed')), findsOneWidget);
      expect(find.byKey(const ValueKey('room_engine_notice')), findsOneWidget);
      state.dispose();
    });

    testWidgets('the bar buttons that need the engine are drawn off and pressing one throws nothing', (tester) async {
      await tester.pumpWidget(host(const RoomOfflineBottomBar()));

      await tester.tap(find.text(RoomStrings.engineBarWrite));
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  });
}
