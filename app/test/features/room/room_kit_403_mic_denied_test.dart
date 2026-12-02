// utd_audio_room_kit 4.0.3: a seat is not taken without the microphone; the kit says so with `onError('mic_permission_denied', ...)`. The room tells the
// user in their language (the kit's own text is en/ar only), offers the app settings when the refusal is for good, and does not ask for the microphone
// itself beside the kit (one dialog, not two).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_bloc.dart';
import 'package:general/src/features/room/engine/stream_token_service.dart';
import 'package:general/src/features/room/engine/use_case/enter_room_uc.dart';
import 'package:general/src/features/room/presentation/engine_state/room_mic_denied_notice.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:get_it/get_it.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

class _Repo extends Fake implements RoomCoreRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final di = GetIt.instance;
  late Directory tmp;
  final denied = RoomMicDeniedNotice.isPermanentlyDenied;
  final settings = RoomMicDeniedNotice.openSettings;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('room_kit_403');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async {
    unawaited(Hive.close());
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });
  tearDown(() {
    RoomMicDeniedNotice.isPermanentlyDenied = denied;
    RoomMicDeniedNotice.openSettings = settings;
  });

  Future<UTDAudioRoom> openRoom(WidgetTester tester) async {
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerSingleton<RoomHandlerBloc>(RoomHandlerBloc(enterRoomUC: EnterRoomUC(_Repo())));
    EarlyStreamToken.resetForTest();
    EarlyStreamToken.start('55', () => Completer<StreamTokenResult>().future);
    RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '3');
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
    return tester.widget<UTDAudioRoom>(find.byType(UTDAudioRoom));
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
  }

  testWidgets('the kit says mic_permission_denied: the user is told the seat needs the microphone; any other code says nothing of it', (tester) async {
    RoomMicDeniedNotice.isPermanentlyDenied = () async => false;
    final room = await openRoom(tester);
    expect(room.onError, isNotNull, reason: 'without onError the refusal is silent: the user taps a seat and nothing happens');

    room.onError!('seat_lost', 'x');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('microphone is needed'), findsNothing);

    room.onError!('mic_permission_denied', 'kit text');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('The microphone is needed to take a seat'), findsOneWidget);
    expect(find.text('Open settings'), findsNothing, reason: 'the system still asks: a toast is enough');
    await tester.pump(const Duration(seconds: 10));
    await finish(tester);
  });

  testWidgets('a refusal for good: the room offers the app settings, and opens them on the tap', (tester) async {
    RoomMicDeniedNotice.isPermanentlyDenied = () async => true;
    var opened = 0;
    RoomMicDeniedNotice.openSettings = () async {
      opened++;
      return true;
    };
    final room = await openRoom(tester);

    room.onError!('mic_permission_denied', 'kit text');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Open settings'), findsOneWidget);
    expect(opened, 0);

    await tester.tap(find.text('Open settings'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(opened, 1);
    await finish(tester);
  });

  test('the owner seat does not ask for the microphone beside the kit (its takeSeat asks, through the app queue, and a refusal means no seat)', () {
    final src = File('lib/src/features/room/presentation/room_controller.dart').readAsStringSync();
    expect(src.contains('Permission.microphone'), isFalse);
    expect(src.contains('PermissionRequest.ask'), isFalse);
  });
}
