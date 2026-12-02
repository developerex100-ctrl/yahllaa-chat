import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/seat_connection_gate.dart';
import 'package:general/src/features/room/presentation/seat_take_flow.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart'
    show UTDConnectionState;

/// "COULD NOT TAKE THE SEAT" ON A ROOM THE USER WAS ALREADY INSIDE.
///
/// NUO Live (Pakistan): users tap "Take On Seat" and get the error. The engine
/// never saw a request. `UTDSeatController.takeSeat` (utd_audio_room_kit 3.11.0)
/// returns false locally, sending nothing, unless the connection is `connected`
/// at that instant, and the seat grid is on screen and tappable from token
/// receipt, before the connection resolves. On a slow path that window is
/// seconds long, and the old `_takeSeat` turned every tap inside it into a
/// terminal error.
///
/// The first group tests the wait itself, the second runs the real seat-tap
/// decision (`runSeatTake`, which the sheet's `_takeSeat` delegates to) against
/// a fake session.
void main() {
  const short = Duration(milliseconds: 300);

  group('awaitConnectionForSeat', () {
    test('already connected: no wait, no rejoin', () async {
      final state = ValueNotifier(UTDConnectionState.connected);
      var rejoined = 0;
      final ok = await awaitConnectionForSeat(
        state: state,
        rejoin: () async {
          rejoined++;
          return true;
        },
        timeout: short,
      );
      expect(ok, isTrue);
      expect(rejoined, 0);
    });

    test('connecting: waits, succeeds when it connects, no redial', () async {
      final state = ValueNotifier(UTDConnectionState.connecting);
      var rejoined = 0;
      final pending = awaitConnectionForSeat(
        state: state,
        rejoin: () async {
          rejoined++;
          return true;
        },
        timeout: const Duration(seconds: 5),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      state.value = UTDConnectionState.connected;
      expect(await pending, isTrue);
      expect(rejoined, 0);
    });

    test('reconnecting: waits, does not open a second session', () async {
      final state = ValueNotifier(UTDConnectionState.reconnecting);
      var rejoined = 0;
      final pending = awaitConnectionForSeat(
        state: state,
        rejoin: () async {
          rejoined++;
          return true;
        },
        timeout: const Duration(seconds: 5),
      );
      state.value = UTDConnectionState.connected;
      expect(await pending, isTrue);
      expect(rejoined, 0);
    });

    test('error/disconnected: asks the kit to rejoin, then waits', () async {
      for (final down in [
        UTDConnectionState.error,
        UTDConnectionState.disconnected,
      ]) {
        final state = ValueNotifier(down);
        var rejoined = 0;
        final ok = await awaitConnectionForSeat(
          state: state,
          rejoin: () async {
            rejoined++;
            state.value = UTDConnectionState.connected;
            return true;
          },
          timeout: const Duration(seconds: 5),
        );
        expect(ok, isTrue, reason: '$down');
        expect(rejoined, 1, reason: '$down');
      }
    });

    test('never connects: gives up after the bound', () async {
      final state = ValueNotifier(UTDConnectionState.connecting);
      final ok = await awaitConnectionForSeat(
        state: state,
        rejoin: () async => false,
        timeout: short,
      );
      expect(ok, isFalse);
      state.value = UTDConnectionState.connected; // listener released
    });

    test('a rejoin that throws is not an unhandled error', () async {
      final state = ValueNotifier(UTDConnectionState.error);
      final ok = await awaitConnectionForSeat(
        state: state,
        rejoin: () async => throw StateError('no token'),
        timeout: short,
      );
      expect(ok, isFalse);
    });
  });

  group('runSeatTake (the real seat-tap decision, fake session)', () {
    test('G5 initial wait: tapped while connecting, seated after connect',
        () async {
      final port = FakePort(UTDConnectionState.connecting);
      final run = runSeatTake(port, index: 3, userId: 'u');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(port.takes, 0, reason: 'nothing is sent before the connection');
      expect(port.connectingShown, 1);
      port.state.value = UTDConnectionState.connected;
      expect(await run, SeatTakeOutcome.seated);
      expect(port.takes, 1);
    });

    test('G3 a real refusal while connected is never retried', () async {
      final port = FakePort(UTDConnectionState.connected)..takeResult = false;
      expect(await runSeatTake(port, index: 3, userId: 'u'),
          SeatTakeOutcome.refused);
      expect(port.takes, 1);
      expect(port.connectingShown, 0);
    });

    test('G3 request-mode refusal goes to a single speaker request', () async {
      final port = FakePort(UTDConnectionState.connected)
        ..takeResult = false
        ..requestMode = true;
      expect(await runSeatTake(port, index: 3, userId: 'u'),
          SeatTakeOutcome.requestSent);
      expect(port.requests, 1);
    });

    test('kit 4.0.3: the microphone was refused in a request-mode room: no speaker request goes out (the user would get a success toast)', () async {
      final port = FakePort(UTDConnectionState.connected)
        ..takeResult = false
        ..micDeniedNow = true
        ..requestMode = true;
      expect(await runSeatTake(port, index: 3, userId: 'u'), SeatTakeOutcome.micDenied);
      expect(port.requests, 0);
      expect(port.takes, 1);
    });

    test('kit 4.0.3: the microphone was refused in a normal room: its own outcome, not "refused" (the sheet would add a second message)', () async {
      final port = FakePort(UTDConnectionState.connected)
        ..takeResult = false
        ..micDeniedNow = true;
      expect(await runSeatTake(port, index: 3, userId: 'u'), SeatTakeOutcome.micDenied);
      expect(port.requests, 0);
    });

    test('a take that failed for another reason in a request-mode room still goes to a speaker request', () async {
      final port = FakePort(UTDConnectionState.connected)
        ..takeResult = false
        ..requestMode = true;
      expect(await runSeatTake(port, index: 3, userId: 'u'), SeatTakeOutcome.requestSent);
    });

    test('a connection that dropped between wait and call earns one retry',
        () async {
      final port = FakePort(UTDConnectionState.connected)
        ..takeResult = false
        ..onTake = (p) => p.state.value = UTDConnectionState.reconnecting;
      final run = runSeatTake(port, index: 3, userId: 'u');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      port
        ..takeResult = true
        ..onTake = null
        ..state.value = UTDConnectionState.connected;
      expect(await run, SeatTakeOutcome.seated);
      expect(port.takes, 2);
    });

    test('two taps while one waits: the second is ignored, one take only',
        () async {
      final port = FakePort(UTDConnectionState.connecting);
      final first = runSeatTake(port, index: 3, userId: 'u');
      final second = runSeatTake(port, index: 3, userId: 'u');
      expect(await second, SeatTakeOutcome.ignored);
      port.state.value = UTDConnectionState.connected;
      expect(await first, SeatTakeOutcome.seated);
      expect(port.takes, 1);
      expect(port.requests, 0);
      expect(await runSeatTake(port, index: 3, userId: 'u'),
          SeatTakeOutcome.seated,
          reason: 'the room is free for the next tap afterwards');
    });

    test('no connection within the wait: stops, no attempt', () async {
      final port = FakePort(UTDConnectionState.connecting);
      final out = await runSeatTake(port,
          index: 3, userId: 'u', wait: const Duration(milliseconds: 80));
      expect(out, SeatTakeOutcome.notConnected);
      expect(port.takes, 0);
      expect(port.requests, 0);
    });

    test('the user left the room while waiting: returns, no attempt',
        () async {
      final port = FakePort(UTDConnectionState.connecting);
      final run = runSeatTake(port, index: 3, userId: 'u');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      port.abandoned = true;
      port.state.value = UTDConnectionState.connected;
      expect(await run, SeatTakeOutcome.abandoned);
      expect(port.takes, 0);
    });

    test('a down connection is rejoined through the kit, once', () async {
      final port = FakePort(UTDConnectionState.error);
      expect(await runSeatTake(port, index: 3, userId: 'u'),
          SeatTakeOutcome.seated);
      expect(port.rejoins, 1);
    });

    test('already seated: a move, not a take', () async {
      final port = FakePort(UTDConnectionState.connected)..seatedAt = 2;
      expect(await runSeatTake(port, index: 3, userId: 'u'),
          SeatTakeOutcome.seated);
      expect(port.moves, 1);
      expect(port.takes, 0);
    });
  });

  test('the sheet delegates to runSeatTake, no second copy of the logic', () {
    final src = File(
      'lib/src/features/room/presentation/component/widgets/'
      'seat_options_sheet.dart',
    ).readAsStringSync();
    expect(src.contains('runSeatTake('), isTrue);
    expect(src.contains('seatController.takeSeat(index, userId);'), isTrue,
        reason: 'only the port adapter touches the kit');
    expect(src.contains('lastSeatError.value?.code == RoomMicDeniedNotice.code'), isTrue,
        reason: 'the port reads the kit refusal of the microphone from the last seat error');
    expect(RegExp(r'await controller\.seatController\.takeSeat').hasMatch(src),
        isFalse);
  });
}

class FakePort implements SeatTakePort {
  FakePort(UTDConnectionState s) : state = ValueNotifier(s);

  final ValueNotifier<UTDConnectionState> state;
  int takes = 0, moves = 0, requests = 0, rejoins = 0, connectingShown = 0;
  bool takeResult = true;
  bool requestMode = false;
  bool micDeniedNow = false;
  bool abandoned = false;
  int seatedAt = -1;
  void Function(FakePort)? onTake;

  @override
  Object get session => this;
  @override
  bool get isConnected => state.value == UTDConnectionState.connected;
  @override
  ValueListenable<UTDConnectionState> get connectionState => state;
  @override
  Future<bool> rejoin() async {
    rejoins++;
    state.value = UTDConnectionState.connected;
    return true;
  }

  @override
  int seatIndexOf(String userId) => seatedAt;
  @override
  Future<bool> moveSeat(String userId, int index) async {
    moves++;
    return takeResult;
  }

  @override
  Future<bool> takeSeat(int index, String userId) async {
    takes++;
    onTake?.call(this);
    return takeResult;
  }

  @override
  bool get isRequestMode => requestMode;
  @override
  Future<bool> requestToSpeak() async {
    requests++;
    return true;
  }

  @override
  bool get micDenied => micDeniedNow;
  @override
  bool get isAbandoned => abandoned;
  @override
  void showConnecting() => connectingShown++;
}
