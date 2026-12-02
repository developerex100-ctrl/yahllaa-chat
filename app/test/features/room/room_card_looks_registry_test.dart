import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/home_looks/chip_filters/components/glass_room_card.dart';
import 'package:general/src/features/room/home_looks/header_tabs/components/flat_room_card.dart';
import 'package:general/src/features/room/home_looks/mico/mico_room_card.dart';
import 'package:general/src/features/room/room_card_looks.dart';

// The rooms register the looks of `voice_rooms.card` under the exact text the server declares (Modules/VoiceRooms/feature.json); the
// pictures of each look are the goldens of room_card_old_clients_golden_test and the three home goldens, drawn through this registry.
void main() {
  const room = RoomEntity(id: 1, roomId: 'r-1', name: 'Room');
  const card = RoomsCard(roomEntity: room, rank: 2, isShowSVGA: true);

  setUp(() {
    Look.reset();
    lookRegistry.clear();
    registerRoomCardLooks();
  });
  tearDown(() {
    Look.reset();
    lookRegistry.clear();
  });

  Widget? cardOf(String? look) {
    Look.apply({if (look != null) 'voice_rooms.card': look});
    return Look.of<RoomCardLook>('voice_rooms.card')?.call(card);
  }

  test('the point and the ids are the text the server declares', () {
    expect(roomsCardPoint, 'voice_rooms.card');
    expect([roomsCardFlat, roomsCardGlass, roomsCardMico, roomsCardSnapy], ['flat', 'glass', 'mico', 'snapy']);
  });

  test('flat draws the asri card and glass the zujaji card, with the room, rank and frame of the card they replace', () {
    expect(cardOf('flat'), isA<FlatRoomCard>().having((c) => c.roomEntity, 'room', room).having((c) => c.rank, 'rank', 2).having((c) => c.isShowSVGA, 'frame', isTrue));
    expect(cardOf('mico'), isA<MicoRoomCard>().having((c) => c.roomEntity, 'room', room).having((c) => c.rank, 'rank', 2).having((c) => c.isShowSVGA, 'frame', isTrue));
    expect(cardOf('glass'), isA<GlassRoomCard>().having((c) => c.roomEntity, 'room', room).having((c) => c.rank, 'rank', 2).having((c) => c.isShowSVGA, 'frame', isTrue));
  });

  test('classic, none and an unknown look answer nothing (the rooms draw their classic card); exactly these looks are registered', () {
    expect(cardOf('classic'), isNull);
    expect(cardOf(null), isNull);
    expect(cardOf('zz_unknown'), isNull);
    expect(lookRegistry.all.where((e) => e.point == 'voice_rooms.card').map((e) => e.look).toSet(), {'flat', 'glass', 'mico', 'snapy'});
  });
}
