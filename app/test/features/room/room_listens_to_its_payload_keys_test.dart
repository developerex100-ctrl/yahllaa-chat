import 'dart:io';
import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/payload_keys.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/room/room_module.dart';
import 'package:general/src/features/room_boom/room_boom_config.dart';
import 'package:general/src/features/room_boom/room_boom_module.dart';
import 'package:get_it/get_it.dart';

/// The base no longer knows `audio_room_enabled` or `room_boom`: their owners register for the keys and the
/// room says through the `room.audio` place whether the voice rooms are on.
void main() {
  // RoomModule installs the PiP method-channel handler, which needs the binding (the app has it from runApp).
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('feat_hive').path));

  setUp(() {
    PayloadKeys.clear();
    Places.clear();
    RoomConfig.audioRoomsEnabled = false;
    RoomBoomConfig.enabled = false;
  });
  tearDown(() {
    PayloadKeys.clear();
    Places.clear();
  });

  test('the room module registers for its key and fills room.audio', () {
    expect(PlaceActions.isOn('room.audio'), isFalse, reason: 'nobody in the place');
    RoomModule().registerDependencies(GetIt.asNewInstance());
    expect(PayloadKeys.isListened('audio_room_enabled'), isTrue);

    PayloadKeys.deliver({
      'audio_room_enabled': {'enable': true},
    });
    expect(PlaceActions.isOn('room.audio'), isTrue);
    PayloadKeys.deliver({});
    expect(PlaceActions.isOn('room.audio'), isFalse, reason: 'a server without the rooms: off');
  });

  test('the room boom module registers for its key', () {
    RoomBoomModule().registerDependencies(GetIt.asNewInstance());
    expect(PayloadKeys.isListened('room_boom'), isTrue);
    PayloadKeys.deliver({
      'room_boom': {'enabled': true, 'cache_assets': true},
    });
    expect([RoomBoomConfig.enabled, RoomBoomConfig.assetsStale], [true, true]);
  });
}
