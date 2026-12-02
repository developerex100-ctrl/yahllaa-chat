import '../gift/support/strip_queue.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/gift/gift_module.dart';
import 'package:general/src/features/gift/presentation/bloc/banners_bloc/banners_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/banners_bloc/banners_event.dart';
import 'package:general/src/features/gift/presentation/gift_session.dart';
import 'package:general/src/features/games_utd/banner/games_banner_slot.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Stack(children: [child]))),
    );

/// App wave5e #327: the room's game banner reads the banner on screen and
/// dismisses it through the base [StripQueue]; the gift feature provides both.
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('w5e327').path));
  tearDown(StripQueue.clear);

  group('AnnouncementQueue.current', () {
    test('stays empty with no provider and follows the provider after', () {
      expect(StripQueue.current.value, isNull);
      final shown = ValueNotifier<Map<String, dynamic>?>({'bannerType': 'game'});
      StripQueue.provide(enqueue: (_, __) {}, dismissCurrent: () {}, current: shown);
      expect(StripQueue.current.value, {'bannerType': 'game'});
      StripQueue.clear();
      expect(StripQueue.current.value, isNull);
    });
  });

  group('the gift feature provides the current banner', () {
    test('ShowingBannerStat follows the banner state only while somebody listens', () async {
      final di = GetIt.instance;
      if (!di.isRegistered<ShowBannersBloc>()) di.registerLazySingleton<ShowBannersBloc>(() => ShowBannersBloc());
      final stat = ShowingBannerStat();
      var changes = 0;
      void onChange() => changes++;

      expect(stat.following, isFalse);
      stat.addListener(onChange);
      expect(stat.following, isTrue);

      di<ShowBannersBloc>().add(const ShowBannerInAppEvent(bannerData: {'bannerType': 'game', '_seq': 1}));
      await Future<void>.delayed(Duration.zero);
      expect(changes, 1);
      expect(stat.value, {'bannerType': 'game', '_seq': 1});

      di<ShowBannersBloc>().add(const ShowBannerInAppEvent(bannerData: {'bannerType': 'game', '_seq': 2}));
      await Future<void>.delayed(Duration.zero);
      expect(changes, 2, reason: 'a different banner is a change');

      stat.removeListener(onChange);
      expect(stat.following, isFalse);
    });

    test('the gift module provides it with the queue', () {
      GiftModule().registerDependencies(GetIt.asNewInstance());
      expect(StripQueue.available, isTrue);
      expect(StripQueue.current, isA<ShowingBannerStat>());
    });
  });

  group('the games win banner slot', () {
    StripRenderer slot() => gamesWinBannerSlot;

    testWidgets('draws nothing when no banner is up or it is another kind, and does not throw without a gift feature', (tester) async {
      await tester.pumpWidget(_app(Builder(builder: (c) => slot().builder(c, const StripItem(id: 't', kind: 'k'), () {}))));
      expect(find.byType(Positioned), findsNothing);

      final shown = ValueNotifier<Map<String, dynamic>?>({'bannerType': 'lucky'});
      StripQueue.provide(enqueue: (_, __) {}, dismissCurrent: () {}, current: shown);
      await tester.pumpWidget(_app(Builder(builder: (c) => slot().builder(c, const StripItem(id: 't', kind: 'k'), () {}))));
      expect(find.byType(Positioned), findsNothing);
    });

    testWidgets('reacts to the provided banner turning into a game banner, and a banner that cannot play is dismissed through the queue', (tester) async {
      final shown = ValueNotifier<Map<String, dynamic>?>(null);
      var dismissed = 0;
      StripQueue.provide(enqueue: (_, __) {}, dismissCurrent: () => dismissed++, current: shown);
      await tester.pumpWidget(_app(Builder(builder: (c) => slot().builder(c, const StripItem(id: 't', kind: 'k'), () {}))));
      expect(find.byKey(const ValueKey('game_1')), findsNothing);

      shown.value = {'bannerType': 'game', '_seq': 1, 'uName': 'a', 'coins': '5'};
      await tester.pump();
      expect(find.byKey(const ValueKey('game_1')), findsOneWidget);

      // the banner loads its animation, plays it, and hands the queue on when
      // it ends: through the base queue.
      await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
      await tester.pump(const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 15));
      expect(dismissed, greaterThanOrEqualTo(1));
    });
  });

  test('the two room files no longer import the gift feature and the game banner dismisses through the queue', () {
    for (final f in [
      'lib/src/features/games_utd/banner/games_banner_slot.dart',
      'lib/src/features/games_utd/banner/normal_games_banner.dart',
    ]) {
      expect(File(f).readAsStringSync().contains('features/gift/'), isFalse, reason: f);
    }
    final games = File('lib/src/features/games_utd/banner/normal_games_banner.dart').readAsStringSync();
    expect("'strip.queue', 'dismiss'".allMatches(games).length, 2);
    expect(games.contains('ShowBannersBloc'), isFalse);
  });
}
