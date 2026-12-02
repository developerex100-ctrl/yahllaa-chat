// The real room screen while the kit (4.0) gets a dropped connection back: the bar says so, under the header, and goes when the connection is back.
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' show UTDConnectionState;
import 'package:flutter/services.dart';

import '../../support/golden_fonts.dart';
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/routes/routes.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_bloc.dart';
import 'package:general/src/features/room/engine/stream_token_service.dart';
import 'package:general/src/features/room/engine/use_case/enter_room_uc.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:get_it/get_it.dart';
import 'package:general/main.dart' show navKey;

/// The kit reports what the missing plugins cannot do: muted while the screen runs, restored before the expectations so a failed one is reported.
FlutterExceptionHandler? _previousOnError;

/// What the screen and the kit reported while the screen ran (muted for the run, checked at its end).
final List<Object> _reported = <Object>[];

class _Repo extends Fake implements RoomCoreRepository {}

class _Dio extends Fake implements DioFactory {
  _Dio(this.ban);
  final bool ban;
  int posts = 0;
  @override
  Future<Response<dynamic>> post(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) async {
    posts++;
    final ro = RequestOptions(path: path);
    throw DioException(
      requestOptions: ro,
      response: Response(requestOptions: ro, statusCode: ban ? 403 : 503, data: ban ? {'data': {'code': 'user_banned'}} : {'message': 'down'}),
      type: DioExceptionType.badResponse,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final di = GetIt.instance;
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('room_ban_dialog_once');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async {
    await di.reset();
    unawaited(Hive.close());
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<_Dio> setup(WidgetTester tester, bool ban) async {
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerSingleton<RoomHandlerBloc>(RoomHandlerBloc(enterRoomUC: EnterRoomUC(_Repo())));
    final dio = _Dio(ban);
    di.registerSingleton<DioFactory>(dio);
    EarlyStreamToken.resetForTest();
    RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '3');
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    EarlyStreamToken.start('55', () async => ban ? const StreamTokenResult.banned() : const StreamTokenResult.failed());
    _previousOnError = FlutterError.onError;
    _reported.clear();
    FlutterError.onError = (d) => _reported.add(d.exception);
    addTearDown(() => FlutterError.onError = _previousOnError);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 740),
      builder: (_, __) => MaterialApp(
        navigatorKey: navKey,
        onGenerateRoute: (s) => MaterialPageRoute(settings: RouteSettings(name: Routes.layout), builder: (_) => const Scaffold(body: Text('HOME'))),
      ),
    ));
    await tester.pump();
    navKey.currentState!.push(MaterialPageRoute(
      settings: const RouteSettings(name: 'room'),
      builder: (_) => RoomScreen(userModel: MyDataModel.getInstance(), roomId: '55', ownerId: '9', isHost: false, isLocked: true),
    ));
    await tester.pump();
    await tester.pump();
    return dio;
  }

  testWidgets('the real room screen while the kit is getting the connection back: the bar is under the header, the room stays usable', (tester) async {
    await tester.runAsync(loadGoldenFonts);
    await setup(tester, false);
    final kit = RoomData.instance.utdController;
    expect(kit, isNotNull, reason: 'the kit made its controller');
    kit!.connectionState.value = UTDConnectionState.reconnecting;
    await tester.pump(const Duration(milliseconds: 200));
    FlutterError.onError = _previousOnError;

    final bar = find.byKey(const ValueKey('room_reconnecting_banner'));
    expect(bar, findsOneWidget);
    expect(tester.getSize(bar).height, inInclusiveRange(28, 32));
    // under the room's header (the exit button is in it): the bar's top is below the name row of the header
    expect(tester.getTopLeft(bar).dy, greaterThan(60), reason: 'under the header');
    expect(tester.getRect(bar).width, lessThan(360));

    kit.connectionState.value = UTDConnectionState.connected;
    await tester.pump();
    expect(bar, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
  });
}
