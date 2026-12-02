import 'package:general/src/features/room_pk/room_pk_strings.dart';
import 'package:general/src/features/room_cinema/room_cinema_strings.dart';
import 'package:general/src/features/charizma/charizma_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/charizma/presentation/charisma_places.dart';
import 'package:general/src/features/charizma/presentation/charisma_visibility.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room_cinema/room_cinema_places.dart';
import 'package:general/src/features/room_pk/presentation/pk_functions.dart';
import 'package:general/src/features/room_pk/room_pk_places.dart';

/// The PK, the charisma and the cinema cannot run next to each other, and a room with a PK on or in the cinema cannot be kept
/// (minimized). The room does not name any of them: each add-on registers its activity, the room asks the place.
void main() {
  void reset() {
    PkController.isPK.value = false;
    PkController.showPK.value = false;
    CharismaVisibility.visible.value = false;
    RoomData.instance.room = EnterRoomModel(mode: '3');
  }

  setUp(() {
    roomActivitySlot.clear();
    reset();
  });
  tearDown(() {
    roomActivitySlot.clear();
    reset();
  });

  void installAll() {
    roomActivitySlot.register(roomPkActivity);
    roomActivitySlot.register(charismaActivity);
    roomActivitySlot.register(roomCinemaActivity);
  }

  test('with no add-on installed nothing is running and nothing blocks keeping the room', () {
    expect(runningRoomActivity(), isNull);
    expect(roomCantKeepMessage(), isNull);
  });

  test('a PK on is the running activity and tells the owner to close it first', () {
    installAll();
    expect(runningRoomActivity(), isNull);
    PkController.showPK.value = true;
    expect(runningRoomActivity()?.closeFirstMessage(), RoomPkStrings.closePkFirst.tr());
    expect(runningRoomActivity(exceptId: 'pk'), isNull, reason: 'a starter does not block itself');
  });

  test('the charisma round blocks the others, not itself', () {
    installAll();
    CharismaVisibility.visible.value = true;
    expect(runningRoomActivity()?.closeFirstMessage(), CharizmaStrings.closeCharisma.tr());
    expect(runningRoomActivity(exceptId: 'charisma'), isNull);
  });

  test('the cinema is running only in mode 5', () {
    installAll();
    RoomData.instance.room = EnterRoomModel(mode: '5');
    expect(runningRoomActivity()?.closeFirstMessage(), RoomCinemaStrings.closeCinemaMode.tr());
    RoomData.instance.room = EnterRoomModel(mode: '8');
    expect(runningRoomActivity(), isNull);
  });

  test('the room cannot be kept while the cinema or a started PK runs, but a shown PK panel alone does not block it', () {
    installAll();
    RoomData.instance.room = EnterRoomModel(mode: '5');
    expect(roomCantKeepMessage(), RoomCinemaStrings.youCantSaveRoomBecauseCinemaMode.tr());
    RoomData.instance.room = EnterRoomModel(mode: '3');
    expect(roomCantKeepMessage(), isNull);
    PkController.showPK.value = true;
    expect(roomCantKeepMessage(), isNull);
    PkController.isPK.value = true;
    expect(roomCantKeepMessage(), RoomPkStrings.cantSave.tr());
  });

  test('an add-on that is not installed leaves the others working', () {
    roomActivitySlot.register(roomCinemaActivity);
    PkController.isPK.value = true;
    CharismaVisibility.visible.value = true;
    expect(runningRoomActivity(), isNull, reason: 'the PK and the charisma are not registered: the room does not know them');
    expect(roomCantKeepMessage(), isNull);
  });
}
