import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/banners_bloc/banners_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_frames.dart';
import 'package:general/src/features/gift/presentation/gift_session_place.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_gift_frames.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_gift_session_place.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/room/presentation/room_ports_impl.dart';
import 'package:general/src/features/room/room_stage_places.dart';

/// The room's side of the gifts: it imports no gift class, so everything goes through the `gift.session`
/// and `lucky_gift.session` places the gifts fill and the `gift.host` / `lucky_gift.host` places the room fills.
void main() {
  setUpAll(() {
    final di = GetIt.instance;
    if (!di.isRegistered<GiftBloc>()) di.registerLazySingleton(() => GiftBloc());
    if (!di.isRegistered<AlphaGiftManagerBloc>()) di.registerLazySingleton(() => AlphaGiftManagerBloc());
    if (!di.isRegistered<ShowBannersBloc>()) di.registerLazySingleton<ShowBannersBloc>(() => ShowBannersBloc());
    if (!di.isRegistered<GiftSendBloc>()) di.registerLazySingleton(() => GiftSendBloc());
    if (!di.isRegistered<FetchGiftBloc>()) di.registerLazySingleton<FetchGiftBloc>(() => throw StateError('never built here'));
  });

  setUp(() {
    Places.clear();
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();
    MyDataModel.fromJson(const {'id': 42});
    registerRoomGiftPlaces();
  });

  tearDown(() {
    Places.clear();
    MyDataModel.getInstance().clearInstance();
    GiftController().normalGiftsToShow.clear();
  });

  void installGifts() {
    Places.register('gift.session', giftSessionEntry);
    Places.register('lucky_gift.session', luckyGiftSessionEntry);
  }

  void sendFrame(String type, Map<String, dynamic> data) => Places.entries('room.scene.wire')
      .firstWhere((e) => e.id == type)
      .get<void Function(Map<String, Object?>)>('handle')!({'type': type, 'data': data});

  group('what the room registers', () {
    test('the gift entries sit in the room places under the gift feature, the add-on ones under lucky', () {
      List<String> ids(String place, String feature) =>
          [for (final e in Places.entries(place)) if (e.feature == feature) e.id];

      expect(ids('room.scene.overlay', 'gift'), ['gift']);
      expect(ids('room.scene.overlay', 'lucky'), ['gift_lucky_layers', 'gift_lucky_win']);
      expect(ids('room.scene.header', 'gift'), ['gift_total']);
      expect(ids('room.scene.tool', 'gift'), ['gift']);
      expect(ids('room.scene.chat_line', 'gift'), ['gift_chat_line']);
      expect(ids('room.scene.chat_line', 'lucky'), ['lucky_gift_winner']);
      expect(ids('room.scene.session', 'gift'), ['gift']);
      expect(ids('room.scene.session', 'lucky'), ['lucky']);
      expect(ids('room.stats', 'gift'), ['gift_total']);
    });

    test('the lucky layers sit above the gift animations and below the win celebration', () {
      expect(roomLuckyLayersOverlay.order, greaterThan(roomGiftOverlay.order));
      expect(roomLuckyLayersOverlay.order, lessThan(roomLuckyWinOverlay.order));
    });

    test('registering twice keeps one of each', () {
      registerRoomGiftPlaces();
      expect(Places.entries('room.scene.wire').length, giftWireTypes.length + luckyWireTypes.length);
      expect(Places.entries('room.scene.session').length, 2);
    });

    test('the wire types the room hands over are exactly the ones the gifts handle', () {
      expect(giftWireTypes.toSet(), giftFrames.handlers.keys.toSet());
      expect(luckyWireTypes.toSet(), luckyGiftFrames.handlers.keys.toSet());
      expect(Places.entries('room.scene.wire').where((e) => e.feature == 'gift').map((e) => e.id).toSet(), giftWireTypes.toSet());
      expect(Places.entries('room.scene.wire').where((e) => e.feature == 'lucky').map((e) => e.id).toSet(), luckyWireTypes.toSet());
    });

    test('the room answers the gifts and the add-on', () {
      expect(Places.entries('gift.host'), [roomGiftHostEntry]);
      expect(Places.entries('lucky_gift.host'), [roomLuckyHostEntry]);
      expect(Places.entries('gift.open_banner'), [roomOpenBannerEntry]);
      expect(Places.entries('lucky_gift.open_banner'), [roomOpenBannerEntry]);
    });
  });

  group('without the gifts installed the room draws nothing and nothing throws', () {
    test('overlays, header, total, and chat line', () {
      final context = _FakeContext();
      Widget? built(PlaceEntry e, [Map<String, Object?> scene = const {}]) =>
          (e.data['builder'] as Widget Function(BuildContext, Map<String, Object?>))(context, scene);
      expect(built(roomGiftOverlay), isA<SizedBox>());
      expect(built(roomGiftTotalHeaderItem), isA<SizedBox>());
      expect(built(roomLuckyWinOverlay), isA<SizedBox>());
      expect(built(roomLuckyLayersOverlay), isA<SizedBox>());
      final line = roomGiftChatLine.data['builder'] as Widget? Function(BuildContext, Map<String, Object?>, double);
      expect(line(context, {'data': {'text': 'hello'}}, 12), isNull);
      expect(roomGiftTotalStat.get<ValueListenable<String?>>('value')!.value, isNull);
    });

    test('the session hooks and the wire frames', () {
      roomGiftSession.get<void Function()>('onExit')!();
      roomGiftSession.get<void Function()>('onMinimize')!();
      enterRoomGifts({'extras': <String, Object?>{'gift_price': '5'}});
      sendFrame('showGifts', {'frame_id': 'a'});
      sendFrame('showLuckyGiftAnimation', {'giftNum': 1});
      expect(roomLuckySession.get<Future<void> Function()>('endSession')!(), completes);
    });
  });

  group('with the gifts installed', () {
    setUp(installGifts);

    test('leaving the room clears the queued gifts and the self-heal memory; tearing down forgets the sheet', () {
      GiftController().normalGiftsToShow.add({'id': 1});
      expect(GiftSelfHeal.instance.claim('f1'), isTrue);

      roomGiftSession.get<void Function()>('onExit')!();
      expect(GiftController().normalGiftsToShow, isEmpty);
      expect(GiftSelfHeal.instance.claim('f1'), isTrue, reason: 'a new session starts with no spent frames');

      GiftController().userIntroData['user_name_intro'] = 'someone';
      roomGiftSession.get<void Function()>('cleanup')!();
      expect(GiftController().userIntroData['user_name_intro'], '');
    });

    test('entering the room starts the total from the price the room handed over; none, no change', () async {
      final bloc = GetIt.instance<GiftBloc>();
      enterRoomGifts({'extras': <String, Object?>{'gift_price': '350'}});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(bloc.state.price, '350');

      enterRoomGifts({'extras': <String, Object?>{}});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(bloc.state.price, '350');
    });

    test('the gift total mirror follows the gifts total and lets go when nobody listens', () async {
      final mirror = roomGiftTotalStat.get<ValueListenable<String?>>('value')!;
      var ticks = 0;
      void tick() => ticks++;
      mirror.addListener(tick);
      GetIt.instance<GiftBloc>().add(const UpdatePlaceGiftsPriceEvent(price: '777'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(mirror.value, '777');
      expect(ticks, greaterThan(0));

      mirror.removeListener(tick);
      expect(giftTotalStat.following, isFalse);
    });

    test('the bottom-bar tool and the chat line are the gifts', () {
      final line = roomGiftChatLine.data['builder'] as Widget? Function(BuildContext, Map<String, Object?>, double);
      expect(line(_FakeContext(), {'data': {'text': 'hello'}}, 12), isNull, reason: 'an ordinary comment takes the ordinary path');
      expect(line(_FakeContext(), {'data': {'text': '2 x ارسل هدية قيمتها 80 الى Sara'}}, 12), isNotNull);
      expect(roomGiftBottomBarTool.data['placement'], 'bottomBar');
    });

    test('closing the lucky switch hides only the add-on entries (the feature key is what the table reads)', () {
      expect(roomLuckySession.feature, 'lucky');
      expect(roomLuckySession.order, greaterThan(roomGiftSession.order));
      expect(roomLuckySession.data['endSession'], isNotNull);
      expect(roomLuckySession.data['onMinimize'], isNotNull);
      expect(roomLuckySession.data['onScreenClosed'], isNotNull);
    });
  });

  group('the wire', () {
    setUp(installGifts);

    final announced = <PlaceContext>[];
    setUp(() {
      announced.clear();
      Places.register(giftSentPlace, PlaceEntry(id: 'recorder', data: {'handle': announced.add}));
    });

    test('a frame that lands while the room is being left does nothing', () {
      Places.register('room.stage', PlaceEntry(id: 'room', feature: roomFeatureSlug, data: {'exiting': () => true}));
      sendFrame('showGifts', {'frame_id': 'x-1', 'send_id': '42', 'coins': '5', 'receiver_id': [3], 'userGiftTP': 50});
      expect(announced, isEmpty);
    });

    test('otherwise it reaches the gifts, once even when delivered twice', () {
      Places.register('room.stage', PlaceEntry(id: 'room', feature: roomFeatureSlug, data: {'exiting': () => false}));
      final frame = {'frame_id': 'pk-1', 'send_id': '7', 'receiver_id': [3, 4], 'userGiftTP': 50};
      sendFrame('showGifts', frame);
      sendFrame('showGifts', frame);
      expect(announced, hasLength(1));
      expect(announced.single.get<List<String>>('receiverIds'), ['3', '4']);
    });

    test('the lucky frames are dropped while the room is being left', () {
      Places.register('room.stage', PlaceEntry(id: 'room', feature: roomFeatureSlug, data: {'exiting': () => true}));
      final counted = <PlaceContext>[];
      Places.register(luckyCountedPlace, PlaceEntry(id: 'c', data: {'handle': counted.add}));
      sendFrame('showLuckyGiftAnimation', {
        'giftPrice': '1', 'senderId': '7', 'giftNum': 3, 'giftPriceT': 30, 'receiversId': ['5'], 'seatIndex': [1],
        'giftImage': 'g.png', 'reciver': 'r', 'senderName': 's', 'senderImage': 's.png', 'totalWin': 0, 'totalPk': 0,
      });
      expect(counted, isEmpty);
    });
  });

  group('what a sent gift changes in the room: its level', () {
    late List<String> levels;

    setUp(() {
      levels = <String>[];
      Places.register(
        'levels.refresh',
        PlaceEntry(id: 'levels', data: {
          'call': (Map<String, Object?> args) async {
            if (args['what'] == 'page') levels.add('page');
            return <String, Object?>{};
          },
        }),
      );
    });

    PlaceContext sent() => const PlaceContext({'receiverIds': <String>['3'], 'value': 5});

    test('a gift reaching MY room refreshes my levels, whoever sent it', () {
      Places.register('room.stage', PlaceEntry(id: 'room', feature: roomFeatureSlug, data: {'currentRoomOwnerId': () => '42'}));
      onGiftSent(sent());
      expect(levels, ['page']);
    });

    test('a gift in someone else room does not', () {
      Places.register('room.stage', PlaceEntry(id: 'room', feature: roomFeatureSlug, data: {'currentRoomOwnerId': () => '7'}));
      onGiftSent(sent());
      expect(levels, isEmpty);
    });

    test('with no room open nothing is asked', () {
      onGiftSent(sent());
      expect(levels, isEmpty);
    });
  });

  group('what the room answers', () {
    test('the gift effects and the banner are wanted unless the viewer turned them off', () {
      expect(roomGiftHostEntry.get<bool Function()>('showGiftEffects')!(), isTrue);
      expect(roomGiftHostEntry.get<bool Function()>('showAnnouncements')!(), isTrue);
    });

    test('the room shows no gift effects when the viewer turned them off, and no banner when he turned the banner off, each on its own', () {
      MyDataModel.fromJson(const {'id': 42, 'change_room_effect': {'show_git': false, 'show_announcement': true}});
      expect(roomGiftHostEntry.get<bool Function()>('showGiftEffects')!(), isFalse);
      expect(roomGiftHostEntry.get<bool Function()>('showAnnouncements')!(), isTrue);

      MyDataModel.fromJson(const {'id': 42, 'change_room_effect': {'show_git': true, 'show_announcement': false}});
      expect(roomGiftHostEntry.get<bool Function()>('showGiftEffects')!(), isTrue);
      expect(roomGiftHostEntry.get<bool Function()>('showAnnouncements')!(), isFalse);
    });

    test('ending and the host screen follow the room stage', () {
      expect(roomGiftHostEntry.get<bool Function()>('ending')!(), isFalse);
      Places.register('room.stage', PlaceEntry(id: 'room', feature: roomFeatureSlug, data: {'exiting': () => true, 'onStageRoute': () => true}));
      expect(roomGiftHostEntry.get<bool Function()>('ending')!(), isTrue);
      expect(roomGiftHostEntry.get<bool Function()>('onHostScreen')!(), isTrue);
      expect(roomLuckyHostEntry.get<bool Function()>('ending')!(), isTrue);
    });

    test('the lucky broadcast and chat go to the room channel', () {
      final frames = <Map<String, dynamic>>[];
      final lines = <(String, Map<String, dynamic>?)>[];
      Places.register(
        'room.channel',
        PlaceEntry(id: 'room', data: {
          'sendRoomData': (Map<String, dynamic> d) => frames.add(d),
          'sendChat': (String t, Map<String, dynamic>? d) => lines.add((t, d)),
        }),
      );
      roomLuckyHostEntry.get<void Function(Map<String, dynamic>)>('broadcast')!({'action': 'x'});
      roomLuckyHostEntry.get<void Function(String, Map<String, dynamic>?)>('sendChat')!('lucky_gift_winner', {'a': 1});
      expect(frames.single, {'action': 'x'});
      expect(lines.single.$1, 'lucky_gift_winner');
    });
  });
}

class _FakeContext extends Fake implements BuildContext {}
