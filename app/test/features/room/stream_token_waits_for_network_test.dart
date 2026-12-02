// A redial after a drop asks our server for a token; with the network down that ask fails, and the kit's back-off then runs on its own clock: the net came back
// 80 s later and the room needed 8.7 s more (a step of the back-off was still ahead). Now the token call of a redial waits for the network INSIDE the call and asks again
// the moment it is back. A first join does not wait: it fails as before and the room says so.
import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_bloc.dart';
import 'package:general/src/features/room/engine/stream_bearer_refresher.dart';
import 'package:general/src/features/room/engine/stream_token_service.dart';
import 'package:general/src/features/room/engine/use_case/enter_room_uc.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:get_it/get_it.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

import 'sdk_connectivity_channel.dart';

class _Repo extends Fake implements RoomCoreRepository {}

/// The server behind the network: every POST counts, and while the network is down it fails as a dropped connection does.
class _Dio extends Fake implements DioFactory {
  int posts = 0;
  bool networkUp = false;
  int serverStatus = 0;
  DioException Function(RequestOptions)? custom;

  @override
  Future<Response<dynamic>> post(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) async {
    posts++;
    final ro = RequestOptions(path: path);
    if (custom != null) throw custom!(ro);
    if (!networkUp) throw DioException(requestOptions: ro, type: DioExceptionType.connectionError, error: const SocketException('Network is unreachable'));
    if (serverStatus != 0) {
      throw DioException(requestOptions: ro, type: DioExceptionType.badResponse, response: Response(requestOptions: ro, statusCode: serverStatus, data: {'message': 'x'}));
    }
    return Response(requestOptions: ro, statusCode: 200, data: {'data': {'token': 't', 'url': 'u', 'user_token': 'ut'}});
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final di = GetIt.instance;
  late Directory tmp;
  late _Dio dio;
  late StreamController<List<ConnectivityResult>> changes;
  var now = <ConnectivityResult>[ConnectivityResult.none];

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('stream_token_waits');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async {
    unawaited(Hive.close());
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  final wait = StreamTokenService.networkWait;
  final poll = StreamTokenService.cancelPoll;
  final nowSeam = StreamTokenService.connectivityNow;
  final changesSeam = StreamTokenService.connectivityChanges;

  setUp(() async {
    mockSdkConnectivityChannel();
    await di.reset();
    dio = _Dio();
    di.registerSingleton<DioFactory>(dio);
    changes = StreamController<List<ConnectivityResult>>.broadcast();
    now = [ConnectivityResult.none];
    StreamTokenService.connectivityNow = () async => now;
    StreamTokenService.connectivityChanges = () => changes.stream;
    StreamTokenService.networkWait = const Duration(seconds: 20);
  });
  tearDown(() async {
    StreamTokenService.networkWait = wait;
    StreamTokenService.cancelPoll = poll;
    StreamTokenService.connectivityNow = nowSeam;
    StreamTokenService.connectivityChanges = changesSeam;
    await changes.close();
    await di.reset();
  });

  Future<StreamTokenResult> redial() => StreamTokenService.fetchResult(roomName: '55', service: 'rooms', waitForNetwork: true);

  test('the network is down, a long time passes, the network is back: the token is asked again AT ONCE, not at the next step of a back-off', () async {
    final result = redial();
    var done = false;
    unawaited(result.whenComplete(() => done = true));

    await Future<void>.delayed(const Duration(milliseconds: 400)); // the long back-off: nothing asks meanwhile
    expect(dio.posts, 1, reason: 'one attempt failed on the dropped network; the call waits for the network, it does not hammer it');
    expect(done, isFalse, reason: 'the call is still waiting');

    dio.networkUp = true;
    now = [ConnectivityResult.wifi];
    final back = Stopwatch()..start();
    changes.add([ConnectivityResult.wifi]);
    final r = await result.timeout(const Duration(seconds: 2));

    expect(r.status, StreamTokenStatus.ok);
    expect(dio.posts, 2);
    expect(back.elapsedMilliseconds, lessThan(1000), reason: 'the answer comes with the network, not after a back-off step');
  });

  test('a first join does not wait: no network is a failure at once, as before', () async {
    final r = await StreamTokenService.fetchResult(roomName: '55', service: 'rooms').timeout(const Duration(seconds: 2));
    expect(r.status, StreamTokenStatus.failed);
    expect(dio.posts, 1);
  });

  test('the network never comes back: the call gives up after its wait and says failed', () async {
    StreamTokenService.networkWait = const Duration(milliseconds: 150);
    final r = await redial().timeout(const Duration(seconds: 3));
    expect(r.status, StreamTokenStatus.failed);
    expect(dio.posts, 1);
  });

  test('the network is up already but the connection dropped under the request: one more ask at once, and no loop', () async {
    now = [ConnectivityResult.wifi];
    final r = await redial().timeout(const Duration(seconds: 3));
    expect(r.status, StreamTokenStatus.failed);
    expect(dio.posts, 2, reason: 'one retry, then the failure stands');
  });

  test('a refusal of the server is not a network failure: no wait, no second ask', () async {
    dio.networkUp = true;
    dio.serverStatus = 500;
    final r = await redial().timeout(const Duration(seconds: 2));
    expect(r.status, StreamTokenStatus.failed);
    expect(dio.posts, 1);
  });

  group('the wait is closed properly', () {
    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

    test('after the token came: the connectivity listener is gone', () async {
      final result = redial();
      await settle();
      expect(changes.hasListener, isTrue, reason: 'it listens while it waits');
      dio.networkUp = true;
      changes.add([ConnectivityResult.wifi]);
      await result;
      await settle();
      expect(changes.hasListener, isFalse, reason: 'a wait that ended leaves nothing listening');
    });

    test('after the wait ran out: the connectivity listener is gone too', () async {
      StreamTokenService.networkWait = const Duration(milliseconds: 100);
      await redial();
      await settle();
      expect(changes.hasListener, isFalse);
    });

    test('"none" is not the network back: it keeps waiting until a real connection shows', () async {
      final result = redial();
      var done = false;
      unawaited(result.whenComplete(() => done = true));
      await settle();
      changes.add([ConnectivityResult.none]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(done, isFalse, reason: 'a change to "none" is not the way back');
      expect(dio.posts, 1);

      dio.networkUp = true;
      changes.add([ConnectivityResult.wifi]);
      expect((await result.timeout(const Duration(seconds: 2))).status, StreamTokenStatus.ok);
      expect(dio.posts, 2);
    });

    test('the network is back but the second ask fails too: one retry only, the answer is a plain failure and not a request to wait again', () async {
      final result = redial();
      await settle();
      changes.add([ConnectivityResult.wifi]); // the network says it is back, the server is still not reachable
      final r = await result.timeout(const Duration(seconds: 2));
      expect(r.status, StreamTokenStatus.failed);
      expect(r.unreachable, isFalse, reason: 'the caller gets a failure, never an "unreachable" that would send it round again');
      expect(dio.posts, 2);
    });

    test('the room was closed while it waited: the network coming back asks nothing', () async {
      var closed = false;
      final result = StreamTokenService.fetchResult(roomName: '55', service: 'rooms', waitForNetwork: true, isCancelled: () => closed);
      await settle();
      closed = true;
      dio.networkUp = true;
      changes.add([ConnectivityResult.wifi]);
      final r = await result.timeout(const Duration(seconds: 2));
      expect(r.status, StreamTokenStatus.failed);
      expect(dio.posts, 1, reason: 'no POST for a room that is gone');
    });

    test('the room closed while it waited: the listener and the timers are gone within a second, not after the whole wait', () async {
      StreamTokenService.cancelPoll = const Duration(milliseconds: 100);
      var closed = false;
      final waitTimers = <Timer>[];
      final result = runZoned(
        () => StreamTokenService.fetchResult(roomName: '55', service: 'rooms', waitForNetwork: true, isCancelled: () => closed),
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, f) {
            final t = parent.createTimer(zone, duration, f);
            waitTimers.add(t);
            return t;
          },
          createPeriodicTimer: (self, parent, zone, duration, f) {
            final t = parent.createPeriodicTimer(zone, duration, f);
            waitTimers.add(t);
            return t;
          },
        ),
      );
      await settle();
      expect(changes.hasListener, isTrue, reason: 'it listens while it waits');
      closed = true; // no event, no network: only the room closing
      final r = await result.timeout(const Duration(seconds: 1));
      await settle();
      expect(r.status, StreamTokenStatus.failed);
      expect(changes.hasListener, isFalse, reason: 'the listener is released at once, not 20 s (here; 90 s in the app) later');
      expect(waitTimers.where((t) => t.isActive), isEmpty, reason: 'and no timer is left running');
      expect(dio.posts, 1);
    });

    test('a room that is already closed does not even start to wait', () async {
      final took = Stopwatch()..start();
      final r = await StreamTokenService.fetchResult(roomName: '55', service: 'rooms', waitForNetwork: true, isCancelled: () => true).timeout(const Duration(seconds: 1));
      expect(r.status, StreamTokenStatus.failed);
      expect(took.elapsedMilliseconds, lessThan(300), reason: 'it answers at once, not at the next look of the wait (500 ms)');
      expect(changes.hasListener, isFalse);
    });

    test('a request that got an answer is never a network failure, whatever its type; and an unknown error waits only when it is a socket error', () async {
      Future<int> postsFor(DioException Function(RequestOptions) make) async {
        final d = _Dio()..networkUp = true;
        d.custom = make;
        await di.unregister<DioFactory>();
        di.registerSingleton<DioFactory>(d);
        final r = await StreamTokenService.fetchResult(roomName: '55', service: 'rooms', waitForNetwork: true).timeout(const Duration(seconds: 2));
        expect(r.status, StreamTokenStatus.failed);
        return d.posts;
      }

      // an answer came back (a 502 of a proxy, typed unknown): the server was reached, nothing to wait for
      expect(await postsFor((ro) => DioException(requestOptions: ro, type: DioExceptionType.unknown, response: Response(requestOptions: ro, statusCode: 502))), 1);
      // unknown and not a socket error (a decoding fault, say): not the network either
      expect(await postsFor((ro) => DioException(requestOptions: ro, type: DioExceptionType.unknown, error: StateError('x'))), 1);
      // connectionError with an answer attached is not the network
      expect(await postsFor((ro) => DioException(requestOptions: ro, type: DioExceptionType.connectionError, response: Response(requestOptions: ro, statusCode: 503))), 1);
    });

    test('unknown with a socket error IS the network: it waits', () async {
      dio.custom = (ro) => DioException(requestOptions: ro, type: DioExceptionType.unknown, error: const SocketException('down'));
      final result = redial();
      var done = false;
      unawaited(result.whenComplete(() => done = true));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(done, isFalse);
      dio.custom = null;
      dio.networkUp = true;
      changes.add([ConnectivityResult.wifi]);
      expect((await result.timeout(const Duration(seconds: 2))).status, StreamTokenStatus.ok);
    });

    test('the wait timer is cancelled when the network comes back (no timer left behind)', () async {
      final waitTimers = <Timer>[];
      final result = runZoned(
        redial,
        zoneSpecification: ZoneSpecification(createTimer: (self, parent, zone, duration, f) {
          final t = parent.createTimer(zone, duration, f);
          if (duration == StreamTokenService.networkWait) waitTimers.add(t);
          return t;
        }),
      );
      await settle();
      expect(waitTimers, hasLength(1), reason: 'the wait runs a timer of its length');
      expect(waitTimers.single.isActive, isTrue);
      dio.networkUp = true;
      changes.add([ConnectivityResult.wifi]);
      await result;
      expect(waitTimers.single.isActive, isFalse, reason: 'the timer of a wait that ended is cancelled, not left to fire 20 s later');
    });
  });

  testWidgets('the real room: the token provider of a REDIAL waits for the network and answers when it is back; the first request does not wait', (tester) async {
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerSingleton<RoomHandlerBloc>(RoomHandlerBloc(enterRoomUC: EnterRoomUC(_Repo())));
    di.registerSingleton<DioFactory>(dio);
    EarlyStreamToken.resetForTest();
    RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '3');
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final previous = FlutterError.onError;
    FlutterError.onError = (_) {};
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 740),
      builder: (_, __) => MaterialApp(home: RoomScreen(userModel: MyDataModel.getInstance(), roomId: '55', ownerId: '9', isHost: false, isLocked: true)),
    ));
    await tester.pump();
    final room = tester.widget<UTDAudioRoom>(find.byType(UTDAudioRoom));

    const first = UTDTokenRequest(identity: '42', roomName: '55', roomOwnerId: '9', type: 'audio_room', role: 'audience');
    const redialRequest = UTDTokenRequest(identity: '42', roomName: '55', roomOwnerId: '9', type: 'audio_room', role: 'audience', rejoin: true);

    Object? firstError;
    Object? redialError;
    String? redialToken;
    var redialDone = false;
    var postsAfterFirst = 0;
    var waiting = false;
    await tester.runAsync(() async {
      try {
        await room.tokenProvider!(first).timeout(const Duration(seconds: 2));
      } catch (e) {
        firstError = e;
      }
      postsAfterFirst = dio.posts;

      final redialCall = room.tokenProvider!(redialRequest);
      unawaited(redialCall.then((_) => redialDone = true, onError: (_) => redialDone = true));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      waiting = !redialDone;
      dio.networkUp = true;
      now = [ConnectivityResult.wifi];
      changes.add([ConnectivityResult.wifi]);
      try {
        redialToken = (await redialCall.timeout(const Duration(seconds: 2))).token;
      } catch (e) {
        redialError = e;
      }
    });
    // what ran inside runAsync is judged out here, where a failed expectation is not swallowed
    FlutterError.onError = previous;
    expect(firstError, isA<UTDTokenException>(), reason: 'a first request fails as before, it is the kit that asks again');
    expect(postsAfterFirst, 1);
    expect(waiting, isTrue, reason: 'the redial waits for the network inside the call');
    expect(redialError, isNull, reason: 'and it answers when the network is back');
    expect(redialToken, 't');
    expect(dio.posts, greaterThanOrEqualTo(3), reason: 'the first ask, the redial that failed, the redial that went through (the mounted kit asks too once the network is up)');
    FlutterError.onError = (_) {};
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
    // the kit of the mounted room asked for its own token once the network was up, and a token starts the renewal timer
    StreamBearerRefresher.instance.stop();
    FlutterError.onError = previous;
  });

  testWidgets('the real room closes while a redial waits: the network coming back asks nothing and the provider says the room was closed', (tester) async {
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerSingleton<RoomHandlerBloc>(RoomHandlerBloc(enterRoomUC: EnterRoomUC(_Repo())));
    di.registerSingleton<DioFactory>(dio);
    EarlyStreamToken.resetForTest();
    RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '3');
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final previous = FlutterError.onError;
    FlutterError.onError = (_) {};
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 740),
      builder: (_, __) => MaterialApp(home: RoomScreen(userModel: MyDataModel.getInstance(), roomId: '55', ownerId: '9', isHost: false, isLocked: true)),
    ));
    await tester.pump();
    final room = tester.widget<UTDAudioRoom>(find.byType(UTDAudioRoom));

    const redialRequest = UTDTokenRequest(identity: '42', roomName: '55', roomOwnerId: '9', type: 'audio_room', role: 'audience', rejoin: true);

    Object? error;
    Object? errorWhenUp;
    var postsWhenClosed = 0;
    var postsAfter = 0;
    await tester.runAsync(() async {
      final call = room.tokenProvider!(redialRequest);
      unawaited(call.then((_) {}, onError: (Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      postsWhenClosed = dio.posts;
      RoomData.instance.utdController = null; // the room is closed: the controller is nulled on exit
      dio.networkUp = true;
      now = [ConnectivityResult.wifi];
      changes.add([ConnectivityResult.wifi]);
      try {
        await call.timeout(const Duration(seconds: 2));
      } catch (e) {
        error = e;
      }
      postsAfter = dio.posts;
      // and a redial of the closed room whose ask goes through (the network is up) is refused too: no token handed over, no renewal armed
      try {
        await room.tokenProvider!(redialRequest).timeout(const Duration(seconds: 2));
      } catch (e) {
        errorWhenUp = e;
      }
    });
    FlutterError.onError = previous;
    expect(errorWhenUp, isA<UTDTokenException>(), reason: 'a closed room takes no token even when the ask succeeds');
    expect(error, isA<UTDTokenException>(), reason: 'the redial of a closed room fails, it does not mint');
    expect(postsAfter, postsWhenClosed, reason: 'no POST for a room that is gone');
    FlutterError.onError = (_) {};
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
    StreamBearerRefresher.instance.stop();
    FlutterError.onError = previous;
  });
}
