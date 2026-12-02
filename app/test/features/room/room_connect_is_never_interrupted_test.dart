import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_connect_guard.dart';

/// THE FIRST ROOM OF A LAUNCH CARRIED NO SOUND, AND SAID NOTHING.
///
/// Measured from the owner's device log (logs/samsung2.log, 2026-09-22, four
/// launches in twelve minutes, all four on the SAME audio room 117):
///
///   PID 27270  token 200 (1136 B)  onAddTrack 0  getUserMedia 0   <- broken
///   PID 28567  token 200           onAddTrack 2  getUserMedia 1
///   PID 6955   token 200           onAddTrack 1  getUserMedia 1
///
/// The one thing present in 27270 and in no other session:
///
///   07:23:46.915  START GrantPermissionsActivity (BLUETOOTH_CONNECT)
///   07:23:46.928  jingle_peerconnection_so loaded      <- the engine connects
///   07:23:47.045  App backgrounded
///   07:23:48.646  App foregrounded
///   07:23:49.755  onConnectionChangeCONNECTED
///
/// `RoomScreen.onControllerReady` asked for BLUETOOTH_CONNECT unconditionally,
/// and the kit fires that hook microseconds before its own `_connect()`. On the
/// one launch where the permission was not granted yet, the dialog paused the
/// activity across the entire handshake. The room connected on a valid token
/// and then carried no media in either direction for three minutes — two people
/// in one room, neither hearing the other — with no error, no toast, no log.
/// Granting is permanent, so the next launch was clean: the whole "first time
/// broken, second time fine" report is this one dialog.
///
/// Locked here:
///   1. the rule — a room permission dialog waits for a connected, foregrounded
///      room, so it can never land inside a handshake again,
///   2. the guard — a connect that DID get interrupted has to say so, because
///      the thing that cost three minutes of a live conversation was the
///      silence, not the interruption,
///   3. the call site — `room_screen.dart` must ask through the rule, not
///      straight out. Without this the rule is a file nobody calls.
void main() {
  group('a permission dialog never lands inside a room connect', () {
    test('no prompt while the room is still connecting', () {
      expect(
        RoomConnectGuard.mayPrompt(
          isConnected: false,
          lifecycle: AppLifecycleState.resumed,
        ),
        isFalse,
        reason: 'this is the 27270 case: the dialog paused the app across the '
            'whole handshake and the media session never opened',
      );
    });

    test('no prompt while the app is not in the foreground', () {
      expect(
        RoomConnectGuard.mayPrompt(
          isConnected: true,
          lifecycle: AppLifecycleState.paused,
        ),
        isFalse,
      );
    });

    test('prompt once the room is connected and on screen', () {
      expect(
        RoomConnectGuard.mayPrompt(
          isConnected: true,
          lifecycle: AppLifecycleState.resumed,
        ),
        isTrue,
        reason: 'bluetooth routing is still wanted — just not mid-connect',
      );
    });
  });

  group('an interrupted connect is never silent', () {
    test('a connect that kept the foreground is not reported', () {
      final reasons = <String>[];
      final watchdog = RoomConnectWatchdog(onSuspect: reasons.add);

      watchdog.connectStarted();
      watchdog.lifecycleChanged(AppLifecycleState.resumed);
      watchdog.connected();

      expect(reasons, isEmpty);
    });

    test('a connect interrupted by a pause is reported', () {
      final reasons = <String>[];
      final watchdog = RoomConnectWatchdog(onSuspect: reasons.add);

      // Exactly the 27270 sequence.
      watchdog.connectStarted();
      watchdog.lifecycleChanged(AppLifecycleState.paused);
      watchdog.lifecycleChanged(AppLifecycleState.resumed);
      watchdog.connected();

      expect(reasons, hasLength(1),
          reason: 'the session the owner sat in for three minutes must not '
              'look identical to a healthy one');
      expect(reasons.single, contains('audio session'));
    });

    test('it reports once, then disarms', () {
      final reasons = <String>[];
      final watchdog = RoomConnectWatchdog(onSuspect: reasons.add);

      watchdog.connectStarted();
      watchdog.lifecycleChanged(AppLifecycleState.paused);
      watchdog.connected();
      watchdog.connected();

      expect(reasons, hasLength(1));
      expect(watchdog.isArmed, isFalse);
    });

    test('a pause AFTER the room connected is not a connect failure', () {
      final reasons = <String>[];
      final watchdog = RoomConnectWatchdog(onSuspect: reasons.add);

      watchdog.connectStarted();
      watchdog.connected();
      watchdog.lifecycleChanged(AppLifecycleState.paused);

      expect(reasons, isEmpty,
          reason: 'minimising a working room is normal, not a broken session');
    });

    test('a cancelled entry stops reporting', () {
      final reasons = <String>[];
      final watchdog = RoomConnectWatchdog(onSuspect: reasons.add);

      watchdog.connectStarted();
      watchdog.lifecycleChanged(AppLifecycleState.paused);
      watchdog.cancel();
      watchdog.connected();

      expect(reasons, isEmpty);
    });
  });

  test('the audio room asks through the rule, not straight out', () {
    const path = 'lib/src/features/room/presentation/room_screen.dart';
    final source = File(path).readAsStringSync();

    final controllerReady = source.indexOf('onControllerReady:');
    expect(controllerReady, isNonNegative,
        reason: '$path must still have the pre-connect hook this locks');

    // The hook body up to the next top-level callback. A bare request anywhere
    // in it is the bug: the kit connects the moment the hook returns.
    final hook = source.substring(controllerReady);
    final bareRequest = RegExp(
      r'Methods\.requestPermission\(\s*Permission\.bluetoothConnect',
    );
    expect(bareRequest.hasMatch(hook), isFalse,
        reason: 'asking for BLUETOOTH_CONNECT inside onControllerReady raises '
            'a dialog microseconds before the engine connects — that is the '
            'measured cause of the silent room (PID 27270)');

    expect(source.contains('RoomConnectGuard'), isTrue,
        reason: '$path must route the request through RoomConnectGuard');
    expect(source.contains('RoomConnectWatchdog'), isTrue,
        reason: '$path must arm the watchdog so an interrupted connect is '
            'visible instead of silent');
  });
}
