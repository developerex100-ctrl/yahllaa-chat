// The frames the sending client builds (LuckyGiftFrames.outgoing, the builder of endLuckyGiftforReciver, lucky_gift_winner and
// play_lucky_gift_winner_sound) are handed to the room's REAL processor the way a published frame arrives: the publisher's own identity passes,
// another publisher's is refused.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_gift_frames.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/room/room_scene.dart';

const _types = ['endLuckyGiftforReciver', 'lucky_gift_winner', 'play_lucky_gift_winner_sound'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RoomMessageProcessor processor;
  late List<String> got;

  setUp(() {
    MyDataModel.fromJson({'id': 9});
    got = [];
    roomWireHandlers.clear();
    Places.clear();
    Places.register(
      'lucky_gift.session',
      PlaceEntry(id: 'lucky', data: {
        'frames': <String, void Function(Map<String, dynamic>)>{
          for (final t in _types) t: (data) => got.add('${data['message']}'),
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
    MyDataModel.getInstance().clearInstance();
  });

  Future<void> publish(String type, {required String publisher}) async {
    final frame = LuckyGiftFrames.outgoing(type, {if (type == 'lucky_gift_winner') 'winTimes': 60});
    processor.onDataMessage({'messageContent': frame['messageContent']}, senderIdentity: publisher);
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  test('each frame the client builds is honoured from its own publisher', () async {
    for (final t in _types) {
      await publish(t, publisher: '9');
    }
    expect(got.toSet(), _types.toSet());
  });

  test('the same frames published by somebody else are refused', () async {
    for (final t in _types) {
      await publish(t, publisher: '15');
    }
    expect(got, isEmpty);
  });
}
