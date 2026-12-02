import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room_pk/room_pk_places.dart';
import 'package:flutter/widgets.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/wallet/balance/balance_store.dart';
import 'package:general/src/features/wallet/wallet_balance.dart';
import 'package:general/src/components/utd_stream/user_in_room_model.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room_pk/presentation/pk_functions.dart';
import 'package:general/src/features/room/presentation/room_composer_ports_impl.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_ports_impl.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';

/// The room is what answers the ports the gift, the message box and the live
/// stream ask: if the module stops registering one, the app does not crash, it
/// quietly stops (no PK score, no balance after a send, no special-message switch).
void main() {
  group('room_module registers what the other features rely on', () {
    final src = File('lib/src/features/room/room_module.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');

    for (final line in [
      // G5: without it the balance after a send and the PK scoring stop silently
      'Places.register(\'gift.sent\', roomGiftSentEntry)',
      // the message box
      'RoomUserRows.provide(roomUserRow)',
      // the lucky gift aims its animation at a seat through this place; the room fills it, the gift knows no room
      "'lucky.seats',",
      "id: 'room',",
    ]) {
      test(line, () => expect(src.contains(line), isTrue, reason: line));
    }

    // the room's gift places (gift.open_banner, the scene tool, overlays, session hooks, chat lines): without this call every gift test stays
    // green, the places are simply never filled and the gifts draw nothing in a room
    test('registerRoomGiftPlaces() is called by registerDependencies, the real registration of the module', () {
      final start = src.indexOf('void registerDependencies(GetIt di) {');
      expect(start, greaterThan(-1));
      final end = src.indexOf('\n  }\n', start);
      final called = src.substring(start, end).split('\n').any((l) => l.trim() == 'registerRoomGiftPlaces();');
      expect(called, isTrue,
          reason:'registerRoomGiftPlaces() is not in RoomModule.registerDependencies');
    });

    // entering a room asks the extra-data through this (the charisma), the bubble reads it here (the boom)
    for (final (file, line) in [
      ('lib/src/features/charizma/charizma_module.dart', 'RoomExtraDataRequests.provide('),
      ('lib/src/features/room_boom/room_boom_module.dart', 'roomExtraDataListeners.register(superBoomExtraData)'),
    ]) {
      test(line, () {
        final addon = File(file).readAsStringSync().replaceAll('\r\n', '\n');
        expect(addon.contains(line), isTrue, reason: '$file: $line');
      });
    }
  });

  group('onGiftSent (the room side of a sent gift, filled into gift.sent)', () {
    PlaceContext sent(List<String> receivers, int value, {String? coins}) =>
        PlaceContext({
          'receiverIds': receivers,
          'value': value,
          'myCoins': coins,
        });

    setUp(() {
      roomGiftScorerSlot.register(roomPkGiftScorer);
      PkController.isPK.value = false;
      PkController.scoreTeam1 = 0;
      PkController.scoreTeam2 = 0;
      RoomScreenState.seatAvatarIds.clear();
      RoomData.instance.myCoins.value = '';
    });
    tearDown(() {
      PkController.isPK.value = false;
      PkController.scoreTeam1 = 0;
      PkController.scoreTeam2 = 0;
      RoomScreenState.seatAvatarIds.clear();
      RoomData.instance.myCoins.value = '';
    });

    test('the room entry is filled under the gift.sent handle', () {
      expect(roomGiftSentEntry.get<void Function(PlaceContext)>('handle'),
          same(onGiftSent));
    });

    test('a gift to a seat scores that seat team, only while a PK runs', () {
      RoomScreenState.seatAvatarIds[1] = '7'; // seat 1 = team 1 (red)
      RoomScreenState.seatAvatarIds[3] = '8'; // seat 3 = team 2 (blue)

      onGiftSent(sent(['7'], 100));
      expect([PkController.scoreTeam1, PkController.scoreTeam2], [0, 0],
          reason: 'no PK running');

      PkController.isPK.value = true;
      onGiftSent(sent(['7'], 100));
      onGiftSent(sent(['8'], 40));
      onGiftSent(sent(['nobody'], 999));
      onGiftSent(sent(['7'], 0));

      expect(PkController.scoreTeam1, 100);
      expect(PkController.scoreTeam2, 40);
    });

    test('the balance a gift carries lands in the room coins the header reads',
        () {
      onGiftSent(sent(const [], 0, coins: '777'));
      expect(RoomData.instance.myCoins.value, '777');
    });

    test('the balance a gift carries is also taken as confirmed by the balance everybody reads', () {
      final store = BalanceStore(fetch: () async => const BalanceReading(coins: 500));
      Places.register(walletBalancePlace, walletBalanceEntry(() => store, onChanged: () {}));
      addTearDown(Places.clear);
      onGiftSent(sent(const [], 0, coins: '300'));
      expect(store.snapshot.value.coins, 300);
    });

    test('a gift without a balance leaves the room coins alone', () {
      RoomData.instance.myCoins.value = '5';
      onGiftSent(sent(['7'], 10));
      expect(RoomData.instance.myCoins.value, '5');
    });
  });

  group('roomUserRow without a user in the scene', () {
    test('draws an empty person, not a crash', () {
      expect(
        () => roomUserRow(
          _NoContext(),
          const RoomSceneContext(roomId: '1', ownerId: '2', isHost: false),
        ),
        returnsNormally,
      );
      expect(const UserInRoomModel().id, isNull);
    });
  });
}

class _NoContext extends Fake implements BuildContext {}
