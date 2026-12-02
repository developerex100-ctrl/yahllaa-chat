import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/presentation/room_minimizer.dart';

/// app#360-5b: whether a room screen (audio or live) is on the tree is counted by
/// the shared session; the minimizer answers from it.
void main() {
  late RoomSession s;
  setUp(() => s = RoomSession.forTest());

  test('no screen mounted until one registers, and one deregister ends it', () {
    expect(s.anyScreenMounted, isFalse);
    s.screenMounted();
    expect(s.anyScreenMounted, isTrue);
    s.screenUnmounted();
    expect(s.anyScreenMounted, isFalse);
  });

  test('two screens (a room switch) keep it mounted until both are gone', () {
    s.screenMounted();
    s.screenMounted();
    s.screenUnmounted();
    expect(s.anyScreenMounted, isTrue);
    s.screenUnmounted();
    expect(s.anyScreenMounted, isFalse);
  });

  test('an unmount without a mount never goes negative', () {
    s.screenUnmounted();
    s.screenUnmounted();
    s.screenMounted();
    expect(s.anyScreenMounted, isTrue, reason: 'a stray unmount must not owe one');
  });

  test('leaving the room does not forget a screen that is still on the tree',
      () {
    s.screenMounted();
    s.reset();
    expect(s.anyScreenMounted, isTrue);
  });

  test('the minimizer answers from the shared session', () {
    final shared = RoomSession.instance;
    expect(RoomMinimizer.anyRoomScreenMounted, isFalse);
    RoomMinimizer.screenMounted();
    expect(shared.anyScreenMounted, isTrue);
    expect(RoomMinimizer.anyRoomScreenMounted, isTrue);
    shared.screenUnmounted();
    expect(RoomMinimizer.anyRoomScreenMounted, isFalse);
  });
}
