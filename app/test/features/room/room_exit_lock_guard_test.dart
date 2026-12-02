import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/animated_media/entro_signal.dart';
import 'package:general/src/features/room/presentation/manager/room_mode/room_mode_cubit.dart';
import 'package:general/src/features/room/presentation/room_runtime_impl.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_runtime.dart';
import 'package:general/src/features/room/room_state_manager.dart';

/// Two follow-ups of the exit review: an exit that answers late frees only the lock it still holds, and giving up on an exit really runs the room's
/// cleanup (the critical one and the deferred one), only for the room that is being left.
class _Runtime implements RoomRuntime {
  /// One completer per teardown, made when the teardown starts (inside the test's zone).
  final List<Completer<void>> teardowns = [];
  final List<int> abandoned = [];

  @override
  Future<void> tearDownForExit(int roomId, {bool Function()? isCurrent}) {
    final c = Completer<void>();
    teardowns.add(c);
    return c.future;
  }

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
    RoomStateManager().stateNotifier.value = RoomStateType.none;
  });

  group('the lock', () {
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

    testWidgets('an old exit answering late does not free the lock another operation took since', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }));
      final manager = RoomStateManager();

      // exit 1 hangs and is given up on at the end of its budget (its lock is freed, room 4021 let go of)
      manager.onRoomEntered(4021, false);
      final first = manager.exitRoomBounded(ctx);
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      await first;
      expect(runtime.abandoned, [4021]);
      expect(manager.isOperationInProgress, isFalse);

      // another room is entered and left: exit 2 takes a NEW lock and hangs inside its budget
      manager.onRoomEntered(888, false);
      final second = manager.exitRoomBounded(ctx);
      await tester.pump(const Duration(seconds: 1));
      expect(manager.isOperationInProgress, isTrue, reason: 'exit 2 holds the lock');

      // exit 1's teardown finally answers
      runtime.teardowns.first.complete();
      await tester.pump(const Duration(seconds: 1));

      expect(manager.isOperationInProgress, isTrue, reason: 'the old exit freed only its own lock, and it is not the lock that is held now');

      // exit 2 ends the normal way
      runtime.teardowns.last.complete();
      await second;
      expect(manager.isOperationInProgress, isFalse);
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('giving up on an exit lets go of the room only while that room is the one being left', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }));
      final manager = RoomStateManager();

      manager.onRoomEntered(4021, false);
      final exit = manager.exitRoomBounded(ctx);
      await tester.pump(const Duration(seconds: 1));
      manager.onRoomEntered(777, false); // another room is the current one by the end of the budget
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      await exit;
      expect(runtime.abandoned, isEmpty, reason: 'room 4021 is not the one being left any more');

      runtime.teardowns.first.complete();
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('an exit that queued behind another operation and was given up on does not tear down the room entered since', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }));
      final manager = RoomStateManager();

      manager.onRoomEntered(1, false);
      unawaited(manager.exitRoom(ctx)); // takes the lock and hangs in its teardown
      await tester.pump(const Duration(seconds: 1));
      expect(runtime.teardowns, hasLength(1));

      // a second exit of room 1 waits for that lock; its budget runs out while it is still queued
      final queued = manager.exitRoomBounded(ctx, limit: const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 2));
      await queued;

      manager.onRoomEntered(2, false);
      // the queued exit's wait for the lock ends (15s): it must find the room is not the one it was asked to leave
      await tester.pump(const Duration(seconds: 20));

      expect(manager.currentRoomId, 2, reason: 'room 2 was not left by an exit asked for room 1');
      expect(runtime.teardowns, hasLength(1), reason: 'no second teardown ran');
      await tester.pump(const Duration(seconds: 30));
    });
  });

  group('RoomRuntimeImpl.abandonExit runs the room cleanup', () {
    setUp(() {
      if (!di.isRegistered<RoomOverlayCubit>()) di.registerSingleton<RoomOverlayCubit>(RoomOverlayCubit());
    });

    tearDown(() async {
      EntroSignal.showEntro.value = null;
      await di.reset();
    });

    test('the critical cleanup (the room\'s data and admins) and the deferred one (the entrance) both run, and the exit is closed', () async {
      RoomData.instance.room = EnterRoomModel(id: 4021, roomName: 'old room');
      RoomData.instance.adminsInRoom['5'] = 'admin';
      EntroSignal.showEntro.value = {'name': 'a visitor'};
      RoomData.instance.startExitRoom();
      expect(RoomData.instance.isExitingRoom, isTrue);

      const RoomRuntimeImpl().abandonExit(4021);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(RoomData.instance.adminsInRoom, isEmpty, reason: 'critical cleanup');
      expect(RoomData.instance.room.roomName, isNot('old room'), reason: 'critical cleanup: the room record is reset');
      expect(EntroSignal.showEntro.value, isNull, reason: 'deferred cleanup: the entrance of the room left is cleared');
      expect(RoomData.instance.isExitingRoom, isFalse, reason: 'the exit in flight is closed');
    });
  });
}
