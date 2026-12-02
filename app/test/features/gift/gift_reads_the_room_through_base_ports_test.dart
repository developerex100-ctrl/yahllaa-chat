import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/lucky_gift/presentation/controller/lucky_gift_service.dart';
import 'package:general/src/core/base/places.dart';
import 'support/gift_lucky_seats_support.dart';
import 'package:general/src/components/utd_stream/user_avatars.dart';
import 'package:general/src/features/lucky_gift/domain/use_case/send_lucky_gift_uc.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/lucky_gift/presentation/controller/lucky_gift_controller.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_manager/lucky_gift_anaimation_manager_bloc.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_manager/lucky_gift_anaimation_manager_event.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_manager/lucky_gift_anaimation_manager_state.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_users.dart';
import 'package:general/src/features/lucky_gift/presentation/banner_managers/manger_lucky_gift_banner/lucky_gift_banner_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:get_it/get_it.dart';

/// THE GIFT FEATURE ASKS THE BASE, NOT THE ROOM: where a recipient
/// sits, whether the room is being left, the viewer's coins and the recipients'
/// pictures all come from the base ports. These tests provide a fake port and
/// leave `RoomData` untouched, so a gift file that still reads the room gets
/// the empty answer and fails.
class _NoUc implements SendLuckyGiftUC {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Seats implements FakeSeats {
  _Seats({this.keys = const {}, this.seats = const [], this.grid});
  final Map<String, GlobalKey> keys;
  final List<({int index, String occupant})> seats;
  final ({List<List<int>> rows, double seatSize})? grid;

  @override
  GlobalKey? get hostAvatarKey => null;

  @override
  GlobalKey? get visitorsBarKey => null;

  @override
  GlobalKey? avatarKey(String userId) => keys[userId];

  @override
  List<({int index, String occupant})> occupiedSeats() => seats;

  @override
  ({List<List<int>> rows, double seatSize})? gridFor(double screenWidth) =>
      grid;
}

class _Coins {
  final ValueNotifier<String> coins = ValueNotifier<String>('4242');
  int refreshed = 0;

  PlaceEntry get entry => PlaceEntry(id: 'wallet', feature: 'wallet', data: {
        'coins': coins,
        'call': (Map<String, Object?> args) async {
          if (args['op'] == 'refresh') refreshed++;
          return <String, Object?>{};
        },
      });
}

class _Avatars implements UserAvatars {
  final cached = <int>[];
  final fetched = <List<int>>[];

  @override
  String? cachedImage(int userId) {
    cached.add(userId);
    return null;
  }

  @override
  Future<Map<int, String>> imagesByIds(List<int> userIds) async {
    fetched.add(userIds);
    return {for (final id in userIds) id: ''};
  }
}

class _Transport implements GiftTransport {
  _Transport(this.recipients);
  final List<GiftRecipient> recipients;
  final ValueNotifier<int> tick = ValueNotifier(0);

  @override
  Listenable get recipientsListenable => tick;
  @override
  List<GiftRecipient> currentRecipients() => recipients;
  @override
  int? seatOf(String userId) => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

LuckyGiftAnaimationManagerEvent _animate() => LuckyGiftAnaimationManagerEvent(
  image: 'x',
  index: const [-1],
  ids: const ['9'],
  reciverName: 'r',
  senderName: 's',
  giftNum: 1,
  giftPriceT: 1,
  totalWin: 0,
  senderImage: '',
  totalPk: 0,
  immediate: true,
);

void main() {
  setUp(() {
    final di = GetIt.instance;
    di.allowReassignment = true;
    di.registerSingleton<LuckyGiftBannerBloc>(
      LuckyGiftBannerBloc(sendLuckyGiftUc: _NoUc()),
    );
    di.registerSingleton<GiftSendBloc>(GiftSendBloc());
    di.registerSingleton<GiftBloc>(GiftBloc());
    di.registerSingleton<LuckyGiftAnaimationManagerBloc>(
        LuckyGiftAnaimationManagerBloc());
  });
  tearDown(() {
    Places.clear();
    UserAvatarSources.clear();
    Places.clearPlace('room.stage');
  });

  group('seats come from LuckySeatMaps', () {
    testWidgets('the exact seat avatar is found through avatarKey', (t) async {
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(key: key, width: 40, height: 40),
          ),
        ),
      );
      fillLuckySeats(_Seats(keys: {'7': key}));

      final pos = LuckyGiftController.instance.getSeatPosition('7');

      expect(
        pos,
        isNotNull,
        reason: 'the port knows the seat, the room does not',
      );
      expect(pos!.x, closeTo(20, 0.5));
      expect(LuckyGiftController.instance.getSeatPosition('8'), isNull);
    });

