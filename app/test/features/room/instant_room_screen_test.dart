// The real RoomScreen with the kit as it is (no network): the card's layer is up before the token answers and goes after it, the seats and the
// first speaker stamp the join timeline, and a room that is already connected never draws the layer.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/components/utd_stream/join_timeline.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_bloc.dart';
import 'package:general/src/features/room/engine/stream_token_service.dart';
import 'package:general/src/features/room/engine/use_case/enter_room_uc.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:get_it/get_it.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

class _Repo extends Fake implements RoomCoreRepository {}

void main() {
  final di = GetIt.instance;
  late Directory tmp;
  final lines = <String>[];
  final instant = find.byKey(const ValueKey('room_engine_instant'));

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('instant_room_screen_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() async {
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerSingleton<RoomHandlerBloc>(RoomHandlerBloc(enterRoomUC: EnterRoomUC(_Repo())));
    EarlyStreamToken.resetForTest();
    JoinTimeline.resetForTest();
    JoinTimeline.debugMode = true;
    lines.clear();
    JoinTimeline.sink = lines.add;
    JoinTimeline.start('55');
    RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '3', admins: const <String>[]); // the enter-room answer is in: the kit (it asks the admin list before the token) does not wait the 5s of its bound
  });

  tearDown(() async {
    EarlyStreamToken.resetForTest();
    JoinTimeline.resetForTest();
    RoomData.instance.utdController = null;
    await di.reset();
  });

  /// Closes the screen and lets the kit's own timers run out.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
  }

  /// Builds the screen with the token held at [gate]; build errors of the parts of the room that need the whole app are not this test's.
  Future<void> pumpScreen(WidgetTester tester, Completer<StreamTokenResult> gate) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    EarlyStreamToken.start('55', () => gate.future);
    final previous = FlutterError.onError;
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = previous);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 740),
      builder: (_, __) => MaterialApp(
        home: RoomScreen(userModel: MyDataModel.getInstance(), roomId: '55', ownerId: '9', isHost: false, isLocked: true),
      ),
    ));
    await tester.pump();
  }

  void Function(List<SeatState>)? onSeats(WidgetTester tester) => tester.widget<UTDAudioRoom>(find.byType(UTDAudioRoom)).onSeatChanged;

  testWidgets('the card layer is up before the token answers and gone in the frame after it', (tester) async {
    final gate = Completer<StreamTokenResult>();
    await pumpScreen(tester, gate);
    try {
      expect(instant, findsOneWidget);

      gate.complete(const StreamTokenResult.failed());
      // the kit (4.0) does real async work (platform calls) before it asks the provider: real time as well as the test's clock
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
      await tester.pump();
      expect(instant, findsNothing);
    } finally {
      await close(tester);
    }
  });

  testWidgets('seats with a person stamp seatsPeople and take the layer away, even before the token answers', (tester) async {
    final gate = Completer<StreamTokenResult>();
    await pumpScreen(tester, gate);
    try {
      expect(instant, findsOneWidget);

      onSeats(tester)!([SeatState(index: 0, occupantUserId: '12')]);
      await tester.pump();
      expect(instant, findsNothing);
      JoinTimeline.mark(JoinStage.firstAudio);
      expect(lines.single, contains('seatsPeople'));
    } finally {
      await close(tester);
    }
  });

  testWidgets('seats with nobody on them take the layer away but do not stamp seatsPeople', (tester) async {
    final gate = Completer<StreamTokenResult>();
    await pumpScreen(tester, gate);
    try {

      onSeats(tester)!([SeatState(index: 0), SeatState(index: 1)]);
      await tester.pump();
      expect(instant, findsNothing);
      JoinTimeline.mark(JoinStage.firstAudio);
      expect(lines.single, isNot(contains('seatsPeople')));
    } finally {
      await close(tester);
    }
  });

  testWidgets('firstAudio is the first OTHER person heard once connected, never my own voice', (tester) async {
    final gate = Completer<StreamTokenResult>();
    await pumpScreen(tester, gate);
    try {
      final controller = RoomData.instance.utdController!;
      final me = MyDataModel.getInstance().id.toString();

      controller.connectionState.value = UTDConnectionState.connected;
      await tester.pump();
      controller.activeSpeakers.value = {me};
      await tester.pump(const Duration(seconds: 6));
      expect(lines.join(), isNot(contains('firstAudio')), reason: 'my own voice is not the audio of the room arriving');

      JoinTimeline.start('55');
      lines.clear();
      controller.activeSpeakers.value = {me, '31'};
      await tester.pump();
      expect(lines.join(), contains('firstAudio'));
    } finally {
      await close(tester);
    }
  });

  testWidgets('the screen stops listening to the speakers when it closes', (tester) async {
    final src = File('lib/src/features/room/presentation/room_screen.dart').readAsStringSync().replaceAll('\r\n', '\n');
    final dispose = src.substring(src.indexOf('  void dispose() {'));
    expect(dispose.substring(0, dispose.indexOf('super.dispose();')), contains('_stopWatchingAudio();'));
  });

  testWidgets('a room that is already connected (minimize restore) never draws the layer', (tester) async {
    final controller = UTDRoomController(tokenProvider: (_) async => throw const UTDTokenDeniedException());
    controller.connectionState.value = UTDConnectionState.connected;
    RoomData.instance.utdController = controller;
    final gate = Completer<StreamTokenResult>();
    await pumpScreen(tester, gate);
    try {
      expect(instant, findsNothing);
    } finally {
      await close(tester);
    }
  });
}
