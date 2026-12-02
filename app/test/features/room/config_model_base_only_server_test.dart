// A server without the rooms or the room boom does not send their keys
// (`audio_room_enabled`, `room_boom` are filled by those modules). The base
// reads the app-check answer of every server: a missing key of a feature is
// "off", never a crash that reads as "could not connect" on the splash.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/payload_keys.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/room_boom/room_boom_config.dart';
import 'package:general/src/features/auth/data/model/config_model.dart';

Map<String, dynamic> baseOnlyAnswer() => {
      'is_auth': false,
      'is_force': false,
      'is_last_version': true,
      'cache_update': {
        'wabble': false,
        'bubbles': false,
        'profile_frames': false,
        'extras': false,
        'frames': false,
        'gifts': false,
        'emoji': false,
        'intro': false,
        'color_time': false,
        'background': false,
        'room_boom_videos': false,
      },
    };

void main() {
  setUp(() {
    PayloadKeys.clear();
    RoomConfig.listen();
    RoomBoomConfig.listen();
    RoomConfig.audioRoomsEnabled = true;
    ConstantsManager.defaultScreen = 'x';
    RoomBoomConfig.enabled = true;
    RoomBoomConfig.assetsStale = true;
  });
  tearDown(PayloadKeys.clear);

  test('an answer without the rooms and the room boom parses, with both off', () {
    final answer = baseOnlyAnswer();
    ConfigModel.fromJson(answer);

    expect(RoomConfig.audioRoomsEnabled, isFalse);
    expect(ConstantsManager.defaultScreen, '');
    expect(RoomBoomConfig.enabled, isFalse);
    expect(RoomBoomConfig.assetsStale, isFalse);
  });

  test('an answer without cache_update parses with nothing stale', () {
    final json = baseOnlyAnswer()..remove('cache_update');
    final config = ConfigModel.fromJson(json);

    expect(config.staleCaches, isEmpty);
    expect(config.isColorUpdated, isFalse);
  });

  test('the rooms answer still reads the switch and the default screen', () {
    final json = baseOnlyAnswer()
      ..['audio_room_enabled'] = {
        'enable': true,
        'metadata': {'default_screen': 'live'},
      }
      ..['room_boom'] = {'enabled': true, 'cache_assets': true};
    ConfigModel.fromJson(json);

    expect(RoomConfig.audioRoomsEnabled, isTrue);
    expect(ConstantsManager.defaultScreen, 'live');
    expect(RoomBoomConfig.enabled, isTrue);
    expect(RoomBoomConfig.assetsStale, isTrue);
  });

  test('with the rooms and the boom not installed nobody reads their keys', () {
    PayloadKeys.clear();
    final json = baseOnlyAnswer()
      ..['audio_room_enabled'] = {'enable': true}
      ..['room_boom'] = {'enabled': true};
    ConfigModel.fromJson(json);

    expect(RoomConfig.audioRoomsEnabled, isTrue, reason: 'untouched: no owner listens');
    expect(PayloadKeys.isListened('audio_room_enabled'), isFalse);
  });
}
