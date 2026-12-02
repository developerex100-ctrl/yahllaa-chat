import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';

/// A FAILED EXIT MUST NOT LEAVE THE ROOM "PERMANENTLY EXITING".
///
/// `RoomData.isExitingRoom` is not a plain boolean anyone can forget to reset —
/// it is derived from `_exitRoomCompleter`: true while a completer exists and
/// has not completed. `RoomCleanupHelper.preCleanup()` opens it
/// (`startExitRoom`) and `RoomStateManager` closes it (`completeExitRoom`) at
/// the end of the exit / room-switch sequence.
///
/// Both close calls used to sit on the HAPPY PATH ONLY. Anything that threw in
/// between — a controller teardown, a critical-cleanup step — jumped to the
/// catch block, which released the operation lock and returned, leaving the
/// completer open. From that moment `isExitingRoom` reported true with no room
/// being exited.
///
/// Who reads it:
///   * `LuckyGiftService.endAllLuckyGift` suppresses the "end lucky gift"
///     broadcast while it is true,
///   * `LuckyGiftAnaimationManagerBloc` drops animation events,
///   * `gift_message_handler` drops inbound gift messages,
///   * `_waitForOperationComplete` AWAITS it, with a 10 second timeout, at the
///     top of every single room entry.
///
/// That last one is why the leak is not permanent — the next entry's timeout
/// nulls the completer — and it is also why it hurts: the user taps a room and
/// stares at a loading toast for ten seconds with nothing else happening.
///
/// Locked here: the completer's own contract, including that closing it is
/// idempotent and safe when no exit was ever started, which is what lets the
/// catch blocks call it unconditionally.
void main() {
  final room = RoomData.instance;

  tearDown(() {
    // Leave the singleton closed for whatever test runs next.
    room.completeExitRoom();
  });

  test('no exit in flight means not exiting', () {
    room.completeExitRoom();
    expect(room.isExitingRoom, isFalse);
  });

  test('starting an exit raises the flag', () {
    room.startExitRoom();
    expect(room.isExitingRoom, isTrue);
  });

  test('completing an exit lowers it again', () {
    room.startExitRoom();
    room.completeExitRoom();
    expect(room.isExitingRoom, isFalse);
  });

  test('a FAILED exit lowers it too — this is the leak that was fixed', () {
    room.startExitRoom();
    // What the catch block now does.
    room.completeExitRoom(success: false);
    expect(
      room.isExitingRoom,
      isFalse,
      reason: 'a throw mid-exit must not leave the app believing it is still '
          'leaving a room: gift end-broadcasts stay suppressed and the next '
          'room entry stalls on the 10s wait',
    );
  });

  test('completing twice is harmless', () {
    room.startExitRoom();
    room.completeExitRoom();
    room.completeExitRoom(success: false);
    expect(room.isExitingRoom, isFalse);
  });

  test('completing with no exit started is harmless', () {
    room.completeExitRoom();
    expect(() => room.completeExitRoom(success: false), returnsNormally);
    expect(room.isExitingRoom, isFalse);
  });

  test('waiting returns immediately once the exit is closed', () async {
    room.startExitRoom();
    room.completeExitRoom();
    await room.waitForExitRoomComplete().timeout(
          const Duration(seconds: 1),
        );
    expect(room.isExitingRoom, isFalse);
  });
}
