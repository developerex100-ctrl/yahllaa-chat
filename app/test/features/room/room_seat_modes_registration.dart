import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room_cinema/room_cinema_entry.dart';
import 'package:general/src/features/room_mode_12/room_mode_12_entry.dart';
import 'package:general/src/features/room_mode_22/room_mode_22_entry.dart';
import 'package:general/src/features/room_mode_8/room_mode_8_entry.dart';
import 'package:general/src/features/room_mode_8/seat8_mode.dart';
import 'package:general/src/features/room_mode_cp/room_mode_cp_entry.dart';
import 'package:general/src/features/room_mode_date/room_mode_date_entry.dart';
import 'package:general/src/features/room_mode_party/room_mode_party_entry.dart';
import 'package:general/src/features/room_mode_star20/room_mode_star20_entry.dart';
import 'package:general/src/features/room_mode_star30/room_mode_star30_entry.dart';
import 'package:general/src/features/room_mode_star40/room_mode_star40_entry.dart';
import 'package:general/src/features/room/presentation/component/seat_config/star_seat_look.dart';

/// What the app's composition root does at start: every seat-mode addon adds its layout to the room's place.
/// Tests that build the room's mode list call it first (registering twice is a no-op).
void registerRoomSeatModes() {
  roomSeatModeSlot.register(roomMode12Entry);
  roomSeatModeSlot.register(roomCinemaEntry);
  roomSeatModeSlot.register(roomModePartyEntry);
  roomSeatModeSlot.register(roomMode8Entry);
  roomSeatModeSlot.register(roomModeDateEntry);
  roomSeatModeSlot.register(roomMode22Entry);
  roomSeatModeSlot.register(roomModeStar20Entry);
  roomSeatLooks[roomModeStar20Id] = const StarSeatLook(StarSeatGeometry.star20);
  roomSeatModeSlot.register(roomModeStar30Entry);
  roomSeatLooks[roomModeStar30Id] = const StarSeatLook(StarSeatGeometry.star30);
  roomSeatModeSlot.register(roomModeStar40Entry);
  roomSeatLooks[roomModeStar40Id] = const StarSeatLook(StarSeatGeometry.star40);
  roomSeatModeSlot.register(roomModeCpEntry);
  roomSeatCellFactors['8'] = 1 + MajlisGeometry.seatGap;
  roomSeatCellFactors['9'] = 1;
}
