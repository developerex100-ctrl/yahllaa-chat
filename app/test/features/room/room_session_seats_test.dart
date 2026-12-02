import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';

/// app#360-5: where the people sit on screen belongs to the shared session, so
/// the live stream reads the same maps the audio room draws into.
void main() {
  tearDown(RoomSession.instance.reset);

  test('the screen statics ARE the session maps', () {
    expect(identical(RoomScreenState.seatAvatarKeys,
        RoomSession.instance.seatAvatarKeys), isTrue);
    expect(identical(RoomScreenState.seatAvatarIds,
        RoomSession.instance.seatAvatarIds), isTrue);
  });

  test('a key written through either side is seen through the other', () {
    final k = GlobalKey();
    RoomScreenState.seatAvatarKeys['7'] = k;
    expect(RoomSession.instance.seatAvatarKeys['7'], same(k));

    RoomSession.instance.seatAvatarIds[2] = '9';
    expect(RoomScreenState.seatAvatarIds[2], '9');
  });

  test('leaving the room (reset) forgets who sat where', () {
    RoomSession.instance.seatAvatarKeys['7'] = GlobalKey();
    RoomSession.instance.seatAvatarIds[1] = '7';

    RoomSession.instance.reset();

    expect(RoomSession.instance.seatAvatarKeys, isEmpty);
    expect(RoomSession.instance.seatAvatarIds, isEmpty);
  });

  test('a test session has its own empty seats', () {
    RoomSession.instance.seatAvatarIds[1] = '7';
    expect(RoomSession.forTest().seatAvatarIds, isEmpty);
  });
}
