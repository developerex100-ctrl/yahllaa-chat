import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_panels.dart';
import 'package:general/src/features/room/room_scene.dart';

const _scene = RoomSceneContext(
  roomId: '1',
  ownerId: '2',
  isHost: false,
  extras: {
    roomPanelRoomExtra: 'the-room',
    roomPanelVisitorIdsExtra: ['5', '6'],
  },
);

/// app#360-5d: the visitors and ranking panels a room header opens are ports;
/// the live stream builds them, the audio room answers them.
void main() {
  tearDown(RoomPanels.clear);

  testWidgets('with nothing registered both panels are nothing', (t) async {
    late Widget v, r;
    await t.pumpWidget(Builder(builder: (c) {
      v = RoomPanels.visitors(c, _scene);
      r = RoomPanels.rank(c, _scene);
      return const SizedBox();
    }));
    expect(RoomPanels.visitorsAvailable, isFalse);
    expect(RoomPanels.rankAvailable, isFalse);
    expect(v, isA<SizedBox>());
    expect(r, isA<SizedBox>());
  });

  testWidgets('each panel gets the scene with the room and the visitor ids',
      (t) async {
    RoomSceneContext? v, r;
    RoomPanels.provideVisitors((c, s) {
      v = s;
      return const Text('visitors', textDirection: TextDirection.ltr);
    });
    RoomPanels.provideRank((c, s) {
      r = s;
      return const Text('rank', textDirection: TextDirection.ltr);
    });

    await t.pumpWidget(Builder(
      builder: (c) => Column(children: [
        RoomPanels.visitors(c, _scene),
        RoomPanels.rank(c, _scene),
      ]),
    ));

    expect(find.text('visitors'), findsOneWidget);
    expect(find.text('rank'), findsOneWidget);
    expect(v?.extras[roomPanelVisitorIdsExtra], ['5', '6']);
    expect(r?.extras[roomPanelRoomExtra], 'the-room');
  });

  testWidgets('one registered, the other still nothing; clear() removes both',
      (t) async {
    RoomPanels.provideRank(
        (c, s) => const Text('rank', textDirection: TextDirection.ltr));
    late Widget v;
    await t.pumpWidget(Builder(builder: (c) {
      v = RoomPanels.visitors(c, _scene);
      return RoomPanels.rank(c, _scene);
    }));
    expect(RoomPanels.rankAvailable, isTrue);
    expect(v, isA<SizedBox>());

    RoomPanels.clear();
    expect(RoomPanels.rankAvailable, isFalse);
  });

  test('the room module registers both panels with the shared extras', () {
    final src = File('lib/src/features/room/room_module.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    expect(src.contains('RoomPanels.provideVisitors('), isTrue);
    expect(src.contains('RoomPanels.provideRank('), isTrue);
    expect(src.contains('scene.extras[roomPanelRoomExtra]'), isTrue);
    expect(src.contains('scene.extras[roomPanelVisitorIdsExtra]'), isTrue);
  });
}
