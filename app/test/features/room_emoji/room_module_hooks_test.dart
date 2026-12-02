import 'package:general/src/features/room_emoji/room_emoji_module.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_hooks.dart';
import 'package:general/src/core/base/payload_keys.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/room_module.dart';

void main() {
  tearDown(PayloadKeys.clear);

  test('EnterRoomModel hands its answer to PayloadKeys', () {
    final seen = <dynamic>[];
    PayloadKeys.listen('gift_combo', seen.add);
    try {
      EnterRoomModel.fromJson({'gift_combo': {'a': 1}});
    } catch (_) {
      // the rest of the answer is incomplete; the delivery happens first
    }
    expect(seen, [
      {'a': 1}
    ]);
  });

  test('the emoji addon of the room reacts to a language change', () {
    expect(RoomEmojiModule(), isA<LanguageAware>());
  });

  test('the room declares its inner places for itself', () {
    for (final p in [roomToolSlot, roomHeaderSlot]) {
      expect(p.parent, 'room');
    }
    expect(roomOverlaySlot.name, 'room.overlay');
    expect(roomRtmHandlerSlot.parent, 'room');
    expect(roomSessionSlot.parent, 'room');
  });
}
