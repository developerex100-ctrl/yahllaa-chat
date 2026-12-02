// ignore_for_file: invalid_use_of_internal_member
// utd_audio_room_kit 4.0.2 / utd_stream_sdk 0.5.2. (1) A redial after a drop asks the provider with `rejoin: true`: the room fetches a fresh token from its
// server and never gives the one asked for at the tap again. (2) `onSeatLost` is said to the user, in words that follow the reason. (3) The kit says
// `reconnecting` from the first resume event of the media engine, and the room bar follows it at once (it used to wait about 45 s).
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/widgets/connection_bar.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_bloc.dart';
import 'package:general/src/features/room/engine/stream_token_service.dart';
import 'package:general/src/features/room/engine/use_case/enter_room_uc.dart';
import 'package:general/src/features/room/presentation/engine_state/room_reconnecting_banner.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'sdk_connectivity_channel.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';
import 'package:utd_stream_sdk/utd_stream_sdk.dart' as sdk;
import 'package:utd_media_client/utd_media_client.dart' show EventsEmitter, EventsListener, RoomEvent, RoomResumingEvent;

class _Repo extends Fake implements RoomCoreRepository {}

/// The server: every POST is counted and refused with a 503 (what matters is whether the room asked).
class _Dio extends Fake implements DioFactory {
  int posts = 0;

  /// The server answers 403 `user_banned` (the engine refused the mint because of who this is).
  bool ban = false;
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
  setUp(mockSdkConnectivityChannel);
  final di = GetIt.instance;
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('room_kit_402');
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

  late _Dio dio;
  late FlutterExceptionHandler? previous;

  Future<UTDAudioRoom> openRoom(WidgetTester tester) async {
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerSingleton<RoomHandlerBloc>(RoomHandlerBloc(enterRoomUC: EnterRoomUC(_Repo())));
    dio = _Dio();
    di.registerSingleton<DioFactory>(dio);
    EarlyStreamToken.resetForTest();
    RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '3');
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    previous = FlutterError.onError;
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = previous);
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
    return tester.widget<UTDAudioRoom>(find.byType(UTDAudioRoom));
  }

  const request = UTDTokenRequest(identity: '42', roomName: '55', roomOwnerId: '9', type: 'audio_room', role: 'audience');
  const redial = UTDTokenRequest(identity: '42', roomName: '55', roomOwnerId: '9', type: 'audio_room', role: 'audience', rejoin: true);

  Future<void> ask(UTDAudioRoom room, UTDTokenRequest r) async {
    try {
      await room.tokenProvider!(r);
    } catch (_) {}
  }

  testWidgets('a redial (rejoin) asks our server for a new token and leaves the early one alone; the first request still takes the early one', (tester) async {
    final room = await openRoom(tester);
    // what the tap left behind: a token already in flight for this room
    EarlyStreamToken.start('55', () async => const StreamTokenResult.failed());
    final before = dio.posts;

    await ask(room, request);
    final afterFirst = dio.posts;
    FlutterError.onError = previous;
    expect(afterFirst, before, reason: 'the first request takes the token asked for at the tap: no second fetch');
    FlutterError.onError = (_) {};

    EarlyStreamToken.start('55', () async => const StreamTokenResult.failed());
    await ask(room, redial);
    FlutterError.onError = previous;
    expect(dio.posts, greaterThan(afterFirst), reason: 'a redial after a drop must not be answered with the spent token of the tap: it fetches');
    expect(EarlyStreamToken.take<StreamTokenResult>('55'), isNotNull, reason: 'the early token was not consumed by the redial');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('a banned user whose kit redials (rejoin: true): the room asks our server, is told "banned", says so once and answers the kit with the final refusal', (tester) async {
    final room = await openRoom(tester);
    dio.ban = true;
    // the early token of the tap is a plain failure here; a redial never takes it, so it is the fetch that says "banned"
    EarlyStreamToken.start('55', () async => const StreamTokenResult.failed());
    final before = dio.posts;
    Object? refused;
    var answered = false;
    final back = find.text('Back to home');
    final call = room.tokenProvider!(redial);
    unawaited(call.then((_) => answered = true, onError: (Object e) {
      refused = e;
      answered = true;
    }));
    for (var t = 0; t < 80 && !answered; t++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
      if (back.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 600)); // the dialog animates in: tap when it is whole
        await tester.tap(back.first);
        await tester.pump(const Duration(milliseconds: 300));
      }
    }
    FlutterError.onError = previous;
    expect(dio.posts, before + 1, reason: 'a redial asks our server: the early token is not what answers it');
    expect(refused, isA<UTDTokenDeniedException>(), reason: 'the ban is final: the kit does not ask again and shows no dialog of its own');
    expect(EarlyStreamToken.take<StreamTokenResult>('55'), isNotNull, reason: 'the early token was left alone');
    FlutterError.onError = (_) {};
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
    FlutterError.onError = previous;
  });

  testWidgets('the kit tells the room the seat is gone: the user is told, in words that follow the reason', (tester) async {
    final room = await openRoom(tester);
    expect(room.onSeatLost, isNotNull);
    final lines = <String>[];
    final printer = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) => lines.add(message ?? '');

    room.onSeatLost!(UTDSeatLostReason.released, 2);
    await tester.pump(const Duration(milliseconds: 300));
    debugPrint = printer;
    FlutterError.onError = previous;
    // the release log says that the seat was lost, why and where, and nothing about who (no user id, no name)
    expect(lines.where((l) => l.contains('seat lost')).toList(), ['[ROOM_CONN] seat lost reason=released seat=2']);
    expect(find.textContaining('Your seat was released'), findsOneWidget);
    expect(find.textContaining('Someone else took your seat'), findsNothing);
    await tester.pump(const Duration(seconds: 10));

    FlutterError.onError = (_) {};
    room.onSeatLost!(UTDSeatLostReason.taken, 2);
    await tester.pump(const Duration(milliseconds: 300));
    FlutterError.onError = previous;
    expect(find.textContaining('Someone else took your seat'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('the first resume event of the media engine puts the room bar up at once, and the app-wide strip goes down with it', (tester) async {
    await tester.runAsync(() async {});
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = UTDRoomController(tokenProvider: (r) async => UTDTokenResponse(token: 't', url: 'wss://x', roomName: '55'));
    final emitter = EventsEmitter<RoomEvent>();
    c.session.connectionState.value = sdk.UTDConnectionState.connected;
    c.session.debugWire(EventsListener<RoomEvent>(emitter));
    final net = StreamController<bool>.broadcast();
    addTearDown(net.close);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 740),
      builder: (_, __) => MaterialApp(
        builder: (_, child) => ConnectionBarShell(connection: net.stream, initiallyConnected: true, child: child!),
        home: Scaffold(body: Stack(children: [RoomReconnectingBanner(controller: ValueNotifier<UTDRoomController?>(c), topOffset: () => 96)])),
      ),
    ));
    final banner = find.byKey(const ValueKey('room_reconnecting_banner'));
    final strip = find.byIcon(Icons.wifi_off);

    net.add(false);
    await tester.pump();
    await tester.pump();
    expect(banner, findsNothing);
    expect(strip, findsOneWidget, reason: 'offline, the engine has not said anything yet: the strip');

    emitter.emit(const RoomResumingEvent());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump();
    expect(c.connectionState.value, UTDConnectionState.reconnecting, reason: 'from the first resume attempt, not 45 s later');
    expect(banner, findsOneWidget);
    expect(strip, findsNothing);
    await emitter.dispose();
    c.dispose();
  });
}
