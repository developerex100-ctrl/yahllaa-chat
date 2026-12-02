// Review (yousef, round 6): `showGifts` (the gift animation) and `showBanner` (the expensive-gift banner) were registered as wire handlers with no source, so a member could publish
// {"messageContent": {"message": "showBanner", ...}} (lower case, the shape a client publishes) and every viewer saw a gift banner or animation nobody sent. Only the server
// publishes them: the room drops the frame of a member before the gifts' handler. Run through the real processor and the room's real gift wire handlers.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/room/room_scene.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RoomMessageProcessor processor;
  late List<String> shown;

  setUp(() {
    shown = [];
    roomWireHandlers.clear();
    Places.clear();
    Places.register(
      'gift.session',
      PlaceEntry(id: 'gift', data: {
        'frames': <String, void Function(Map<String, dynamic>)>{
          for (final t in giftWireTypes) t: (d) => shown.add('$t:${d['tag']}'),
        },
      }),
    );
    for (final handler in roomGiftWireHandlers) {
      Places.register('room.scene.wire', handler);
    }
    processor = RoomMessageProcessor(roomId: '4021', userModelId: '42', isHost: false, tickerProvider: const TestVSync())..roomOwnerId = () => 10;
  });

  tearDown(() {
    processor.dispose();
    roomWireHandlers.clear();
    Places.clear();
  });

  Future<void> publish(String type, {required String? as}) async {
    processor.onDataMessage({'messageContent': {'message': type, 'tag': 'x'}}, senderIdentity: as);
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  for (final type in ['showBanner', 'showGifts']) {
    test('a $type a member published is not shown, and the same frame from the server is', () async {
      await publish(type, as: '9');
      expect(shown, isEmpty, reason: 'a member cannot show a gift or a banner to everybody');

      await publish(type, as: null);
      expect(shown, ['$type:x']);
    });
  }

  test('the gifts register both types as the server\'s', () {
    expect(roomGiftWireHandlers.map((h) => h.data['source']).toSet(), {'server'});
    expect(roomGiftWireHandlers.map((h) => h.id).toSet(), {'showGifts', 'showBanner'});
  });
}
