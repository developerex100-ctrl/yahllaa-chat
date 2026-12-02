import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/user_in_room_model.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/room_user_row.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/room_composer_ports_impl.dart';

/// app#360 card 4e: the audio room's answers to the message box's ports (the special message is the add-on's own now).
void main() {
  group('roomUserRow', () {
    testWidgets('draws the person of the scene as the audio room does',
        (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => roomUserRow(
                c,
                const RoomSceneContext(
                  roomId: '5',
                  ownerId: '6',
                  isHost: false,
                  extras: {
                    roomUserRowUserExtra: UserInRoomModel(id: 77, name: 'Mona'),
                  },
                ),
              ),
            ),
          ),
        ),
      ));

      expect(find.text('Mona'), findsOneWidget);
    });
  });
}
