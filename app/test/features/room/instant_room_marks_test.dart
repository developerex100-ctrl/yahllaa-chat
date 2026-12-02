// The room stamps the join timeline from its own places: the seats with a person on them, and the first chat line shown.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:general/src/core/index.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/join_timeline.dart';
import 'package:general/src/components/utd_stream/system_lines.dart';
import 'package:general/src/features/room/presentation/component/messages/messages_view.dart';
import 'package:general/src/features/room/presentation/engine_state/room_engine_overlay.dart';
import 'package:general/src/features/room/presentation/engine_state/room_engine_state.dart';
import 'package:general/src/features/room/presentation/engine_state/room_offline_bottom_bar.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

void main() {
  final lines = <String>[];
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('instant_room_marks_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    JoinTimeline.resetForTest();
    JoinTimeline.debugMode = true;
    lines.clear();
    JoinTimeline.sink = lines.add;
    JoinTimeline.start('77');
  });

  tearDown(JoinTimeline.resetForTest);

  test('seatsPeople is stamped by a seat with a person, not by empty seats', () {
    JoinTimeline.seatsFilled(<String?>[null, '', null]);
    JoinTimeline.mark(JoinStage.firstAudio);
    expect(lines.single.contains('seatsPeople'), isFalse);

    lines.clear();
    JoinTimeline.start('78');
    JoinTimeline.seatsFilled(<String?>[null, '12']);
    JoinTimeline.mark(JoinStage.firstAudio);
    expect(lines.single, contains('seatsPeople'));
  });

  testWidgets('the first chat line shown stamps comments', (tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 900),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: MessagesView(message: null))),
    ));
    JoinTimeline.mark(JoinStage.firstAudio);
    expect(lines.single, contains('comments'));
  });

  testWidgets('a system line (a join, a notice) is not the first comment', (tester) async {
    final system = SystemLines.mark(UTDChatMessage(
      senderUserId: '0',
      senderName: '',
      text: 'joined',
      timestamp: DateTime(2026),
      messageID: 's1',
    ));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 900),
      builder: (_, __) => MaterialApp(home: Scaffold(body: MessagesView(message: system))),
    ));
    JoinTimeline.mark(JoinStage.firstAudio);
    expect(lines.single, isNot(contains('comments')));
  });

  for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
    testWidgets('the instant layer fits 360 wide with no overflow ($dir)', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = RoomEngineState()..startConnecting();
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, __) => MaterialApp(
          home: Directionality(
            textDirection: dir,
            child: Scaffold(
              body: Stack(children: [
                RoomEngineOverlay(
                  state: state,
                  mode: const UTDRoomMode(id: '3', seatCount: 9, rows: [
                    [0],
                    [1, 2, 3, 4],
                    [5, 6, 7, 8],
                  ]),
                  topOffset: () => 96,
                  onRetry: () {},
                  bottomBar: const RoomOfflineBottomBar(),
                ),
              ]),
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('room_engine_instant')), findsOneWidget);
      state.dispose();
    });
  }
}
