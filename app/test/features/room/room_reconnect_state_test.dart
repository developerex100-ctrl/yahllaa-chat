// What the room shows and does while the connection is gone (v71, 11-21: no "Reconnecting..." bar, and the seat lost). With the REAL controller and the
// SDK's own recovery (test seams only for the clock and the dial): a drop that exhausts the media engine's own attempts puts the controller in
// `reconnecting`, the bar shows, and when the dial succeeds the state is `connected` and the bar is gone. And the guard that stops recovery
// (`endAudioRoomSession`) is called only on the way OUT of a room: after it, a drop is `disconnected` and nothing is retried.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/ended_session_guard.dart';
import 'package:general/src/features/room/presentation/engine_state/room_connection_trace.dart';
import 'package:general/src/features/room/presentation/engine_state/room_reconnecting_banner.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';
import 'package:utd_media_client/utd_media_client.dart' show DisconnectReason;
import 'package:utd_stream_sdk/utd_stream_sdk.dart' as sdk;
import 'sdk_connectivity_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(mockSdkConnectivityChannel);

  UTDRoomController kit() {
    final c = UTDRoomController(tokenProvider: (r) async => UTDTokenResponse(token: 't', url: 'wss://x', roomName: '9904792'));
    // what a first token of the room leaves behind: the arguments a redial replays to the app's provider
    c.debugSeedTokenRequest(const UTDTokenRequest(identity: '42', roomName: '9904792', roomOwnerId: '7', type: 'audio_room', role: 'audience'));
    return c;
  }

  Widget bar(UTDRoomController c) => ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, __) => MaterialApp(
          home: Scaffold(body: Stack(children: [RoomReconnectingBanner(controller: ValueNotifier<UTDRoomController?>(c), topOffset: () => 96)])),
        ),
      );

  testWidgets('a drop that the media engine gave up on is `reconnecting`: the bar shows, and it is gone when the redial succeeds', (tester) async {
    await tester.runAsync(() async {});
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = kit();
    final dial = Completer<void>();
    var dials = 0;
    c.session.debugClock(DateTime.now, (d) async {});
    // the token of a redial: the SDK asks the controller's mint (the app's provider); here the mint is the SDK's own seam, the platform calls it makes are not in a test
    c.session.rejoinTokenProvider = () async => sdk.UTDTokenResponse(token: 't', url: 'wss://x', roomName: '9904792', userToken: '');
    c.session.debugDialer = (token) {
      dials++;
      return dial.future;
    };

    await tester.pumpWidget(bar(c));
    expect(find.byKey(const ValueKey('room_reconnecting_banner')), findsNothing);

    // the media engine used up its resume attempts (about 45 s after the connection went): the SDK starts its own recovery
    c.session.debugEngineDisconnected(DisconnectReason.reconnectAttemptsExceeded);
    await tester.pump();
    expect(c.connectionState.value, UTDConnectionState.reconnecting);
    expect(find.byKey(const ValueKey('room_reconnecting_banner')), findsOneWidget);

    // the network is back: the redial lands
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(dials, greaterThanOrEqualTo(1), reason: 'the SDK redialled with a token of the app provider');
    dial.complete();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(c.connectionState.value, UTDConnectionState.connected);
    expect(find.byKey(const ValueKey('room_reconnecting_banner')), findsNothing);
    c.dispose();
  });

  testWidgets('after the exit guard the same drop is `disconnected`: nothing is retried and there is no bar (so the guard must run only when a room is left)', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = kit();
    var dials = 0;
    c.session.debugClock(DateTime.now, (d) async {});
    c.session.rejoinTokenProvider = () async => sdk.UTDTokenResponse(token: 't', url: 'wss://x', roomName: '9904792', userToken: '');
    c.session.debugDialer = (token) async => dials++;

    await endAudioRoomSession(c);
    await tester.pumpWidget(bar(c));
    c.session.debugEngineDisconnected(DisconnectReason.reconnectAttemptsExceeded);
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));

    expect(c.connectionState.value, isNot(UTDConnectionState.reconnecting));
    expect(dials, 0);
    expect(find.byKey(const ValueKey('room_reconnecting_banner')), findsNothing);
    expect(c.reconnectSchedule.enabled, isFalse);
    await tester.pump(kEndedSessionWatch + const Duration(seconds: 1)); // the guard's own watch of the old session runs out
    c.dispose();
  });

  test('the exit guard is called from the ways out of a room only (exit, room switch, abandoned exit), never from a connection event', () {
    final callers = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      if (RegExp(r'endAudioRoomSession\(|endAudioSession\(|endRoomSession\(').hasMatch(src)) callers.add(f.path.replaceAll(r'\', '/'));
    }
    callers.sort();
    expect(callers, [
      'lib/src/features/room/presentation/ended_session_guard.dart',
      'lib/src/features/room/presentation/manager/room_cleanup_helper.dart',
      'lib/src/features/room/presentation/room_runtime_impl.dart',
    ]);
    // the screen's connection handlers (state, error, force exit) do not name it
    final screen = File('lib/src/features/room/presentation/room_screen.dart').readAsStringSync();
    expect(screen.contains('endAudioRoomSession'), isFalse);
    expect(screen.contains('reconnectSchedule'), isFalse);
  });

  test('every change of the connection state is one [ROOM_CONN] line with the two states and the seconds, and nothing else', () {
    final state = ValueNotifier(UTDConnectionState.connected);
    final lines = <String>[];
    final trace = RoomConnectionTrace(state, sink: (tag, m) => lines.add('[$tag] $m'));

    state.value = UTDConnectionState.reconnecting;
    state.value = UTDConnectionState.connected;
    state.value = UTDConnectionState.connected; // no change: no line
    trace.dispose();
    state.value = UTDConnectionState.disconnected; // watched no more: no line

    expect(lines, hasLength(3));
    expect(lines[0], '[ROOM_CONN] watching state=connected');
    expect(lines[1], matches(RegExp(r'^\[ROOM_CONN\] state=connected->reconnecting t=\+\d+\.\ds$')));
    expect(lines[2], matches(RegExp(r'^\[ROOM_CONN\] state=reconnecting->connected t=\+\d+\.\ds$')));
  });

  test('the room screen watches the controller it is given with the trace, and stops with the screen', () {
    final screen = File('lib/src/features/room/presentation/room_screen.dart').readAsStringSync();
    expect(screen.contains('_connTrace = RoomConnectionTrace(controller.connectionState)'), isTrue);
    // two disposals: before a new trace replaces the old one (a controller can be given twice), and in the screen's own dispose()
    expect('_connTrace?.dispose();'.allMatches(screen).length, 2);
    final disposeStart = screen.indexOf('void dispose()');
    final disposeBody = screen.substring(disposeStart, screen.indexOf('super.dispose()', disposeStart));
    expect(disposeBody.contains('_connTrace?.dispose();'), isTrue, reason: 'the listener must stop with the screen');
    expect(screen.indexOf('_connTrace?.dispose();', screen.indexOf('onControllerReady')) < screen.indexOf('_connTrace = RoomConnectionTrace('), isTrue, reason: 'the old trace is stopped before the new one starts');
  });
}