    testWidgets('without the avatar, occupiedSeats + gridFor aim the flight', (
      t,
    ) async {
      await t.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(400, 800),
          builder: (_, __) => const MaterialApp(home: SizedBox()),
        ),
      );
      fillLuckySeats(
        _Seats(
          seats: [(index: 1, occupant: '55')],
          grid: (
            rows: [
              [0, 1],
            ],
            seatSize: 50,
          ),
        ),
      );

      final r = LuckyGiftController.instance.resolveSeat(
        '55',
        seatIndex: -1,
        slot: 0,
        totalSlots: 1,
      );

      expect(
        r.source,
        SeatResolveSource.geometryEstimated,
        reason: 'index recovered from occupiedSeats, cell from gridFor',
      );
    });
  });

  group('ending comes from the host', () {
    PlaceEntry host({required bool Function() ending, void Function(Map<String, dynamic>)? broadcast}) => PlaceEntry(
          id: 'host',
          data: {'ending': ending, if (broadcast != null) 'broadcast': broadcast},
        );

    test('while the host is being left the animation is dropped', () async {
      Places.register('lucky_gift.host', host(ending: () => true));
      final bloc = LuckyGiftAnaimationManagerBloc();
      final states = <LuckyGiftAnaimationManagerState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(_animate());
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(states, isEmpty);
      await sub.cancel();
      await bloc.close();
    });

    test('ending the lucky session tells the host only while it is open', () async {
      final sent = <Map<String, dynamic>>[];
      var ending = true;
      Places.register('lucky_gift.host', host(ending: () => ending, broadcast: sent.add));

      await LuckyGiftService.instance.endAllLuckyGift();
      expect(sent, isEmpty, reason: 'the host is being left: nobody to tell');

      ending = false;
      await LuckyGiftService.instance.endAllLuckyGift();
      expect(sent.single['action'], LuckyGiftController.endLuckyGiftforReciver);
    });

    test('otherwise the same event animates', () async {
      Places.register('lucky_gift.host', host(ending: () => false));
      final bloc = LuckyGiftAnaimationManagerBloc();
      final states = <LuckyGiftAnaimationManagerState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(_animate());
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(states, isNotEmpty);
      await sub.cancel();
      await bloc.close();
    });
  });

  group('the sheet', () {
    testWidgets('shows and refreshes the balance of the wallet place', (t) async {
      final coins = _Coins();
      t.view.physicalSize = const Size(1600, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      Places.register('wallet.balance', coins.entry);
      await t.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(1600, 1200),
          builder:
              (_, __) => MaterialApp(
                home: Scaffold(
                  body: GiftBottomBar(
                    showData: true,
                    transport: _Transport(const []),
                    sizeFactor: 1,
                    containerBackgroundColor: Colors.black,
                    containerTopPadding: 0,
                    coinImageScale: 1,
                    rechargeTextColor: Colors.white,
                    showRechargeArrow: false,
                    rechargeArrowColor: Colors.white,
                    sendButtonBorderWidth: 0,
                    sendButtonBorderColor: Colors.white,
                    numberDropdownIconColor: Colors.white,
                    sendButtonGradientColors: const [Colors.red, Colors.blue],
                    sendButtonBorderRadius: 8,
                    dialogBackgroundColor: Colors.black,
                    dialogBorderColor: Colors.white,
                    selectionColor: Colors.white,
                    numberFormatPrefix: 'x',
                  ),
                ),
              ),
        ),
      );
      await t.pump();

      expect(coins.refreshed, 1);
      expect(find.text('4242'), findsOneWidget);
      coins.coins.value = '99';
      await t.pump();
      expect(find.text('99'), findsOneWidget);
    });

    testWidgets('asks UserAvatars for a recipient it has no picture of', (
      t,
    ) async {
      final avatars = _Avatars();
      UserAvatarSources.provide(avatars);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GiftUser(
              transport: _Transport(const [
                GiftRecipient(id: '77', name: 'Zed'),
              ]),
              containerHeight: 60,
              useModernLayout: true,
              selectedBorderColor: Colors.white,
              labelTextColor: Colors.white,
              seatNumberBackgroundColor: Colors.black,
              seatNumberTextColor: Colors.white,
              allButtonBackgroundColor: Colors.black,
              allButtonTextColor: Colors.white,
              allButtonBorderRadius: 4,
            ),
          ),
        ),
      );
      await t.pump();
      await t.pump();

      expect(avatars.cached, contains(77));
      expect(avatars.fetched, [
        [77],
      ]);
    });
  });
}
