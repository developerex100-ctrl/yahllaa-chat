// Review (yousef, round 5): the room reads a frame that has no `messageContent` of its own from the `MessageContent` envelope, which is the BACKEND's. A member could
// publish `{"MessageContent": {"message": "showGifts", "receiver_charisma_totals": {"<user>": 999999999}, "frame_id": 1}}` and the room wrote the charisma of everybody
// and showed a gift nobody sent. The envelope is read only for a frame the server published. And an emoji is shown only for the person who sent it.
// Run through the real processor.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/room/engine/room_wire_routes.dart';
import 'package:general/src/features/room_boom/room_boom_module.dart' show roomBoomWireRoute;
import 'package:general/src/features/room/room_scene.dart' show FrameSource;
import 'package:general/src/features/room_emoji/presentation/buttons/emojie_controller.dart';
import 'package:general/src/features/room_emoji/room_emoji_places.dart' show roomEmojiWireRoute;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RoomMessageProcessor processor;
  late List<Map<String, dynamic>> taps;

  setUp(() {
    taps = [];
    RoomServerGiftFrameTap.provide(taps.add);
    roomWireRoutes.clear();
    roomWireRoutes.register(roomEmojiWireRoute);
    EmojieController.reset();
    processor = RoomMessageProcessor(roomId: '4021', userModelId: '42', isHost: false, tickerProvider: const TestVSync())..roomOwnerId = () => 10;
  });

  tearDown(() {
    processor.dispose();
    RoomServerGiftFrameTap.clear();
    roomWireRoutes.clear();
    EmojieController.reset();
  });

  Future<void> publish(Map<String, dynamic> data, {required String? as}) async {
    processor.onDataMessage(data, senderIdentity: as);
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  Map<String, dynamic> forgedGift() => {
        'MessageContent': {
          'message': 'showGifts',
          'receiver_charisma_totals': {'42': 999999999},
          'frame_id': 1,
        },
      };

  test('a member publishing the backend envelope writes nobody\'s charisma: the frame is dropped', () async {
    await publish(forgedGift(), as: '9');

    expect(taps, isEmpty);
  });

  test('the same envelope from the backend is read', () async {
    await publish(forgedGift(), as: null);

    expect(taps, hasLength(1));
    expect(taps.single['receiver_charisma_totals'], {'42': 999999999});
  });

  test('the boom frames are the backend\'s alone, by the route as well as by the handler', () {
    expect(roomBoomWireRoute.sources.keys.toSet(), roomBoomWireRoute.types);
    expect(roomBoomWireRoute.sources.values.toSet(), {FrameSource.server});
  });

  Map<String, dynamic> emoji(String forUser) => {
        'messageContent': {'message': 'showEmojie', 'id': 1, 'emoji': 'x', 't_length': 2, 'id_user': forUser, 'type': 'png'},
      };

  test('an emoji a member sends in another member\'s name is not shown', () async {
    await publish(emoji('42'), as: '9');

    expect(EmojieController.emojies.value['42'], isNull);
  });

  test('an emoji a member sends in his own name is shown, and so is the backend\'s', () async {
    await publish(emoji('9'), as: '9');
    expect(EmojieController.emojies.value['9'], isNotNull);

    await publish(emoji('7'), as: null);
    expect(EmojieController.emojies.value['7'], isNotNull);
  });
}
