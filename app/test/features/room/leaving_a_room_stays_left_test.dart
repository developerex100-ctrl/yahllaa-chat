import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/ended_session_guard.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart'
    show UTDConnectionState, UTDReconnectSchedule, UTDRoomController, UTDTokenDeniedException;

/// DUPLICATE_IDENTITY: THE ROOM THE USER LEFT CAME BACK.
///
/// NUO Live user 60, 10-19 11:01 UTC: three entries began 2.4s, 4s and 9.9s
/// after the previous entry, whose connect was not yet active. The kit's
/// `leave()` ends the session that exists; a join still between its token and
/// its dial is not one, so the dial completed after the app had moved on (and
/// re-armed the kit's auto-rejoin), and the engine saw one identity twice.
void main() {
  test('a join that completes after leave() is closed again', () async {
    final state = ValueNotifier(UTDConnectionState.connecting);
    var leaves = 0;
    var recoveryStopped = false;
    await endRoomSession(
      state: state,
      leave: () async => leaves++,
      stopRecovery: () => recoveryStopped = true,
      watch: const Duration(seconds: 5),
    );
    expect(recoveryStopped, isTrue);
    expect(leaves, 1);

    state.value = UTDConnectionState.connected; // the zombie dial lands
    await Future<void>.delayed(Duration.zero);
    expect(leaves, 2, reason: 'the late session must be closed');
  });

  test('recovery is stopped BEFORE the leave', () async {
    final order = <String>[];
    await endRoomSession(
      state: ValueNotifier(UTDConnectionState.disconnected),
      leave: () async => order.add('leave'),
      stopRecovery: () => order.add('stop'),
      watch: const Duration(milliseconds: 50),
    );
    expect(order, ['stop', 'leave']);
  });

  test('connected, and leave() ends it: closed once, no loop', () async {
    final state = ValueNotifier(UTDConnectionState.connected);
    var leaves = 0;
    await endRoomSession(
      state: state,
      leave: () async {
        leaves++;
        state.value = UTDConnectionState.disconnected;
      },
      stopRecovery: () {},
      watch: const Duration(seconds: 5),
    );
    expect(leaves, 1);
  });

  test('E7 still connected when leave() returns: closed again', () async {
    final state = ValueNotifier(UTDConnectionState.connected);
    var leaves = 0;
    await endRoomSession(
      state: state,
      leave: () async => leaves++, // a leave() that did not take effect
      stopRecovery: () {},
      watch: const Duration(seconds: 5),
    );
    expect(leaves, 2);
  });

  test('the watch ends: a later connect is not touched', () async {
    final state = ValueNotifier(UTDConnectionState.connecting);
    var leaves = 0;
    await endRoomSession(
      state: state,
      leave: () async => leaves++,
      stopRecovery: () {},
      watch: const Duration(milliseconds: 50),
    );
    await Future<void>.delayed(const Duration(milliseconds: 120));
    state.value = UTDConnectionState.connected;
    await Future<void>.delayed(Duration.zero);
    expect(leaves, 1);
  });

  test('a throwing leave never escapes the watch', () async {
    final state = ValueNotifier(UTDConnectionState.connecting);
    var calls = 0;
    await endRoomSession(
      state: state,
      leave: () async {
        calls++;
        if (calls > 1) throw StateError('boom');
      },
      stopRecovery: () {},
      watch: const Duration(seconds: 5),
    );
    state.value = UTDConnectionState.connected;
    await Future<void>.delayed(Duration.zero);
    expect(calls, 2);
  });

  test('a late close is vetoed while another room is minimized', () async {
    final state = ValueNotifier(UTDConnectionState.connecting);
    var leaves = 0;
    var otherRoomMinimized = true;
    await endRoomSession(
      state: state,
      leave: () async => leaves++,
      stopRecovery: () {},
      mayClose: () => !otherRoomMinimized,
      watch: const Duration(seconds: 5),
    );
    state.value = UTDConnectionState.connected;
    await Future<void>.delayed(Duration.zero);
    expect(leaves, 1, reason: 'leave() would dismiss the minimize singleton');
    otherRoomMinimized = false;
    state.value = UTDConnectionState.disconnected;
    state.value = UTDConnectionState.connected;
    await Future<void>.delayed(Duration.zero);
    expect(leaves, 2);
  });

  test('E9 endAudioRoomSession turns the kit auto-rejoin off', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final controller = UTDRoomController(tokenProvider: (_) async => throw const UTDTokenDeniedException());
    expect(identical(controller.reconnectSchedule, UTDReconnectSchedule.disabled), isFalse);
    await endAudioRoomSession(controller).timeout(const Duration(seconds: 5));
    expect(identical(controller.reconnectSchedule, UTDReconnectSchedule.disabled), isTrue);
    controller.dispose();
  });

  test('every app-side leave of the audio session goes through the guard', () {
    for (final f in [
      'lib/src/features/room/presentation/room_runtime_impl.dart',
      'lib/src/features/room/presentation/manager/room_cleanup_helper.dart',
    ]) {
      final src = File(f).readAsStringSync();
      expect(src.contains('endAudioRoomSession('), isTrue, reason: f);
    }
    final sw = File('lib/src/features/room/presentation/room_runtime_impl.dart')
        .readAsStringSync();
    expect(sw.contains('oldController?.leave()'), isFalse);
  });
}
