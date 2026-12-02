// The room's header is redrawn when the top bar look changes under it (the theme changed while the room is open): its capsule appears with a look and goes with the classic one. The header listens to Look.changes for this.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/presentation/component/room_header/room_header.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_stage_looks.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('room_header_look').path));

  setUp(() {
    MyDataModel.fromJson({'id': 42});
    RoomSession.instance.reset();
    di.registerSingleton<RoomStateManager>(RoomStateManager());
    registerThemePalettes();
    registerRoomStageLooks();
    AppThemeMode.setForTest(ThemeChoice.light);
  });

  tearDown(() async {
    await di.reset();
    RoomSession.instance.reset();
    MyDataModel.getInstance().clearInstance();
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
  });

  testWidgets('the top bar look changes while the header is on screen: the header is redrawn with it, and again with the classic one', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    RoomData.instance.room = EnterRoomModel(id: 40, ownerId: 7, roomName: 'Dina room', uidOwnerRoom: '90210');
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: RoomHeader())),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('room_top_capsule')), findsNothing, reason: 'no look: the header as the room always drew it');

    Look.apply({'themes.palette': 'nuo', roomsTopBarPoint: 'nuo'});
    await tester.pump();
    expect(find.byKey(const ValueKey('room_top_capsule')), findsOneWidget, reason: 'the look came while the header was open: it is redrawn with the capsule');

    Look.apply({'themes.palette': 'nuo', roomsTopBarPoint: 'classic'});
    await tester.pump();
    expect(find.byKey(const ValueKey('room_top_capsule')), findsNothing, reason: 'back to the classic look: the capsule goes');
  });
}
