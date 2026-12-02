import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/chats/common/share_wire.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/share/controller_share_room.dart';
import 'package:general/src/features/room/room_module.dart';
import 'package:get_it/get_it.dart';

class _Spy {
  final sent = <Map<String, Object?>>[];

  Future<Map<String, Object?>> call(Map<String, Object?> args) async {
    sent.add(args);
    return {'ok': false, 'message': 'no'};
  }
}

void main() {
  tearDown(() {
    Places.clear();
  });

  testWidgets('the room picks the audience from the selection', (tester) async {
    final spy = _Spy();
    Places.register('share.send', PlaceEntry(id: 'chats', data: {'call': spy.call}));
    late BuildContext ctx;
    await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        })));
    final room = EnterRoomModel(id: 7, roomName: 'r');
    final c = ShareRoomController();
    await c.shareRoomMessageLink([], false, ctx, room, 'k');
    await c.shareRoomMessageLink([1, 2], false, ctx, room, 'k');
    await c.shareRoomMessageLink([3], true, ctx, room, 'k');
    expect(spy.sent.map((r) => r['audience']), ['all', 'only', 'allExcept']);
    expect(spy.sent[1]['userIds'], [1, 2]);
    expect('${spy.sent.first['message']}', endsWith(':7:Room'));
  });

  test('without chats nothing is sent and nothing throws', () async {
    expect(Places.entries('share.send'), isEmpty);
  });

  test('the room module registers the opener for shared rooms', () {
    RoomModule().registerDependencies(GetIt.asNewInstance());
    RoomModule().registerDependencies(GetIt.asNewInstance());
    expect(Places.entry('chat.shared_item', 'Room'), isNotNull);
  });
}
