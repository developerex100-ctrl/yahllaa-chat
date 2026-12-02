import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/presentation/component/messages/room_chat_line_place.dart';
import 'package:general/src/features/room/presentation/component/messages/tabbed_messages_view.dart';

/// A feature draws a chat line in the room by registering in the text-keyed place
/// 'room.chat_line'; the room reads the place and names no feature.
void main() {
  void fill() => Places.register(
        roomChatLinePlace,
        PlaceEntry(
          id: 'probe.box',
          feature: 'probe',
          data: {
            'inGiftsTab': true,
            'builder': (BuildContext c, Map<String, dynamic> data, double size) =>
                Text('${data['who']}:$size', textDirection: TextDirection.ltr),
          },
        ),
      );

  testWidgets('a line filled in the place is drawn for its message type',
      (tester) async {
    fill();
    late BuildContext ctx;
    await tester.pumpWidget(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }));
    final w = anyChatLineFor(
        ctx, RoomMessage(type: 'probe.box', data: {'who': 'sara'}), 14);
    expect(w, isA<Text>());
    expect((w! as Text).data, 'sara:14.0');
    expect(
        anyChatLineFor(ctx, RoomMessage(type: 'other', data: const {}), 14),
        isNull);
  });

  test('its type is a gifts-tab type, so the tab filter files it there', () {
    fill();
    expect(allGiftChatLineIds(), contains('probe.box'));
    expect(placeGiftChatLineIds(), {'probe.box'});
  });
}
