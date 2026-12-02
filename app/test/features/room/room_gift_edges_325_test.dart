import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_rank.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_event.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_manager/lucky_gift_anaimation_manager_event.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/gift/presentation/gift_session_place.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_manager/lucky_gift_anaimation_manager_bloc.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/component/room_header/rank_room/rank_widget.dart';
import 'package:get_it/get_it.dart';

class _SpyAlpha extends AlphaGiftManagerBloc {
  final List<Object> seen = [];
  @override
  void onEvent(AlphaGiftManagerEvent event) {
    seen.add(event);
    super.onEvent(event);
  }
}

class _SpyGift extends GiftBloc {
  final List<Object> seen = [];
  @override
  void onEvent(GiftEvent event) {
    seen.add(event);
    super.onEvent(event);
  }
}

class _SpyLuckyAnim extends LuckyGiftAnaimationManagerBloc {
  final List<Object> seen = [];
  @override
  void onEvent(BaseLuckyGiftAnaimationManagerEvent event) {
    seen.add(event);
    super.onEvent(event);
  }
}

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: child))),
    );

String _src(String path) => File(path).readAsStringSync();

/// App wave5e #325: the rank widget's gift total, the entrance banner and the
/// exit panel's minimize reach the gift feature through the base ports and
/// no longer import it.
void main() {
  tearDown(() {
    Places.clear();
    roomSessionListeners.clear();
  });

  group('Room Rank (rank widget)', () {
    tearDown(() => roomRank.value = null);

    testWidgets('shows the figure the room keeps and follows it', (tester) async {
      roomRank.value = '120';
      await tester.pumpWidget(_app(const RoomRankText(enteredWith: '5', size: 12, color: Colors.white)));
      expect(find.text(' 120'), findsOneWidget);

      roomRank.value = '340';
      await tester.pump();
      expect(find.text(' 340'), findsOneWidget);
    });

    testWidgets('before the room has one it shows the figure the room was entered with, then 0.0, and does not throw', (tester) async {
      await tester.pumpWidget(_app(const RoomRankText(enteredWith: ' 77 ', size: 12, color: Colors.white)));
      expect(find.text(' 77'), findsOneWidget);
      await tester.pumpWidget(_app(const RoomRankText(enteredWith: 'null', size: 12, color: Colors.white)));
      expect(find.text(' 0.0'), findsOneWidget);
    });

    testWidgets('the rank widget draws the room own figure and then the one a gift brought', (tester) async {
      await tester.pumpWidget(_app(RankWidget(roomEntity: EnterRoomModel(giftPrice: '4321'))));
      expect(find.text(' 4321'), findsOneWidget);

      roomRank.value = '99';
      await tester.pump();
      expect(find.text(' 99'), findsOneWidget);
    });
  });

  group('minimizing the room', () {
    test('the room runs the session hooks and a build with none does nothing', () {
      roomSessionListeners.clear();
      runRoomSessionListeners((hook) => hook.onMinimize?.call());

      var minimized = 0;
      roomSessionListeners.register(RoomSessionListener(id: 'fake', onMinimize: () => minimized++));
      runRoomSessionListeners((hook) => hook.onMinimize?.call());
      expect(minimized, 1);
    });

    test('the gift feature stops its effects and drops the queued gifts on minimize', () async {
      final di = GetIt.instance;
      final gift = _SpyGift();
      final alpha = _SpyAlpha();
      final lucky = _SpyLuckyAnim();
      if (di.isRegistered<GiftBloc>()) await di.unregister<GiftBloc>();
      if (di.isRegistered<AlphaGiftManagerBloc>()) await di.unregister<AlphaGiftManagerBloc>();
      if (di.isRegistered<LuckyGiftAnaimationManagerBloc>()) await di.unregister<LuckyGiftAnaimationManagerBloc>();
      di
        ..registerSingleton<GiftBloc>(gift)
        ..registerSingleton<AlphaGiftManagerBloc>(alpha)
        ..registerSingleton<LuckyGiftAnaimationManagerBloc>(lucky);
      Places.register('gift.session', giftSessionEntry);
      expect(roomGiftSession.data['onMinimize'], isNotNull);
      GiftController().normalGiftsToShow.add({'id': 1});

      roomGiftSession.get<void Function()>('onMinimize')!();

      expect(GiftController().normalGiftsToShow, isEmpty);
      expect(gift.seen.whereType<ShowGiftsEvent>(), hasLength(1), reason: 'the gift on screen is hidden');
      expect(alpha.seen.whereType<EndAlphaGift>(), hasLength(1), reason: 'the alpha player is ended');
      expect(lucky.seen, isEmpty, reason: 'the gift session no longer touches the lucky animation: the lucky gifts add-on owns that hook');
      final hook = File('lib/src/features/lucky_gift/presentation/lucky_gift_session.dart').readAsStringSync();
      expect(hook.contains('LuckyGiftService.instance.endAllLuckyGift();'), isTrue);
      expect(hook.contains('InitLuckyGiftAnaimationManagerEvent'), isTrue);
    });
  });

  test('the three room files no longer import the gift feature', () {
    for (final f in [
      'lib/src/features/room/presentation/component/room_header/rank_room/rank_widget.dart',
      'lib/src/features/room/engine/show_entro_widget.dart',
      'lib/src/features/room/presentation/component/room_header/exit_room/exit_panel.dart',
    ]) {
      expect(_src(f).contains('features/gift/'), isFalse, reason: f);
    }
    expect(_src('lib/src/features/room/presentation/component/room_header/exit_room/exit_panel.dart')
        .contains('hook.onMinimize?.call()'), isTrue);
  });
}
