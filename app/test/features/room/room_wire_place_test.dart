import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/core/base/places.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(Places.clear);

  test('the room hands a message to the filler of room.wire that claims its type',
      () async {
    final got = <PlaceMessage>[];
    Places.register(
      'room.wire',
      PlaceEntry(id: 'probe', data: {
        'types': const <String>{'probeMessage'},
        'handle': (PlaceMessage m, BuildContext? c) => got.add(m),
      }),
    );
    final processor = RoomMessageProcessor(
      roomId: '1',
      userModelId: '2',
      isHost: false,
      tickerProvider: const TestVSync(),
    )..roomOwnerId = () => 7;
    addTearDown(processor.dispose);
    processor.onDataMessage({
      'messageContent': {'message': 'probeMessage', 'x': 1},
    }, senderIdentity: '9');
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(got.map((m) => m.type), ['probeMessage']);
  });
}
