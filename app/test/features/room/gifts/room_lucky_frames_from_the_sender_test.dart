// The lucky-gift animation and the win sound are sent by the CLIENT that sent the gift, not by the server (showLuckyGiftAnimation,
// endLuckyGiftforReciver, lucky_gift_winner, play_lucky_gift_winner_sound). A rule "only a server frame counts" would silence them in
// every room, and no rule at all lets a member play them in the name of another person. The room takes one from its sender (the identity it
// proved is the sender the frame names; a frame that names nobody is refused) or from the server, through the real processor and the room's real lucky wire handlers.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/room/room_scene.dart';

const _types = [
  'showLuckyGiftAnimation',
  'endLuckyGiftforReciver',
  'lucky_gift_winner',
  'play_lucky_gift_winner_sound',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RoomMessageProcessor processor;
  late List<String> got;

  setUp(() {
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
  });

  Future<void> send(String type, {required String? as, Object? names}) async {
    processor.onDataMessage({
      'messageContent': {'message': type, if (names != null) 'senderId': names},
    }, senderIdentity: as);
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  test('the animation published by the person it names reaches the lucky gift', () async {
    await send('showLuckyGiftAnimation', as: '9', names: '9');

    expect(got, ['showLuckyGiftAnimation']);
  });

  test('the animation a member published in the name of another person is refused', () async {
    await send('showLuckyGiftAnimation', as: '9', names: '15');

    expect(got, isEmpty);
  });

  test('a frame with no sender named is refused from a member, for every one of the four (omitting the id is not a way around)', () async {
    for (final type in _types) {
      await send(type, as: '9');
    }

    expect(got, isEmpty);
  });

  test('each of the four reaches the lucky gift from the person it names, and is refused in the name of another', () async {
    for (final type in _types) {
      await send(type, as: '9', names: '9');
    }
    expect(got.toSet(), _types.toSet());

    got.clear();
    for (final type in _types) {
      await send(type, as: '9', names: '15');
    }
    expect(got, isEmpty);
  });

  test('all four reach the lucky gift when the server published them', () async {
    for (final type in _types) {
      processor.onDataMessage({
        'messageContent': {'message': type},
      }, senderIdentity: null);
    }
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(got.toSet(), _types.toSet());
  });
}
