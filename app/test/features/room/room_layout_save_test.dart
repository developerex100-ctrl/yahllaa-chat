// The layout the host picks inside the room is changed in the engine by the kit's setupSeats, which never reaches our server, so a new session came back with the layout the room was
// created with. Once setupSeats has worked, the owner saves the layout (POST change_room_mode): the server hands the saved rooms.mode to the engine with every token.
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_layout_save.dart';
import 'package:general/src/features/room/engine/stream_token_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/choose_mode_room.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/room_end_points.dart';
import 'package:general/src/features/room/room_panel.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:get_it/get_it.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

/// Our server: every POST is kept; [fail] makes it refuse.
class _AppDio extends Fake implements DioFactory {
  final posts = <Map<String, Object?>>[];
  bool fail = false;

  /// While set, a POST is kept (recorded as arrived) and answered only when this completes: the slow server of a race.
  Completer<void>? hold;

  /// What each next POST does (null: it works); an empty list means every POST works.
  final script = <DioException Function(RequestOptions)?>[];

  @override
  Future<Response<dynamic>> post(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) async {
    posts.add({'path': path, 'data': data});
    final gate = hold;
    if (gate != null) {
      hold = null;
      await gate.future;
    }
    final ro = RequestOptions(path: path);
    if (script.isNotEmpty) {
      final step = script.removeAt(0);
      if (step != null) throw step(ro);
    }
    if (fail) throw DioException(requestOptions: ro, type: DioExceptionType.badResponse, response: Response(requestOptions: ro, statusCode: 500));
    return Response(requestOptions: ro, statusCode: 201, data: {'status': 1});
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final di = GetIt.instance;
  late _AppDio dio;

  setUp(() async {
    await di.reset();
    dio = _AppDio();
    di.registerSingleton<DioFactory>(dio);
    RoomLayoutSave.resetForTest();
    MyDataModel.fromJson({'id': 9});
    RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '3');
  });
  tearDown(() async {
    RoomData.instance.utdController = null;
    await di.reset();
  });

  group('RoomLayoutSave.afterSetup', () {
    test('setupSeats worked and the owner chose it: the layout is saved with the room id and the mode', () async {
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '1');
      expect(dio.posts, hasLength(1));
      expect(dio.posts.single['path'], RoomEndPoints.changeRoomMode);
      expect(dio.posts.single['data'], {'room_id': 55, 'mode': '1'});
    });

    test('setupSeats failed: nothing is saved (the engine did not change)', () async {
      await RoomLayoutSave.afterSetup(Future.value(false), modeId: '1');
      expect(dio.posts, isEmpty);
    });

    test('anyone but the owner saves nothing (the picker is the owner\'s, and so is the route)', () async {
      MyDataModel.fromJson({'id': 77});
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '1');
      expect(dio.posts, isEmpty);
    });

