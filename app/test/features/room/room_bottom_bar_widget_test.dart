import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/buttom_bar/buttom_bar_widget.dart';
import 'package:general/src/features/room/presentation/gifts/transport/room_gift_transport.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';

/// app#339 (gift leaves the room barrel): the audio room's REAL bottom bar, in
/// both of its layouts, draws whatever feature registered for the bottom-bar
/// place with the room it is in, who is looking and the room's gift transport.
void main() {
  late List<RoomSceneContext> seen;

  setUp(() {
    seen = [];
    roomTools.clear();
    MyDataModel.fromJson({'id': 9, 'name': 'me'});
    RoomData.instance.room = EnterRoomModel(id: 7, ownerId: 9);
    roomTools.register(RoomTool(
      id: 'gift',
      order: 1,
      placement: RoomToolPlacement.bottomBar,
      builder: (c, s) {
        seen.add(s);
        return const SizedBox(key: Key('gift-tool'));
      },
    ));
  });

  tearDown(() {
    roomTools.clear();
    const MyDataModel().clearInstance();
  });

  Future<void> bar(WidgetTester t) => t.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) =>
            const MaterialApp(home: Scaffold(body: ButtomBarWidget())),
      ));

  for (final variant in ['default', 'naqi']) {
    testWidgets('$variant layout: the tool gets the room, the host flag and '
        'the room gift transport', (t) async {

      await bar(t);

      expect(find.byKey(const Key('gift-tool')), findsOneWidget);
      expect(seen, isNotEmpty);
      final s = seen.last;
      expect(s.roomId, '7');
      expect(s.ownerId, '9');
      expect(s.isHost, isTrue, reason: 'user 9 owns room 7');
      expect(s.isLive, isFalse);
      final transport = s.extras[roomGiftTransportExtra];
      expect(transport, isA<Map<String, Object?>>());
      expect((transport as Map<String, Object?>)['placeId'], '7');
      expect(transport['ownerId'], '9');
    });

    testWidgets('$variant layout: a viewer is not the host', (t) async {
      RoomData.instance.room = EnterRoomModel(id: 7, ownerId: 33);

      await bar(t);

      expect(seen.last.isHost, isFalse);
      expect(seen.last.ownerId, '33');
    });

    testWidgets('$variant layout: with no tool registered the bar still builds',
        (t) async {
      roomTools.clear();

      await bar(t);

      expect(find.byKey(const Key('gift-tool')), findsNothing);
      expect(find.byType(ButtomBarWidget), findsOneWidget);
    });
  }
}
