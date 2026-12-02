// With utd_audio_room_kit 3.16.1 a null answer of the token provider is a failure: the kit asks again after 0.4s and 1.2s. A banned user's provider
// shows the "you were expelled" dialog, takes the user home and answers null, so it was asked again, fetched again and put a second dialog over the home
// screen (on 3.15.0 one dialog). The latch keeps a handled ban handled. The first test runs the REAL room screen with the real kit.
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' show UTDAudioRoom, UTDTokenDeniedException, UTDTokenException;
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/routes/routes.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_token_latch.dart';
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

  testWidgets('the real room screen with a banned user: one "expelled" dialog and no fetch behind it, however many times the kit asks again', (tester) async {
    final dio = await setup(tester, true);
    final back = find.text('Back to home');
    var dialogs = 0;
    var was = false;
    for (var t = 0; t < 150; t++) {
      // the kit's join does real async work (platform calls) before it asks the provider: give it real time as well as the test's clock
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
      final now = back.evaluate().isNotEmpty;
      if (now && !was) {
        dialogs++;
        // the dialog animates in: tap when it is whole
        await tester.pump(const Duration(milliseconds: 600));
        await tester.tap(back.first);
      }
      was = now;
    }
    FlutterError.onError = _previousOnError;
    expect(dialogs, 1, reason: 'the kit asks the provider again at 0.4s and 1.2s: the ban was handled, the answer is null at once');
    expect(dio.posts, 0, reason: 'the early token (the ban) answered; no second fetch is made for the asks of the kit');
    expect(find.byType(RoomScreen), findsNothing, reason: 'the user was taken home');
    expect(_reported.where((e) => e.toString().contains('RoomEngineState')), isEmpty, reason: 'the closed screen was not told its engine failed');
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('the final refusal of the ban is not an engine failure: the kit reports it to onConnectError and the room does not draw the failed notice; a plain failure does', (tester) async {
    await setup(tester, false);
    final connectError = tester.widget<UTDAudioRoom>(find.byType(UTDAudioRoom)).onConnectError!;
    final notice = find.byKey(const ValueKey('room_engine_notice'));
    expect(notice, findsNothing);

    connectError(const UTDTokenDeniedException('banned', 'banned'), StackTrace.empty);
    await tester.pump();
    FlutterError.onError = _previousOnError;
    expect(notice, findsNothing, reason: 'a ban answered by the app dialog is not "the audio is not available"');

    FlutterError.onError = (d) => _reported.add(d.exception);
    connectError(UTDTokenException('down'), StackTrace.empty);
    await tester.pump();
    FlutterError.onError = _previousOnError;
    expect(notice, findsOneWidget, reason: 'any other failure of the connect is');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('a failed token (no ban) is retried by the kit as a plain failure and then the room says the audio is not available', (tester) async {
    final dio = await setup(tester, false);
    final notice = find.byKey(const ValueKey('room_engine_notice'));
    for (var t = 0; t < 150; t++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    FlutterError.onError = _previousOnError;
    expect(dio.posts, 2, reason: 'the first answer was the early one; the kit asked again twice (0.4s, 1.2s), each a fetch of ours');
    expect(notice, findsOneWidget, reason: 'then onConnectError: the failed notice');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
  });

  group('RoomBanLatch', () {
    test('asks the provider until the ban is handled, then refuses with the final answer without asking', () async {
      final latch = RoomBanLatch();
      var asked = 0;
      Future<int> ask() async {
        asked++;
        return 7;
      }

      expect(await latch.guard(ask), 7);
      expect(await latch.guard(ask), 7);
      expect(asked, 2);
      latch.markHandled();
      expect(latch.handled, isTrue);
      await expectLater(latch.guard(ask), throwsA(isA<UTDTokenDeniedException>()));
      expect(asked, 2, reason: 'no ask once handled');
    });
  });
}
