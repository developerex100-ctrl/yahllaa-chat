import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/messages/presentation/messages/view/chat_gift_transport.dart';

/// The one-to-one conversation as a gift destination: the conversation is the place, the other person the one receiver, and the payment
/// is the gifts' `gift.send_at` (the chat imports nothing of the gifts).
void main() {
  tearDown(Places.clear);

  const transport = ChatGiftTransport(roomId: '31', peerId: '5');

  test('a send asks gift.send_at for the chat place, the conversation id and the other person', () async {
    final seen = <Map<String, Object?>>[];
    Places.register(
      'gift.send_at',
      PlaceEntry(id: 'gift', data: {
        'send': (Map<String, Object?> args) async {
          seen.add(args);
          return <String, Object?>{'message': 'sent'};
        },
      }),
    );

    final answer = await transport.send({'giftId': '7', 'count': '2', 'isBag': true, 'idempotencyKey': 'tap-1'});

    expect(answer, {'message': 'sent'});
    expect(seen.single, {'place': 'chat', 'placeId': '31', 'giftId': '7', 'count': '2', 'toUid': '5', 'isBag': true, 'idempotencyKey': 'tap-1'});
  });

  test('without the gifts installed the send is a failure and nothing is asked', () async {
    final answer = await transport.send({'giftId': '7', 'count': '2', 'isBag': false});

    expect(answer['failure'], isA<NetworkExceptions>());
  });

  test('the values hand the gifts one fixed receiver, no lucky gifts and no server frame', () {
    final v = transport.values;

    expect([v['placeId'], v['ownerId'], v['hasFixedRecipient'], v['supportsLuckyGifts'], v['serverPublishesGiftFrame']], ['31', '5', true, false, false]);
    expect(v['customSend'], isNotNull);
    expect((v['luckyWinAnnounceThreshold']! as Function)(), isNull);
  });
}
