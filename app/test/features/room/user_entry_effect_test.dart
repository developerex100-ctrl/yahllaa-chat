import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/user_entry_effect.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/engine/room_wire_routes.dart';
import 'package:general/src/features/room/engine/shared_wire_routes.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';

/// app#339 card C: the room plays a user's entrance through the core port, not
/// through the gift controller, so a room without gifts just plays nothing.
RoomWireRouteHandler _shared(String userModelId) => sharedRoomWireRoutes
    .firstWhere((r) => r.id == 'room_core.user')
    .create(RoomWireContext(
      roomId: '5',
      userModelId: userModelId,
      isHost: false,
      tickerProvider: const TestVSync(),
    ));

void main() {
  tearDown(() {
    UserEntryEffect.clear();
    const MyDataModel().clearInstance();
  });

  CategorizedMessage entro(String userId) => CategorizedMessage(
        messageType: 'userEntro',
        payload: {
          'messageContent': {'userId': userId, 'userName': 'n'},
        },
      );

  test('nothing registered: an entrance plays nothing and does not throw', () {
    expect(() => UserEntryEffect.play({'messageContent': {}}), returnsNormally);
    expect(
      () => _shared('1').handle(entro('2'), null),
      returnsNormally,
    );
  });

  test("another user's entrance reaches the registered effect as it came", () {
    final played = <Map<String, dynamic>>[];
    UserEntryEffect.provide(played.add);
    final msg = entro('2');

    _shared('1').handle(msg, null);

    expect(played, [msg.payload]);
  });

  test('the own entrance is not played a second time from the broadcast', () {
    final played = <Map<String, dynamic>>[];
    UserEntryEffect.provide(played.add);

    _shared('2').handle(entro('2'), null);

    expect(played, isEmpty);
  });

  test('registering again replaces the effect', () {
    var first = 0, second = 0;
    UserEntryEffect.provide((_) => first++);
    UserEntryEffect.provide((_) => second++);
    UserEntryEffect.play({});
    expect([first, second], [0, 1]);
  });

  test('the room files no longer reach the gift controller for an entrance', () {
    final rc = File('lib/src/features/room/presentation/room_controller.dart')
        .readAsStringSync();
    expect(rc.contains('GiftController()'), isFalse);
    expect(rc.contains('UserEntryEffect.play('), isTrue);
    final um = File(
            'lib/src/features/room/presentation/rtm_handler/handlers/user_message_handler.dart')
        .readAsStringSync();
    expect(um.contains('GiftController'), isFalse);
  });

  group('the own entrance', () {
    final entro = {'userId': '2', 'userName': 'n', 'entroImg': 'x'};

    test('is played with exactly the entrance payload when effects allow it',
        () {
      MyDataModel.fromJson({
        'id': 2,
        'change_room_effect': {'show_entrance': true},
      });
      final played = <Map<String, dynamic>>[];
      UserEntryEffect.provide(played.add);

      playOwnEntranceEffect(entro);

      expect(played, [
        {'messageContent': entro}
      ]);
    });

    test('is not played when the user turned entrance effects off', () {
      MyDataModel.fromJson({
        'id': 2,
        'change_room_effect': {'show_entrance': false},
      });
      final played = <Map<String, dynamic>>[];
      UserEntryEffect.provide(played.add);

      playOwnEntranceEffect(entro);

      expect(played, isEmpty);
    });

    test('onEnterRoomSuccess hands the entrance it just sent to that player',
        () {
      final src = File('lib/src/features/room/presentation/room_controller.dart')
          .readAsStringSync()
          .replaceAll('\r\n', '\n');
      expect(
        src.contains(
            'sendRoomData(data: entroData);\n\n      // The owner\'s own entrance already played when the screen came up.\n      if (!OwnerJoinLocal.takePlayed()) playOwnEntranceEffect(entroData);'),
        isTrue,
      );
    });
  });
}
