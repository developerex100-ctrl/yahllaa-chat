// `win.lucky.gift.event` is the big-win banner of the room, and only the server publishes it. Every member can publish data into the room, so
// a member could show any banner (`per: 99999999`) to everybody; the room refuses it unless the server published it, as the live broadcast does.
// The attack is Maryam's (mariam_room_attack_test), run through the real processor and the room's real lucky wire handlers.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/room/room_scene.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RoomMessageProcessor processor;
  late List<Object?> shown;

  setUp(() {
    shown = [];
    roomWireHandlers.clear();
    Places.clear();
    Places.register(
      'lucky_gift.session',
      PlaceEntry(id: 'lucky', data: {
        'frames': <String, void Function(Map<String, dynamic>)>{
          for (final t in luckyWireTypes) t: (d) => shown.add('$t:${d['per'] ?? d['winTimes']}'),
        },
      }),
    );
    for (final handler in roomLuckyWireHandlers) {
      Places.register('room.scene.wire', handler);
    }
    processor = RoomMessageProcessor(roomId: '4021', userModelId: '42', isHost: false, tickerProvider: const TestVSync())..roomOwnerId = () => 7;
  });

  tearDown(() {
    processor.dispose();
    roomWireHandlers.clear();
    Places.clear();
  });

  Future<void> publish(Map<String, dynamic> content, {required String? as}) async {
    processor.onDataMessage({'messageContent': content}, senderIdentity: as);
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  test('a banner event a member published (any amount) is not shown, even when it names the member', () async {
    await publish({'message': 'win.lucky.gift.event', 'per': 99999999, 'gNum': 5000, 'uid': 1, 'place_id': 4021}, as: '9');
    await publish({'message': 'win.lucky.gift.event', 'per': 99999999, 'senderId': '9'}, as: '9');

    expect(shown, isEmpty);
  });

  test('the banner event the server published is shown', () async {
    await publish({'message': 'win.lucky.gift.event', 'per': 12345, 'place_id': 4021}, as: null);

    expect(shown, ['win.lucky.gift.event:12345']);
  });

  test('the rule: the banner is the server\'s alone, the four client frames are the sender\'s', () {
    expect(luckyFramesOfTheServer, {'win.lucky.gift.event'});
    expect(luckyFrameIsTheSenders(type: 'win.lucky.gift.event', fromServer: false, proven: '9', frameSenderId: '9'), isFalse);
    expect(luckyFrameIsTheSenders(type: 'win.lucky.gift.event', fromServer: true, proven: null, frameSenderId: null), isTrue);
    expect(luckyFrameIsTheSenders(type: 'showLuckyGiftAnimation', fromServer: false, proven: '9', frameSenderId: '9'), isTrue);
    expect(luckyFrameIsTheSenders(type: 'showLuckyGiftAnimation', fromServer: false, proven: '9', frameSenderId: '15'), isFalse);
  });
}
