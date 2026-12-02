import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_ports_impl.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/room.dart' show UTDRoomController, SeatState;
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' show UTDTokenDeniedException;

/// The room fills the base ports (seat map, coins, avatars, exit probe, banner
/// opener). Registering needs the whole DI graph, so the wiring is checked by
/// source shape and the adapters by behaviour.
void main() {
  test('room_module registers every port it provides', () {
    final s = File('lib/src/features/room/room_module.dart').readAsStringSync();
    for (final line in [
      'RoomSeatMaps.provide(const RoomSeatMapImpl())',
      'shareRoomCoins()',
      'UserAvatarSources.provide(const RoomUserAvatars())',
      'AppShellLayer.builder =',
      'RoomChannels.provide(const RoomChannelImpl())',
      'appRootWrappers.register(roomMiniPopScope)',
    ]) {
      expect(s.contains(line), isTrue, reason: line);
    }
  });

  test('with no room open the seat map answers empty, never throws', () {
    const map = RoomSeatMapImpl();
    expect(map.occupiedSeats(), isEmpty);
    expect(map.gridFor(400), isNull);
    expect(map.avatarKey('7'), isNull);
  });

  test('the seat map hands out the keys the room screen registered', () {
    final key = GlobalKey();
    RoomScreenState.seatAvatarKeys['7'] = key;
    addTearDown(RoomScreenState.seatAvatarKeys.clear);
    expect(const RoomSeatMapImpl().avatarKey('7'), same(key));
  });

  group('the host avatar and the visitors bar', () {
    tearDown(() {
      RoomData.instance.room = EnterRoomModel();
      RoomScreenState.seatAvatarKeys.clear();
    });

    test('with no room open there is no host avatar', () {
      expect(const RoomSeatMapImpl().hostAvatarKey, isNull);
    });

    test('an owner seat that is not drawn answers null', () {
      RoomData.instance.room = EnterRoomModel(ownerId: 7);
      RoomScreenState.seatAvatarKeys['7'] = GlobalKey();

      expect(const RoomSeatMapImpl().hostAvatarKey, isNull);
    });

    testWidgets('the owner seat on screen answers its key', (tester) async {
      final key = GlobalKey();
      RoomData.instance.room = EnterRoomModel(ownerId: 7);
      RoomScreenState.seatAvatarKeys['7'] = key;
      RoomScreenState.seatAvatarKeys['8'] = GlobalKey();
      await tester.pumpWidget(SizedBox(key: key));

      expect(const RoomSeatMapImpl().hostAvatarKey, same(key));
    });

    test('an audio room draws no visitors bar', () {
      expect(const RoomSeatMapImpl().visitorsBarKey, isNull);
    });
  });

  group('seats and coins are read live from the room', () {
    tearDown(() {
      RoomData.instance.utdController = null;
      RoomData.instance.myCoins.value = '0';
    });

    test('occupiedSeats lists only the seats somebody sits on', () {
      final controller = UTDRoomController(tokenProvider: (_) async => throw const UTDTokenDeniedException());
      controller.seatController.seats.value = [
        SeatState(index: 0, occupantUserId: '11'),
        SeatState(index: 1),
        SeatState(index: 2, occupantUserId: ''),
        SeatState(index: 3, occupantUserId: '44'),
      ];
      RoomData.instance.utdController = controller;

      final seated = const RoomSeatMapImpl().occupiedSeats();

      expect(seated.map((e) => (e.index, e.occupant)).toList(),
          [(0, '11'), (3, '44')]);
    });

    test('an all-empty seat grid answers empty', () {
      final controller = UTDRoomController(tokenProvider: (_) async => throw const UTDTokenDeniedException());
      controller.seatController.seats.value = [
        SeatState(index: 0),
        SeatState(index: 1, occupantUserId: ''),
      ];
      RoomData.instance.utdController = controller;

      expect(const RoomSeatMapImpl().occupiedSeats(), isEmpty);
    });

    test("the coins the room is told reach the wallet balance as the server's own figure", () {
      final accepted = <Object?>[];
      Places.register(
        'wallet.balance',
        PlaceEntry(id: 'wallet', feature: 'wallet', data: {
          'call': (Map<String, Object?> args) async {
            if (args['op'] == 'accept') accepted.add(args['coins']);
            return <String, Object?>{};
          },
        }),
      );
      addTearDown(Places.clear);
      shareRoomCoins();
      shareRoomCoins();
      addTearDown(() => RoomData.instance.myCoins.removeListener(acceptRoomCoins));
      RoomData.instance.myCoins.value = '1250';
      RoomData.instance.myCoins.value = '900';

      expect(accepted, ['1250', '900'], reason: 'sharing twice listens once');
    });
  });

  group('the room tells the features which room opened', () {
    test('the scene carries the room and its gift price', () {
      final scene = enteredRoomScene(
          EnterRoomModel(id: 4021, ownerId: 7, giftPrice: '350'));

      expect(scene.roomId, '4021');
      expect(scene.ownerId, '7');
      expect(scene.isLive, isFalse);
      expect(scene.extras['gift_price'], '350');
    });

    test('the deferred cleanup waits on the features async hooks, not a sync call',
        () {
      final src = File(
              'lib/src/features/room/presentation/manager/room_cleanup_helper.dart')
          .readAsStringSync();
      expect(src.contains('unawaited(runRoomSessionCleanups())'), isTrue);
      expect(src.contains('hook.cleanup?.call()'), isFalse);
    });

    test('entering the room runs every onEnter hook', () {
      final src = File('lib/src/features/room/engine/room_entered.dart')
          .readAsStringSync();
      expect(src.contains('hook.onEnter?.call(enteredScene)'), isTrue);
    });
  });
}
