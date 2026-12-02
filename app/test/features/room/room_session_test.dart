import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';

/// app#360 card 2: the state the audio room and the live broadcast share is one
/// [RoomSession] in room_core. RoomData forwards to it (so the 149 callers keep
/// working) and live reads it directly, without importing the audio room.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => RoomSession.instance.reset());

  group('RoomSession alone', () {
    test('an enter-room answer with admins releases a waiter exactly once',
        () async {
      final s = RoomSession.forTest();
      final waiting = s.adminsWhenLoaded;
      s.room = EnterRoomModel(mode: '1'); // no admins: the pre-navigation stub
      var done = false;
      waiting.then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse, reason: 'the stub must not release the waiter');

      s.room = EnterRoomModel(admins: const ['7', '9']);
      expect(await waiting, ['7', '9']);
      expect(await s.adminsWhenLoaded, ['7', '9']);
    });

    test('reset releases a pending waiter as "no admins" and clears roles',
        () async {
      final s = RoomSession.forTest();
      final waiting = s.adminsWhenLoaded;
      s.adminsInRoom['3'] = '3';
      s.bumpRoleVersion();
      s.myCoins.value = '50';
      s.isRoomLocked.value = true;
      s.minimizeGiftFamous.value = true;
      s.markEnterRoomDispatchedAtTap();

      s.reset();

      expect(await waiting, isEmpty);
      expect(s.adminsInRoom, isEmpty);
      expect(s.roleVersion.value, 0);
      expect(s.myCoins.value, '');
      expect(s.isRoomLocked.value, isFalse);
      expect(s.minimizeGiftFamous.value, isFalse);
      expect(s.takeEnterRoomDispatchedAtTap(), isFalse);
    });

    test('the tap-dispatch flag is read once', () {
      final s = RoomSession.forTest();
      expect(s.takeEnterRoomDispatchedAtTap(), isFalse);
      s.markEnterRoomDispatchedAtTap();
      expect(s.takeEnterRoomDispatchedAtTap(), isTrue);
      expect(s.takeEnterRoomDispatchedAtTap(), isFalse);
    });

    test('the room is kept after reset, as the audio room always did', () {
      final s = RoomSession.forTest();
      s.room = EnterRoomModel(roomName: 'last');
      s.reset();
      expect(s.roomOrNull?.roomName, 'last');
    });

    test('exit tracking: in flight until completed, and the wait returns',
        () async {
      final s = RoomSession.forTest();
      expect(s.isExitingRoom, isFalse);
      s.startExitRoom();
      expect(s.isExitingRoom, isTrue);
      final waiting = s.waitForExitRoomComplete();
      s.completeExitRoom();
      await waiting;
      expect(s.isExitingRoom, isFalse);
    });

    test('after reset a new waiter waits for the NEXT room, not the old answer',
        () async {
      final s = RoomSession.forTest();
      s.room = EnterRoomModel(mode: '1'); // stub: no admins
      final first = s.adminsWhenLoaded;
      s.reset();
      expect(await first, isEmpty);

      final second = s.adminsWhenLoaded;
      var done = false;
      second.then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse,
          reason: 'a completer left over from the old room would answer now');
      s.room = EnterRoomModel(admins: const ['4']);
      expect(await second, ['4']);
    });

    test('roleVersion ticks on every bump', () {
      final s = RoomSession.forTest();
      var ticks = 0;
      s.roleVersion.addListener(() => ticks++);
      s.bumpRoleVersion();
      s.bumpRoleVersion();
      expect(ticks, 2);
    });
  });

  group('RoomData is a window onto the one session', () {
    test('roles, coins, lock, users and room are the session\'s own', () {
      final d = RoomData.instance;
      final s = RoomSession.instance;
      expect(identical(d.adminsInRoom, s.adminsInRoom), isTrue);
      expect(identical(d.roleVersion, s.roleVersion), isTrue);
      expect(identical(d.myCoins, s.myCoins), isTrue);
      expect(identical(d.isRoomLocked, s.isRoomLocked), isTrue);
      expect(identical(d.minimizeGiftFamous, s.minimizeGiftFamous), isTrue);
      expect(identical(d.users, s.users), isTrue);

      d.room = EnterRoomModel(roomName: 'x');
      expect(s.room.roomName, 'x');
    });

    test('a write through RoomData is seen by the session and vice versa', () {
      RoomData.instance.adminsInRoom['5'] = '5';
      expect(RoomSession.instance.adminsInRoom.containsKey('5'), isTrue);
      RoomSession.instance.myCoins.value = '12';
      expect(RoomData.instance.myCoins.value, '12');
    });

    test('exit tracking and the tap flag go through RoomData to the session',
        () async {
      final d = RoomData.instance;
      final s = RoomSession.instance;
      expect(d.isExitingRoom, isFalse);
      d.startExitRoom();
      expect(d.isExitingRoom, isTrue);
      expect(s.isExitingRoom, isTrue);
      final waiting = d.waitForExitRoomComplete();
      d.completeExitRoom();
      expect(d.isExitingRoom, isFalse,
          reason: 'completing must end the exit at once, not after the timeout');
      await waiting;
      expect(s.isExitingRoom, isFalse);

      d.markEnterRoomDispatchedAtTap();
      expect(d.takeEnterRoomDispatchedAtTap(), isTrue);
      expect(d.takeEnterRoomDispatchedAtTap(), isFalse);
      expect(s.takeEnterRoomDispatchedAtTap(), isFalse);
      s.markEnterRoomDispatchedAtTap();
      expect(d.takeEnterRoomDispatchedAtTap(), isTrue);
    });

    test('waitForExitRoomComplete through RoomData waits for the session exit',
        () async {
      final d = RoomData.instance;
      RoomSession.instance.startExitRoom();
      var released = false;
      final waiting = d.waitForExitRoomComplete().then((_) => released = true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(released, isFalse, reason: 'must not return while the exit runs');
      RoomSession.instance.completeExitRoom();
      await waiting;
      expect(released, isTrue);
    });

    test('room_module hands the admins bloc the right owner and room ids', () {
      final src = File('lib/src/features/room/room_module.dart')
          .readAsStringSync();
      expect(
        src.contains('adminsRoom(ownerId: ownerId, roomId: roomId)'),
        isTrue,
      );
    });

    test('adminsWhenLoaded through RoomData resolves with the room admins',
        () async {
      final d = RoomData.instance;
      final waiting = d.adminsWhenLoaded;
      d.room = EnterRoomModel(admins: const ['8']);
      expect(await waiting, ['8']);
      expect(await RoomSession.instance.adminsWhenLoaded, ['8']);
    });

    test('RoomData.reset hands the per-room clean-up to the session', () {
      // RoomData.reset also tears down the engine controller, which needs the
      // whole container, so this one is read from the source.
      final src = File('lib/src/features/room/presentation/room_controller.dart')
          .readAsStringSync();
      final reset = src.substring(src.indexOf('void reset()'));
      expect(reset.contains('_session.reset();'), isTrue);
    });
  });

  test('live reads the shared room state from room_core, not RoomData', () {
    final offenders = <String>[];
    for (final f in Directory('lib/src/features/live')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      // live_room_data still reaches UsersCache/getUsersByIds in
      // room_controller.dart; those move with card 3.
      final stillImportsController = !f.path.endsWith('live_room_data.dart') &&
          src.contains('presentation/room_controller.dart');
      if (RegExp(r'(?<![A-Za-z])RoomData\.instance').hasMatch(src) ||
          stillImportsController) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty,
        reason: 'live files must go through RoomSession');
  });
}
