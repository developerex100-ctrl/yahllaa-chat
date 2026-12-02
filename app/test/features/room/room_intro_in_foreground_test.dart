import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/room_header/room_intro_bubble.dart';
import 'package:general/src/features/room/presentation/component/widgets/foreground_widget.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/presentation/manager/clear_mode_manager/clear_mode_bloc.dart';

class _FakeEnter implements EnterRoomUC {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _FakeClear implements ClearModeUC {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// The REAL ForegroundWidget (not a stand-in) must draw the room intro bubble, hung above the header's RoomIntroAnchor.
/// If someone takes the bubble out of the foreground, the intro never shows in the room and this test goes red.
void main() {
  const intro = 'Welcome to my room, we play music every night.';
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_room_intro_fg');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
    final di = GetIt.I;
    if (!di.isRegistered<RoomHandlerBloc>()) di.registerSingleton<RoomHandlerBloc>(RoomHandlerBloc(enterRoomUC: _FakeEnter()));
    if (!di.isRegistered<ClearModeBloc>()) di.registerSingleton<ClearModeBloc>(ClearModeBloc(clearModeUC: _FakeClear()));
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  testWidgets('the foreground draws the room intro above the anchor, and drops it after ten seconds', (tester) async {
    final view = tester.view..devicePixelRatio = 1.0..physicalSize = const Size(390, 844);
    addTearDown(view.reset);
    RoomData.instance.room = EnterRoomModel(id: 9, roomName: 'r', roomDescription: intro);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Stack(children: [
              const Column(children: [SizedBox(height: 120), RoomIntroAnchor()]),
              const Positioned.fill(child: ForegroundWidget(isAudioRoom: true)),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text(intro), findsOneWidget, reason: 'the real foreground carries the intro bubble');
    expect(tester.getRect(find.text(intro)).bottom, lessThanOrEqualTo(120), reason: 'hung above the anchor (the room rank)');
    await tester.pump(const Duration(seconds: 11));
    expect(find.text(intro), findsNothing);
  });
}
