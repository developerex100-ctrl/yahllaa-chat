// The kit asks for the microphone itself when a seat is taken. permission_handler runs one request at a time (a second one throws "A request for
// permissions is already running"), and the room asks for Bluetooth on its own at the same moment. The kit (3.16.0) takes the app's requester in
// `UTDAudioRoomConfig.requestPermission`, so every request of the kit goes through `PermissionRequest.ask`, the app's one queue.
// The tests build the real RoomScreen, read the config it hands the kit, and run the room's request and the kit's request together on a platform
// that refuses a second request while one is running.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/utils/permission_request.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_bloc.dart';
import 'package:general/src/features/room/engine/stream_token_service.dart';
import 'package:general/src/features/room/engine/use_case/enter_room_uc.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:get_it/get_it.dart';
import 'package:permission_handler_platform_interface/permission_handler_platform_interface.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

class _Repo extends Fake implements RoomCoreRepository {}

/// The platform side of permission_handler: one request at a time, a second one while it runs throws as the real one does.
class _OneAtATime extends PermissionHandlerPlatform {
  int running = 0;
  int sawOverlap = 0;
  final started = <Permission>[];
  final finished = <Permission>[];

  @override
  Future<PermissionStatus> checkPermissionStatus(Permission permission) async => PermissionStatus.denied;

  @override
  Future<Map<Permission, PermissionStatus>> requestPermissions(List<Permission> permissions) async {
    if (running > 0) {
      sawOverlap++;
      throw PlatformException(code: 'PermissionHandler.PermissionManager', message: 'A request for permissions is already running');
    }
    running++;
    started.addAll(permissions);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    running--;
    finished.addAll(permissions);
    return {for (final p in permissions) p: PermissionStatus.granted};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final di = GetIt.instance;
  late Directory tmp;
  late PermissionHandlerPlatform previousPlatform;
  late _OneAtATime platform;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('kit_permission_hook_test');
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
    RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '3');
    previousPlatform = PermissionHandlerPlatform.instance;
    platform = _OneAtATime();
    PermissionHandlerPlatform.instance = platform;
  });

  tearDown(() async {
    PermissionHandlerPlatform.instance = previousPlatform;
    EarlyStreamToken.resetForTest();
    RoomData.instance.utdController = null;
    await di.reset();
  });

  Future<UTDAudioRoomConfig> mountedConfig(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    EarlyStreamToken.start('55', () => Completer<StreamTokenResult>().future);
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
    final config = tester.widget<UTDAudioRoom>(find.byType(UTDAudioRoom)).config;
    return config;
  }

  /// The end of a test that mounted the room. The kit (4.0) waits for the app's admin list with a bounded `Future.timeout(5s)` taken as soon as it
  /// mounts (utd_audio_room.dart:387): the timer stays on the test's clock after the screen is gone, and the framework checks for pending timers right
  /// after the test body (before the tear-downs), so the body ends the screen and runs the clock past it.
  Future<void> finishScreen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
  }

  testWidgets('the config the room gives the kit carries the app requester, PermissionRequest.ask', (tester) async {
    final config = await mountedConfig(tester);

    expect(config.requestPermission, isNotNull, reason: 'without it the kit asks the platform by itself, beside the room');
    expect(config.requestPermission, PermissionRequest.ask);
    await finishScreen(tester);
  });

  testWidgets('the room asks for Bluetooth and the kit for the microphone in the same moment: one after the other, nothing thrown', (tester) async {
    final config = await mountedConfig(tester);
    expect(config.requestPermission, isNotNull);

    await tester.runAsync(() async {
      // what the room does on its own (room_screen: Bluetooth for every member) and what the kit does when a seat is taken, together
      final room = PermissionRequest.ask(Permission.bluetoothConnect);
      final kit = config.requestPermission!(Permission.microphone);
      final results = await Future.wait([room, kit]);

      expect(results, everyElement(PermissionStatus.granted));
    });

    expect(platform.sawOverlap, 0, reason: 'a second request never reached the platform while one was running');
    expect(platform.started, [Permission.bluetoothConnect, Permission.microphone], reason: 'in the order they were asked');
    expect(platform.finished, [Permission.bluetoothConnect, Permission.microphone]);
    await finishScreen(tester);
  });

  testWidgets('the same two requests with no queue do overlap on this platform (the test sees the failure it guards)', (tester) async {
    await tester.runAsync(() async {
      final a = Permission.bluetoothConnect.request();
      Object? error;
      try {
        await Permission.microphone.request();
      } on PlatformException catch (e) {
        error = e;
      }
      await a;
      expect(error, isA<PlatformException>());
      expect(platform.sawOverlap, 1);
    });
  });
}
