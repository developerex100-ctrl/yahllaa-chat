import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_frames.dart';
import 'package:general/src/features/room/presentation/component/room_header/rank_room/rank_widget.dart';
import 'package:general/src/features/room/presentation/room_ports_impl.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/room/room_rank.dart';
import 'package:general/src/features/room/room_scene.dart';

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: child))),
    );

/// Room Rank, the number beside the cup in the room header: the room owns it, and it follows every gift frame
/// (a lucky one too) whether or not the viewer's gift animation plays.
void main() {
  setUp(() {
    Places.clear();
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();
    MyDataModel.fromJson(const {'id': 42});
    roomRank.value = '1.2K';
    Places.register('gift.sent', roomGiftSentEntry);
  });

  tearDown(() {
    Places.clear();
    MyDataModel.getInstance().clearInstance();
    GiftController().normalGiftsToShow.clear();
    roomRank.value = null;
  });

  void closeAnimations() => Places.register(
        'gift.host',
        PlaceEntry(id: 'room', feature: 'voice_rooms', data: {'showGiftEffects': () => false}),
      );

  group('the figure follows the gift frames', () {
    test('a gift frame moves it while the viewer has the gift animation closed', () {
      closeAnimations();
      giftFrames.showGiftsFrame({
        'frame_id': 'f1',
        'send_id': 7,
        'receiver_id': ['8'],
        'showGift': 'a.svga',
        'type': 'svga',
        'userGiftTP': 100,
        'room_rank': '1.3K',
      });

      expect(roomRank.value, '1.3K');
      expect(GiftController().normalGiftsToShow, isEmpty, reason: 'the animation stayed closed');
    });

    test('a lucky frame that only brings the rank moves it and draws no gift', () {
      giftFrames.showGiftsFrame({'send_id': 7, 'room_rank': '2.5K'});

      expect(roomRank.value, '2.5K');
      expect(GiftController().normalGiftsToShow, isEmpty, reason: 'a frame with no gift has nothing to draw');
    });

    test('a frame that brings no rank leaves it where it was', () {
      giftFrames.showGiftsFrame({'frame_id': 'f2', 'send_id': 7, 'receiver_id': ['8'], 'userGiftTP': 5});

      expect(roomRank.value, '1.2K');
    });
  });

  group('the figure belongs to the room it was brought in', () {
    RoomSceneContext room(String id, String price) =>
        RoomSceneContext(roomId: id, ownerId: '9', isHost: false, extras: {'gift_price': price});

    setUp(() {
      roomSessionListeners.clear();
      roomSessionListeners.register(roomRankSession);
    });
    tearDown(roomSessionListeners.clear);

    test('a frame moves the room it came in, and the next room starts from its own figure', () {
      runRoomSessionListeners((hook) => hook.onEnter?.call(room('1', '800')));
      expect(roomRank.value, '800');

      giftFrames.showGiftsFrame({'send_id': 7, 'room_rank': '1.1K'});
      expect(roomRank.value, '1.1K');

      runRoomSessionListeners((hook) => hook.onEnter?.call(room('2', '30')));
      expect(roomRank.value, '30', reason: 'the other room shows its own figure, not the one the first room reached');
    });

    test('a room entered with none starts from none, and leaving clears it', () {
      runRoomSessionListeners((hook) => hook.onEnter?.call(room('1', '800')));
      runRoomSessionListeners((hook) => hook.onEnter?.call(room('2', '')));
      expect(roomRank.value, isNull);

      giftFrames.showGiftsFrame({'send_id': 7, 'room_rank': '5'});
      runRoomSessionListeners((hook) => hook.onExit?.call());
      expect(roomRank.value, isNull);
    });
  });

  group('the broadcast is as it was', () {
    setUpAll(() {
      final di = GetIt.instance;
      if (!di.isRegistered<GiftBloc>()) di.registerLazySingleton(() => GiftBloc());
    });

    test('a frame that carries the running total still reaches the gift total the broadcast header follows', () async {
      Places.register('gift.host', PlaceEntry(id: 'room', feature: 'voice_rooms', data: {'showGiftEffects': () => true}));
      final bloc = GetIt.instance<GiftBloc>();
      bloc.add(const UpdatePlaceGiftsPriceEvent(price: ''));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      giftFrames.showGiftsFrame({'frame_id': 'live-1', 'send_id': 7, 'receiver_id': ['8'], 'showGift': '', 'type': 'svga', 'gift_price': '7K'});
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(bloc.state.price, '7K');
    });

    test('a frame that only brings the room rank touches neither the queue nor the gift total', () async {
      Places.register('gift.host', PlaceEntry(id: 'room', feature: 'voice_rooms', data: {'showGiftEffects': () => true}));
      final bloc = GetIt.instance<GiftBloc>();
      bloc.add(const UpdatePlaceGiftsPriceEvent(price: '3K'));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      giftFrames.showGiftsFrame({'send_id': 7, 'room_rank': '9K'});
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(bloc.state.price, '3K');
      expect(roomRank.value, '9K');
    });
  });

  test('a frame whose room_rank is empty leaves the figure where it was', () {
    giftFrames.showGiftsFrame({'send_id': 7, 'room_rank': ''});
    expect(roomRank.value, '1.2K');
  });

  group('what the header draws', () {
    test('the room figure, then the entered one, then 0.0', () {
      expect(roomRankLabel('900', '5'), '900');
      expect(roomRankLabel(null, ' 77 '), '77');
      expect(roomRankLabel('null', 'null'), '0.0');
    });

    testWidgets('it draws the room figure and follows it', (tester) async {
      roomRank.value = '120';
      await tester.pumpWidget(_app(const RoomRankText(enteredWith: '5', size: 12, color: Colors.white)));
      expect(find.text(' 120'), findsOneWidget);

      roomRank.value = '340';
      await tester.pump();
      expect(find.text(' 340'), findsOneWidget);
    });
  });
}
