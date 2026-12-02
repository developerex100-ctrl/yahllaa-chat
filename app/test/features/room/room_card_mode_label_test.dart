// A voice room's card pill names the room's MODE (owner order 11-16), not a blanket "Party" for every non-live room.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_rules.dart';
import 'package:general/src/features/room/room_panel.dart';
import 'package:general/src/features/room/room_mode_meta.dart';

import 'room_seat_modes_registration.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(registerRoomSeatModes);
  tearDown(() => RoomPanel.modeMeta = const {});

  const names = {'8': 'Arab Majlis', '2': '12 Seats', '7': '22 Seats', '9': 'CP', '6': 'Date', '1': '16 Seats', '3': '9 Seats', '5': 'Cinema', '': '9 Seats'};
  for (final e in names.entries) {
    test('a room of mode ${e.key} reads ${e.value}', () {
      expect(RoomCardRules.voiceRoomLabel(RoomEntity(mode: e.key, streamType: 'voice')), e.value);
    });
  }

  test('a mode the panel renamed reads the owner name', () {
    RoomPanel.modeMeta = {'8': RoomModeMeta(id: '8', name: 'Diwan')};
    expect(RoomCardRules.voiceRoomLabel(const RoomEntity(mode: '8')), 'Diwan');
  });

  test('the default layout (3) is 9 Seats', () {
    expect(RoomCardRules.voiceRoomLabel(const RoomEntity(mode: '3')), '9 Seats');
  });
}
