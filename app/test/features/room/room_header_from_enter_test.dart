// The room's header (name, id, owner picture) is drawn from the enter-room record, and is redrawn when that record lands after the header was built
// from the empty stub of the rooms list (Tego, 11-20: an empty header after the enter-room answered 200). Nothing of it waits for the chat's sync.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/room/presentation/component/room_header/room_header.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('room_header').path));

  setUp(() {
    MyDataModel.fromJson({'id': 42});
    RoomSession.instance.reset();
    di.registerSingleton<RoomStateManager>(RoomStateManager());
  });

  tearDown(() async {
    await di.reset();
    RoomSession.instance.reset();
    MyDataModel.getInstance().clearInstance();
  });

  Future<void> pumpHeader(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: RoomHeader())),
    ));
    await tester.pump();
  }

  testWidgets('the enter-room record lands after the header was built from an empty stub: the header shows its name and id', (tester) async {
    RoomData.instance.room = EnterRoomModel(id: 40);
    await pumpHeader(tester);
    expect(find.byKey(const ValueKey('room_header_name')), findsOneWidget);
    expect(find.text('Dina room'), findsNothing);

    // the answer of enter-room (no chat, no sync involved)
    RoomData.instance.room = EnterRoomModel(id: 40, ownerId: 7, roomName: 'Dina room', uidOwnerRoom: '90210');
    await tester.pump();

    expect(find.text('Dina room'), findsOneWidget);
    expect(find.textContaining('90210'), findsOneWidget);
  });
}