    test('the save fails: it is logged, nothing is thrown, the layout is not taken back', () async {
      dio.fail = true;
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '1'); // does not throw
      expect(dio.posts, hasLength(1), reason: 'one try, no loop');
    });

    test('two picks in a row: the posts go one after the other and the LAST pick is the last one the server hears', () async {
      final slow = Completer<void>();
      dio.hold = slow; // the first POST is slow
      final first = RoomLayoutSave.afterSetup(Future.value(true), modeId: '1');
      await Future<void>.delayed(Duration.zero);
      final second = RoomLayoutSave.afterSetup(Future.value(true), modeId: '2');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(dio.posts.map((p) => (p['data'] as Map)['mode']), ['1'], reason: 'the second waits for the first: no two POSTs in the air');
      slow.complete();
      await Future.wait([first, second]);
      expect(dio.posts.map((p) => (p['data'] as Map)['mode']).toList().last, '2', reason: 'the older pick can never land after the newer one');
    });

    test('a pick that was not sent yet is dropped when a newer one already worked in the engine', () async {
      final slow = Completer<void>();
      dio.hold = slow;
      final a = RoomLayoutSave.afterSetup(Future.value(true), modeId: '1');
      await Future<void>.delayed(Duration.zero);
      final b = RoomLayoutSave.afterSetup(Future.value(true), modeId: '2'); // waits behind a
      final c = RoomLayoutSave.afterSetup(Future.value(true), modeId: '3'); // newer than b
      await Future<void>.delayed(const Duration(milliseconds: 50));
      slow.complete();
      await Future.wait([a, b, c]);
      expect(dio.posts.map((p) => (p['data'] as Map)['mode']).toList(), ['1', '3'], reason: 'b was overtaken by c before it was sent');
    });

    test('a newer pick the engine refused does not swallow the older one that worked', () async {
      final slow = Completer<void>();
      dio.hold = slow;
      final a = RoomLayoutSave.afterSetup(Future.value(true), modeId: '1');
      await Future<void>.delayed(Duration.zero);
      final b = RoomLayoutSave.afterSetup(Future.value(true), modeId: '2');
      final c = RoomLayoutSave.afterSetup(Future.value(false), modeId: '3'); // the engine said no: the layout is still 2
      await Future<void>.delayed(const Duration(milliseconds: 50));
      slow.complete();
      await Future.wait([a, b, c]);
      expect(dio.posts.map((p) => (p['data'] as Map)['mode']).toList().last, '2', reason: 'the layout of the engine is the last one that worked');
    });

    test('a save that failed does not stop the next one: the pick after it is still sent', () async {
      dio.fail = true;
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '1');
      dio.fail = false;
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '2');
      expect(dio.posts.map((p) => (p['data'] as Map)['mode']).toList(), ['1', '2'], reason: 'the failure of one save must not poison the queue of the next ones');
    });

    test('setupSeats that throws is not an error of the room', () async {
      await RoomLayoutSave.afterSetup(Future<bool>.error(StateError('engine down')), modeId: '1');
      expect(dio.posts, isEmpty);
    });
  });

  group('the engine and the server disagree after a failed save', () {
    DioException refused(RequestOptions ro) => DioException(requestOptions: ro, type: DioExceptionType.badResponse, response: Response(requestOptions: ro, statusCode: 404));
    DioException offline(RequestOptions ro) => DioException(requestOptions: ro, type: DioExceptionType.connectionError, error: const SocketException('down'));
    DioException broken(RequestOptions ro) => DioException(requestOptions: ro, type: DioExceptionType.badResponse, response: Response(requestOptions: ro, statusCode: 500));

    late List<RequestOptions> engine;
    late List<String> told;
    late StreamController<List<ConnectivityResult>> net;
    var netNow = <ConnectivityResult>[ConnectivityResult.none];
    final nowSeam = StreamTokenService.connectivityNow;
    final changesSeam = StreamTokenService.connectivityChanges;
    final waitSeam = StreamTokenService.networkWait;

    List<int> engineSeatCounts() => [for (final o in engine) if (o.path.endsWith('/seats/setup')) (o.data as Map)['seat_count'] as int];
    Completer<void>? holdEngine;

    List<String> engineModes() => [for (final o in engine) if (o.path.endsWith('/seats/setup')) (o.data as Map)['mode_id'] as String];
    List<Object?> postModes() => [for (final p in dio.posts) (p['data'] as Map)['mode']];

    setUp(() {
      engine = [];
      told = [];
      final kitDio = Dio();
      holdEngine = null;
      kitDio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) async {
        engine.add(o);
        final gate = holdEngine;
        if (gate != null) {
          holdEngine = null;
          await gate.future;
        }
        h.resolve(Response(requestOptions: o, statusCode: 200, data: {'seat_count': 9, 'seats': const []}));
      }));
      final controller = UTDRoomController(tokenProvider: (_) async => throw const UTDTokenDeniedException());
      controller.registerModes([
        ...RoomScreenState.buildRoomModes(),
        // seat counts that are not the default 9: what is sent to the engine on the way back must be the layout's own
        const UTDRoomMode(id: '7', displayName: 'Seven', seatCount: 6, rows: [[0], [1, 2], [3, 4, 5]]),
        const UTDRoomMode(id: '8', displayName: 'Eight', seatCount: 4, rows: [[0], [1, 2, 3]]),
      ]);
      controller.seatController.setSeatApi(UTDSeatApi(UTDApiClient(dio: kitDio, baseUrl: 'https://test')), '55');
      RoomData.instance.utdController = controller;
      RoomLayoutSave.tell = told.add;
      net = StreamController<List<ConnectivityResult>>.broadcast();
      netNow = [ConnectivityResult.none];
      StreamTokenService.connectivityNow = () async => netNow;
      StreamTokenService.connectivityChanges = () => net.stream;
      StreamTokenService.networkWait = const Duration(seconds: 5);
    });
    tearDown(() async {
      StreamTokenService.connectivityNow = nowSeam;
      StreamTokenService.connectivityChanges = changesSeam;
      StreamTokenService.networkWait = waitSeam;
      await net.close();
    });

    test('the server refuses (404, the layout was switched off): the seats go back to the layout the room had, and the user is told', () async {
      dio.script.add(refused);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engineModes(), ['3'], reason: 'the room was on the default layout when the pick was made: the engine is put back on it');
      expect(told, [RoomStrings.layoutNotAvailable]);
      expect(dio.posts, hasLength(1), reason: 'the way back is not a pick: nothing more is saved');
    });

    test('it goes back to the layout the server held (the last one saved), not to the default', () async {
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7'); // saved
      dio.script.add(refused);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '8'); // refused
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engineModes(), ['7'], reason: 'the layout the server confirmed before');
      expect(told, hasLength(1));
    });

    test('two refusals in a row of the same layout: each goes back to the saved layout, and the record is not moved to the refused one', () async {
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7'); // saved
      engine.clear();
      dio.script.addAll([refused, refused]);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '8');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '8');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(engineModes(), ['7', '7'], reason: 'the second refusal goes back to the saved layout too, not to the refused one and not to the default');
      expect(told, hasLength(2));
    });

    test('the saved layout was closed, so the room went to the default: that is the layout it is on, and the next refusal goes back to it', () async {
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7'); // saved
      engine.clear();
      final before = RoomPanel.activeModes;
      addTearDown(() => RoomPanel.activeModes = before);
      RoomPanel.activeModes = [3, 8]; // 7 is switched off
      dio.script.add(refused);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '8');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(engineModes(), ['3']);

      RoomPanel.activeModes = [3, 7, 8]; // 7 is open again
      dio.script.add(refused);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '8');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(engineModes(), ['3', '3'], reason: 'the room is on the default layout: the engine stays there, it does not jump to a layout it has left');
    });

    test('the way back sends the seat count of the layout it goes back to (not the default 9, not the refused layout\'s)', () async {
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7'); // saved: 6 seats
      engine.clear();
      dio.script.add(refused);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '8'); // refused: 4 seats
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engineSeatCounts(), [6], reason: 'the engine is told the 6 seats of layout 7');
    });

    test('the room is closed when the refusal arrives: nothing is put back and nobody is told', () async {
      RoomData.instance.utdController = null;
      dio.script.add(refused);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engine, isEmpty);
      expect(told, isEmpty, reason: 'no notice for a room that is gone');
    });

    test('a newer pick worked while the seats were going back: the notice is not said', () async {
      final slow = Completer<void>();
      holdEngine = slow; // the engine answers the way back slowly
      dio.script.add(refused);
      final older = RoomLayoutSave.afterSetup(Future.value(true), modeId: '7');
      await Future<void>.delayed(const Duration(milliseconds: 30)); // refused, the way back is in the air
      final newer = RoomLayoutSave.afterSetup(Future.value(true), modeId: '8');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      slow.complete();
      await Future.wait([older, newer]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(told, isEmpty);
    });

    test('the room was on another layout when the first pick was made: that is where a refusal sends it back', () async {
      RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '7');
      dio.script.add(refused);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '8');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engineModes(), ['7'], reason: 'the layout the server held when the room was entered, not the default');
    });

    test('the layout that is refused is never the one it goes back to (it was saved before, and is closed now)', () async {
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7'); // saved
      dio.script.add(refused);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7'); // the same layout, now refused
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engineModes(), ['3'], reason: 'back to the default, not to the layout that was just refused');
    });

    test('the layout the server held is closed now: the room goes back to the default layout', () async {
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7'); // saved
      final before = RoomPanel.activeModes;
      RoomPanel.activeModes = [3, 8]; // 7 is switched off, and so is the layout about to be refused
      addTearDown(() => RoomPanel.activeModes = before);
      dio.script.add(refused);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '9');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engineModes(), ['3'], reason: 'a closed layout is not a place to go back to');
    });

    test('a refusal of an older pick does not undo a newer layout that is already in the engine', () async {
      final slow = Completer<void>();
      dio.hold = slow;
      dio.script.add(refused);
      final older = RoomLayoutSave.afterSetup(Future.value(true), modeId: '7');
      await Future<void>.delayed(Duration.zero);
      final newer = RoomLayoutSave.afterSetup(Future.value(true), modeId: '8');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      slow.complete();
      await Future.wait([older, newer]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engineModes(), isEmpty, reason: 'the engine has the newer layout: it is not put back');
      expect(told, isEmpty);
    });

    test('a server error that is not a refusal changes nothing in the engine and is only logged', () async {
      dio.script.add(broken);
      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '7');
      expect(engineModes(), isEmpty);
      expect(told, isEmpty);
      expect(dio.posts, hasLength(1), reason: 'no retry for a server answer');
    });

    test('the network was down: one more save when it is back, in the same queue', () async {
      dio.script.add(offline);
      final saving = RoomLayoutSave.afterSetup(Future.value(true), modeId: '7');
      var done = false;
      unawaited(saving.whenComplete(() => done = true));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(done, isFalse, reason: 'it waits for the network');
      expect(dio.posts, hasLength(1));
      netNow = [ConnectivityResult.wifi];
      net.add([ConnectivityResult.wifi]);
      await saving.timeout(const Duration(seconds: 2));
      expect(postModes(), ['7', '7'], reason: 'the same pick, once more');
      expect(engineModes(), isEmpty, reason: 'the engine is left as it is');
    });

    test('the second save fails too: it is only logged, no third try', () async {
      dio.script.addAll([offline, offline]);
      final saving = RoomLayoutSave.afterSetup(Future.value(true), modeId: '7');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      netNow = [ConnectivityResult.wifi];
      net.add([ConnectivityResult.wifi]);
      await saving.timeout(const Duration(seconds: 2));
      expect(dio.posts, hasLength(2));
      expect(told, isEmpty);

      await RoomLayoutSave.afterSetup(Future.value(true), modeId: '8'); // the queue is not poisoned by the failed retry
      expect(postModes(), ['7', '7', '8']);
    });

    test('the room closed while the save waited for the network: the wait ends at once and nothing is sent', () async {
      StreamTokenService.cancelPoll = const Duration(milliseconds: 100);
      addTearDown(() => StreamTokenService.cancelPoll = const Duration(milliseconds: 500));
      dio.script.add(offline);
      final saving = RoomLayoutSave.afterSetup(Future.value(true), modeId: '7');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(net.hasListener, isTrue);
      RoomData.instance.utdController = null; // the room closes: no event, no network
      await saving.timeout(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(net.hasListener, isFalse, reason: 'the queue is not held for the 5 s (90 s in the app) of the wait');
      expect(dio.posts, hasLength(1), reason: 'no second POST for a room that is gone');
    });

    test('a newer layout worked while it waited for the network: the old pick is not sent again', () async {
      dio.script.add(offline);
      final older = RoomLayoutSave.afterSetup(Future.value(true), modeId: '7');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final newer = RoomLayoutSave.afterSetup(Future.value(true), modeId: '8');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      netNow = [ConnectivityResult.wifi];
      net.add([ConnectivityResult.wifi]);
      await Future.wait([older, newer]).timeout(const Duration(seconds: 2));
      expect(postModes(), ['7', '8'], reason: 'the old pick is not retried; the newer one is the last the server hears');
    });
  });

  group('the layout picker', () {
    Future<List<RequestOptions>> pickInRoom(WidgetTester tester, {required bool engineOk}) async {
      final engine = <RequestOptions>[];
      final kitDio = Dio();
      kitDio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        engine.add(o);
        if (!engineOk) {
          h.reject(DioException(requestOptions: o, type: DioExceptionType.connectionError, error: const SocketException('down')));
          return;
        }
        h.resolve(Response(requestOptions: o, statusCode: 200, data: {'seat_count': 9, 'seats': const []}));
      }));
      final controller = UTDRoomController(tokenProvider: (_) async => throw const UTDTokenDeniedException());
      // the default layout and another one: the test taps the OTHER, so the mode that is saved cannot be the default by luck
      controller.registerModes([
        ...RoomScreenState.buildRoomModes(),
        const UTDRoomMode(id: '7', displayName: 'Seven', seatCount: 9, rows: [
          [0],
          [1, 2, 3, 4],
          [5, 6, 7, 8],
        ]),
      ]);
      controller.seatController.setSeatApi(UTDSeatApi(UTDApiClient(dio: kitDio, baseUrl: 'https://test')), '55');
      RoomData.instance.utdController = controller;

      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, __) => const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
      ));
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: ChooseModeRoom(roomId: '55', modeRoom: '3')))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final cards = tester.widgetList<RoomModeCard>(find.byType(RoomModeCard)).toList();
      final other = cards.indexWhere((c) => c.mode.id == '7');
      expect(other, isNonNegative, reason: 'the second layout is on the picker');
      await tester.tap(find.byType(RoomModeCard).at(other));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      return engine;
    }

    testWidgets('a layout picked and set up in the engine is saved on our server', (tester) async {
      final engine = await pickInRoom(tester, engineOk: true);
      expect(engine.any((o) => o.path.endsWith('/seats/setup')), isTrue, reason: 'the engine was asked for the layout');
      expect(dio.posts, hasLength(1), reason: 'and our server was told');
      expect(dio.posts.single['path'], RoomEndPoints.changeRoomMode);
      expect((dio.posts.single['data'] as Map)['room_id'], 55);
      expect((dio.posts.single['data'] as Map)['mode'], '7', reason: 'the layout that was tapped, not the default');
      final setup = engine.firstWhere((o) => o.path.endsWith('/seats/setup'));
      expect((setup.data as Map)['mode_id'], '7', reason: 'and it is the one the engine was given');
    });

    testWidgets('a layout the engine refused is not saved', (tester) async {
      final engine = await pickInRoom(tester, engineOk: false);
      expect(engine.any((o) => o.path.endsWith('/seats/setup')), isTrue);
      expect(dio.posts, isEmpty);
    });
  });

  test('coming out of the cinema keeps the default layout, and the cinema itself is never saved', () {
    // the cinema's own switches are private functions of its feature: what they pass to RoomLayoutSave is read from the source
    final src = File('lib/src/features/room_cinema/room_cinema_places.dart').readAsStringSync().replaceAll('\r\n', '\n');
    expect(RegExp(r"RoomLayoutSave\.afterSetup\(\s*controller\.seatController\.setupSeats\([^;]*modeId: '3',\s*\),\s*modeId: '3',\s*\);").hasMatch(src), isTrue,
        reason: 'out of the cinema: the setupSeats of the default layout, saved as the default layout');
    final privacy = File('lib/src/features/room_cinema/presentation/view/privacy_dialog.dart').readAsStringSync();
    expect(privacy, isNot(contains('RoomLayoutSave')), reason: 'turning the cinema ON is a session activity, not a layout of the room');
  });
}
