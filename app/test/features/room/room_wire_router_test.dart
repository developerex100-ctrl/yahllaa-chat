import 'package:general/src/features/room/room_stage_places.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room_boom/room_boom_module.dart';
import 'package:general/src/features/charizma/presentation/charisma_places.dart';
import 'package:general/src/features/room_cinema/room_cinema_places.dart';
import 'package:general/src/features/special_message/presentation/special_message_wire.dart';
import 'package:general/src/features/room_pk/room_pk_places.dart';
import 'package:flutter/widgets.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/room_pk/presentation/pk_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/room/engine/room_wire_routes.dart';
import 'package:general/src/features/room/engine/shared_wire_routes.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/presentation/rtm_handler/room_wire_routes_impl.dart';

class _Spy implements RoomWireRouteHandler {
  final seen = <CategorizedMessage>[];
  final contexts = <BuildContext?>[];
  final tickers = <TickerProvider>[];
  @override
  void handle(CategorizedMessage message, BuildContext? context) {
    seen.add(message);
    contexts.add(context);
  }

  @override
  void updateTickerProvider(TickerProvider tickerProvider) =>
      tickers.add(tickerProvider);
}

final _addonRoutes = [roomPkWireRoute, roomCinemaWireRoute, charismaWireRoute, roomBoomWireRoute, specialMessageWireRoute];

/// app#360-5e: the realtime processor lives in room_core and knows no message
/// type; the features register the routes of the types they understand.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Spy spy;
  late RoomWireContext built;

  RoomMessageProcessor processor() => RoomMessageProcessor(
        roomId: '4021',
        userModelId: '42',
        isHost: true,
        tickerProvider: const TestVSync(),
      )..roomOwnerId = () => 7;

  setUp(() {
    spy = _Spy();
    roomWireRoutes.clear();
    roomWireRoutes.register(RoomWireRoute(
      id: 'spy',
      types: const {'spyType', 'otherSpyType'},
      create: (wire) {
        built = wire;
        return spy;
      },
    ));
  });
  tearDown(() {
    roomWireRoutes.clear();
    roomWireHandlers.clear();
  });

  Future<void> send(RoomMessageProcessor p, Map<String, dynamic> frame,
      {String? sender = 'someone'}) async {
    p.onDataMessage(frame, senderIdentity: sender);
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }

  test('a claimed type reaches the route with its payload, and who sent it',
      () async {
    final p = processor();
    addTearDown(p.dispose);

    await send(p, {
      'messageContent': {'message': 'spyType', 'x': 1}
    });
    await send(
        p,
        {
          'messageContent': {'message': 'otherSpyType'}
        },
        sender: null);

    expect(spy.seen.map((m) => m.messageType), ['spyType', 'otherSpyType']);
    expect(spy.seen[0].payload['messageContent']['x'], 1);
    expect(spy.seen[0].fromServer, isFalse);
    expect(spy.seen[1].fromServer, isTrue, reason: 'no sender = server frame');
  });

  test('the route handler is built for THIS room and this viewer', () {
    final p = processor();
    addTearDown(p.dispose);
    expect(built.roomId, '4021');
    expect(built.userModelId, '42');
    expect(built.isHost, isTrue);
  });

  test('a type no route claims goes to the wire handlers', () async {
    final got = <String>[];
    roomWireHandlers.register(RoomWireHandler(
      id: 'wireOnly',
      handle: (m) => got.add(m.type),
    ));
    final p = processor();
    addTearDown(p.dispose);

    await send(p, {
      'messageContent': {'message': 'wireOnly'}
    });

    expect(got, ['wireOnly']);
    expect(spy.seen, isEmpty);
  });

  test('a claimed type is NOT also given to a wire handler', () async {
    final got = <String>[];
    roomWireHandlers.register(RoomWireHandler(
      id: 'spyType',
      handle: (m) => got.add(m.type),
    ));
    final p = processor();
    addTearDown(p.dispose);

    await send(p, {
      'messageContent': {'message': 'spyType'}
    });

    expect(spy.seen, hasLength(1));
    expect(got, isEmpty);
  });

  test('with no routes at all the processor still serves the wire handlers',
      () async {
    roomWireRoutes.clear();
    final got = <String>[];
    roomWireHandlers.register(RoomWireHandler(
      id: 'anything',
      handle: (m) => got.add(m.type),
    ));
    final p = processor();
    addTearDown(p.dispose);

    await send(p, {
      'messageContent': {'message': 'anything'}
    });
    expect(got, ['anything']);
  });

  test('a new ticker reaches every route handler', () {
    final p = processor();
    addTearDown(p.dispose);
    const ticker = TestVSync();
    p.updateTickerProvider(ticker);
    expect(spy.tickers, [ticker]);
  });

  test('shared + audio room claim exactly the types the processor used to route',
      () {
    final claimed = {
      for (final r in [...sharedRoomWireRoutes, ...roomWireRouteTable, ..._addonRoutes]) ...r.types
    };
    for (final t in [
      'specialMessage', 'updateAdmins', 'LRC', 'isCommentsClosed',
      'chatTabsEnabled', 'roomPassword', 'lock_seat',
      'banRoom', 'deletedRoom', 'unableToUPMicrophone', 'unableToEnterRoom',
      'kickUserfromMic', 'banDevice', 'kickVisitorOut', 'banAdmin',
      'showPK', 'startPK', 'hidePK', 'updatePk', 'closePk',
      'youtube_url', 'stopVideo', 'playVideo', 'playVideoForOneUser',
      'endVideo', 'controllMusic', 'roomBoomStarted', 'roomBoomProgress',
      'roomBoomEnded', 'end_room_boom',
    ]) {
      expect(claimed.contains(t), isTrue, reason: t);
    }
    final all = [
      for (final r in [...sharedRoomWireRoutes, ...roomWireRouteTable, ..._addonRoutes]) ...r.types
    ];
    expect(all.length, claimed.length, reason: 'no type is claimed twice');
  });

  group('the audio seats PK is not changed by a live', () {
    CategorizedMessage score(int team1) => CategorizedMessage(
          messageType: PkController.updatePk,
          payload: {
            'messageContent': {
              'scoreTeam1': team1,
              'scoreTeam2': 2,
              'percentagepk_team1': '0.5',
              'percentagepk_team2': '0.5',
            }
          },
        );

    RoomWireRouteHandler pk() => roomPkWireRoute.create(RoomWireContext(
          roomId: '4021',
          userModelId: '42',
          isHost: true,
          tickerProvider: const TestVSync(),
        ));

    late RoomStateManager state;
    setUp(() async {
      await di.reset();
      state = RoomStateManager();
      di.registerSingleton<RoomStateManager>(state);
      registerRoomStagePlaces();
      PkController.scoreTeam1 = 0;
    });
    tearDown(() async {
      PkController.scoreTeam1 = 0;
      Places.clear();
      await di.reset();
    });

    test('in an audio room the PK frame updates the audio PK', () {
      state.stateNotifier.value = RoomStateType.audioActive;
      pk().handle(score(11), null);
      expect(PkController.scoreTeam1, 11);
    });

    test('while a live is the room, the same frame leaves the audio PK alone',
        () {
      state.stateNotifier.value = RoomStateType.videoActive;
      pk().handle(score(11), null);
      expect(PkController.scoreTeam1, 0);

      state.stateNotifier.value = RoomStateType.videoPiP;
      pk().handle(score(12), null);
      expect(PkController.scoreTeam1, 0);
    });
  });
}
