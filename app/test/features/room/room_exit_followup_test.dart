import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/manager/room_cleanup_helper.dart';
import 'package:general/src/features/room/presentation/room_runtime_impl.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/presentation/manager/room_mode/room_mode_cubit.dart';
import 'package:general/src/features/room/room_runtime.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' as audio;

/// What an exit does when the teardown is slow, from the pieces: which controller the audio step ends, what giving up on an exit does to the room's
/// own controller, that a room entered while an exit hangs is left alone, and that the floating window's exit is bounded.
class _Seat implements audio.UTDSeatController {
  final List<String> left = [];

  /// The controller's constructor (4.1.0) hands the seats to the muted-mic preparer.
  @override
  final ValueNotifier<List<audio.SeatState>> seats = ValueNotifier<List<audio.SeatState>>(const []);

  @override
  Future<bool> leaveSeat(String userId) async {
    left.add(userId);
    return true;
  }

  /// The controller's constructor wires callbacks onto its seat controller: anything else is accepted and ignored.
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// A room controller with no engine that records what is asked of it.
class _Ctl extends audio.UTDRoomController {
  _Ctl(this.name) : super(tokenProvider: (_) async => throw const audio.UTDTokenDeniedException());

  final String name;
  final _Seat seat = _Seat();
  int leaves = 0;

  @override
  audio.UTDSeatController get seatController => seat;

  @override
  Future<void> leave() async {
    leaves++;
  }
}

class _Runtime implements RoomRuntime {
  late final Completer<void> never = Completer<void>();
  final List<int> abandoned = [];

  @override
  Future<void> tearDownForExit(int roomId, {bool Function()? isCurrent}) => never.future;

  @override
  void abandonExit(int roomId) => abandoned.add(roomId);

  @override
  Future<void> waitForExitRoomComplete() async {}

  @override
  void completeExitRoom({bool success = true}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    RoomData.instance.utdController = null;
    RoomStateManager().stateNotifier.value = RoomStateType.none;
  });

  group('cleanupAudio ends the controller it is given, not the one there is by the time it runs', () {
    test('the old room\'s controller is left, the next room\'s is not', () async {
      final old = _Ctl('old');
      final next = _Ctl('next');
      RoomData.instance.utdController = next;

      await RoomCleanupHelper().cleanupAudio(controller: old);

      expect(old.leaves, 1, reason: 'the room being left');
      expect(next.leaves, 0, reason: 'the room entered since is not touched');
    });

    test('with none given it takes the current one (the room-switch path)', () async {
      final current = _Ctl('current');
      RoomData.instance.utdController = current;

      await RoomCleanupHelper().cleanupAudio();

      expect(current.leaves, 1);
    });
  });

  group('RoomRuntimeImpl.tearDownForExit', () {
    setUp(() {
      roomSessionListeners.clear();
      if (!di.isRegistered<RoomOverlayCubit>()) di.registerSingleton<RoomOverlayCubit>(RoomOverlayCubit());
    });
    tearDown(() async {
      roomSessionListeners.clear();
      await di.reset();
    });

    test('ends the audio of the room being left even when another controller is there by the time the audio step runs', () async {
      final old = _Ctl('old');
      final next = _Ctl('next');
      RoomData.instance.utdController = old;
      // a feature's session end that takes its time: by the time it answers the next room has been entered
      roomSessionListeners.register(RoomSessionListener(id: 'slow', order: 1, endSession: () async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        RoomData.instance.utdController = next;
      }));

      await const RoomRuntimeImpl().tearDownForExit(4021);

      expect(old.leaves, 1, reason: 'the room being left');
      expect(next.leaves, 0, reason: 'the controller that is there now belongs to the next room');
    });

    test('an exit that was given up on stops before the audio step', () async {
      final old = _Ctl('old');
      RoomData.instance.utdController = old;
      var current = true;
      roomSessionListeners.register(RoomSessionListener(id: 'slow', order: 1, endSession: () async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        current = false;
      }));

      await const RoomRuntimeImpl().tearDownForExit(4021, isCurrent: () => current);

      expect(old.leaves, 0, reason: 'the exit was given up on during its first step: the audio step is not run by it');
    });
  });

  test('abandoning an exit leaves the seat and the audio session of the room\'s own controller', () async {
    final ctl = _Ctl('room');
    RoomData.instance.utdController = ctl;
    MyDataModel.fromJson({'id': 42});

    const RoomRuntimeImpl().abandonExit(4021);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(ctl.seat.left, ['42'], reason: 'the user\'s seat is let go of');
    expect(ctl.leaves, 1, reason: 'the audio session is ended');
  });

  group('the manager', () {
    late _Runtime runtime;
    RoomRuntime? previous;

    setUp(() {
      previous = RoomRuntime.instance;
      runtime = _Runtime();
      RoomRuntime.instance = runtime;
    });

    tearDown(() {
      RoomRuntime.instance = previous;
    });

    Future<BuildContext> context(WidgetTester tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }));
      return ctx;
    }

    testWidgets('a room entered while an exit hangs is left alone when that exit\'s time runs out', (tester) async {
      final ctx = await context(tester);
      RoomStateManager().onRoomEntered(4021, false);

      final exit = RoomStateManager().exitRoomBounded(ctx);
      await tester.pump(const Duration(seconds: 1));
      RoomStateManager().onRoomEntered(777, false); // the user is in another room already
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      await exit;

      expect(RoomStateManager().currentRoomId, 777, reason: 'the budget of the old exit ran out: it did not reset the new room');
      expect(RoomStateManager().currentState, RoomStateType.audioActive);
      expect(runtime.abandoned, isEmpty, reason: 'nothing of room 4021 is let go of by an exit that no longer owns anything');

      // the old leave answers at last: it frees its own lock and leaves the rest alone
      runtime.never.complete();
      await tester.pump(const Duration(seconds: 1));
      expect(RoomStateManager().currentRoomId, 777);
      expect(RoomStateManager().isOperationInProgress, isFalse, reason: 'the late exit freed the lock it held');
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('the floating window\'s exit: the callback runs after the budget when the leave hangs', (tester) async {
      final ctx = await context(tester);
      RoomStateManager().onRoomEntered(4021, false);
      var called = 0;

      final exit = RoomStateManager().exitRoomBounded(ctx, callback: () => called++);
      await tester.pump(const Duration(seconds: 1));
      expect(called, 0, reason: 'still inside the budget');
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      await exit;

      expect(called, 1);
      expect(runtime.abandoned, [4021]);
      expect(RoomStateManager().currentRoomId, isNull);
      await tester.pump(const Duration(seconds: 30));
    });
  });

  test('the floating window leaves through the bounded exit, with its callback', () {
    final source = File('lib/src/features/room/presentation/component/widgets/foreground_widget.dart').readAsStringSync().replaceAll('\r\n', '\n');
    expect(source.contains('di<RoomStateManager>().exitRoomBounded('), isTrue);
    expect(source.contains('di<RoomStateManager>().exitRoom('), isFalse, reason: 'the unbounded exit would hang with the leave');
  });
}
