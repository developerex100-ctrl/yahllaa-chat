// The result of a lucky gift is told by the SERVER to the people in the room (lucky_gift_result). The room only shows what the gifts decide: it
// is one more wire type of the room, it is handed to the lucky gift's frames, and the lucky gift is asked first (`admit`: the type, whether
// the server published it, the frame) whether to take it, because the server can tell the apps not to listen to a member who publishes the
// same result. The room decides nothing about the numbers. Through the real processor and the room's real lucky wire handlers.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/room/room_scene.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RoomMessageProcessor processor;
  late List<Map<String, dynamic>> got;
  late List<List<Object?>> asked;
  late bool admitAnswer;

  void fillTheLuckyGift({bool withAdmit = true}) {
    Places.register(
      'lucky_gift.session',
      PlaceEntry(id: 'lucky', data: {
        'frames': <String, void Function(Map<String, dynamic>)>{
          'lucky_gift_result': (data) => got.add(data),
        },
        if (withAdmit)
          'admit': (String type, bool fromServer, Map<String, dynamic> data) {
            asked.add([type, fromServer, data['win_id']]);
            return admitAnswer;
          },
      }),
    );
  }

  setUp(() {
    got = [];
    asked = [];
    admitAnswer = true;
    roomWireHandlers.clear();
    Places.clear();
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

  Future<void> send({required String? as}) async {
    processor.onDataMessage({
      'messageContent': {'message': 'lucky_gift_result', 'senderId': '9', 'win_id': 'lr_1', 'winCoins': 120},
    }, senderIdentity: as);
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  test('lucky_gift_result is a wire type of the room', () {
    expect(luckyWireTypes, contains('lucky_gift_result'));
    expect(roomLuckyWireHandlers.map((e) => e.id), contains('lucky_gift_result'));
  });

  test('a result the server published reaches the lucky gift, which was asked first and told it came from the server', () async {
    fillTheLuckyGift();

    await send(as: null);

    expect(asked, [
      ['lucky_gift_result', true, 'lr_1'],
    ]);
    expect(got.map((d) => d['winCoins']), [120]);
  });

  test('a result a member published is asked about as a member frame, and is taken only if the lucky gift says so', () async {
    fillTheLuckyGift();

    admitAnswer = false;
    await send(as: '9');
    expect(asked, [
      ['lucky_gift_result', false, 'lr_1'],
    ]);
    expect(got, isEmpty, reason: 'the lucky gift refused it (the server told the apps not to take a member\'s result)');

    admitAnswer = true;
    await send(as: '9');
    expect(got.length, 1);
  });

  test('an older lucky gift that has no admit key still gets the frame (nothing to ask)', () async {
    fillTheLuckyGift(withAdmit: false);

    await send(as: null);

    expect(got.length, 1);
  });
}
