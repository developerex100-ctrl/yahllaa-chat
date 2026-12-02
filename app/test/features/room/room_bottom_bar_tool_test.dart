import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/presentation/component/buttom_bar/room_bottom_bar_tool.dart';

/// app#339 (gift leaves the room barrel): the audio room's bottom bar no longer
/// names the gift button; whatever feature registered a `bottomBar` tool fills
/// the place, with the room and the transport its gifts travel through.
void main() {
  setUp(roomTools.clear);
  tearDown(roomTools.clear);

  Future<void> draw(WidgetTester t, Map<String, Object?> transport) => t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (c) => roomBottomBarTool(
              c,
              roomId: '7',
              ownerId: '9',
              isHost: true,
              transport: transport,
            ),
          ),
        ),
      );

  testWidgets('nothing registered: the place is empty', (t) async {
    await draw(t, <String, Object?>{'placeId': '7'});
    expect(find.byType(SizedBox), findsOneWidget);
    expect(find.byKey(const Key('tool')), findsNothing);
  });

  testWidgets('a bottomBar tool is drawn with the room and the transport',
      (t) async {
    RoomSceneContext? seen;
    roomTools.register(RoomTool(
      id: 'gift',
      order: 10,
      placement: RoomToolPlacement.bottomBar,
      builder: (c, scene) {
        seen = scene;
        return const SizedBox(key: Key('tool'));
      },
    ));
    final transport = <String, Object?>{'placeId': 'p', 'ownerId': 'o'};

    await draw(t, transport);

    expect(find.byKey(const Key('tool')), findsOneWidget);
    expect(seen?.roomId, '7');
    expect(seen?.ownerId, '9');
    expect(seen?.isHost, isTrue);
    expect(seen?.isLive, isFalse);
    expect(identical(seen?.extras[roomGiftTransportExtra], transport), isTrue);
  });

  testWidgets('tools of the other places are not drawn in the bottom bar',
      (t) async {
    for (final p in [
      RoomToolPlacement.bar,
      RoomToolPlacement.sheet,
      RoomToolPlacement.floating,
    ]) {
      roomTools.register(RoomTool(
        id: p.name,
        order: 1,
        placement: p,
        builder: (c, s) => SizedBox(key: Key(p.name)),
      ));
    }

    await draw(t, <String, Object?>{'placeId': '7'});

    for (final p in ['bar', 'sheet', 'floating']) {
      expect(find.byKey(Key(p)), findsNothing);
    }
  });

  test('the side columns filter by an explicit placement', () {
    const p =
        'lib/src/features/room/presentation/component/widgets/foreground_widget.dart';
    final src = File(p).readAsStringSync();
    expect(src.contains('RoomToolPlacement.bottomBar'), isFalse);
    expect(RegExp(r'placement == RoomToolPlacement\.(bar|floating)').hasMatch(src), isTrue);
  });
}
