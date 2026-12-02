import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/broadcast_feed.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/live/presentation/home/live_home_body.dart';
import 'package:general/src/features/live/presentation/home/live_stream_list.dart';
import 'package:general/src/features/ranking/domain/use_cases/fetch_top_user_image_rank_uc.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/presentation/home/view/home_page.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:get_it/get_it.dart';

import 'home_tabs_registration.dart';

class _Never implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverMine implements FetchMyRoomDataUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverRank implements FetchTopUserImageRankUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverCarousel implements GetCarouselUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _MyData implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _UserData implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Repo implements RoomsListRepository {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Dio implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

/// Two broadcasts on air, already loaded.
class _OnAir extends Fake implements LiveStreamList {
  @override
  final ValueNotifier<BroadcastFeedState> state = ValueNotifier(
    const BroadcastFeedState(items: <Object>[
      <String, Object?>{'id': 1},
      <String, Object?>{'id': 2},
    ], request: RequestState.loaded),
  );
  @override
  final ValueNotifier<bool> paginating = ValueNotifier(false);
  @override
  Future<void> refresh() async {}
  @override
  Future<void> loadMore() async {}
}

/// 0ddb93c2b moved the home's lists to cards the look hands in (`HomeTabBodyArgs.buildCard`); the default home and the sticky home gave none, so the
/// Live tab (and the sticky Discover) drew nothing while the streams were on air. Both now ask for the base look's args (`baseHomeTabArgs`).
void main() {
  const marker = Key('home-card');

  setUp(() {
    homeTabs.clear();
    registerAllHomeTabs();
    RoomConfig.audioRoomsEnabled = true;
    liveEnabled.value = true;
    ConstantsManager.defaultScreen = '';
    Places.register(
      'home.card',
      PlaceEntry(id: 'test', data: {
        'base': (Object item, int index, VoidCallback onTap) => SizedBox(key: marker, height: 60, child: Text('card $index')),
      }),
    );
    final di = GetIt.instance;
    di.registerSingleton<LiveStreamList>(_OnAir());
    di.registerSingleton<RoomsListRepository>(_Repo());
    di.registerSingleton<HomeBloc>(HomeBloc(_Never()));
    di.registerSingleton<FetchMyRoomDataBloc>(FetchMyRoomDataBloc(fetchMyRoomDataUc: _NeverMine()));
    di.registerSingleton<FetchTopUserImageBloc>(FetchTopUserImageBloc(_NeverRank()));
    di.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: _NeverCarousel()));
    di.registerSingleton<DioFactory>(_Dio());
    di.registerSingleton<FetchUserDataBloc>(FetchUserDataBloc(_MyData(), _UserData()));
  });

  tearDown(() async {
    homeTabs.clear();
    Places.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = false;
    await GetIt.instance.reset();
  });

  Widget host(Widget home) => ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => MaterialApp(home: home));

  testWidgets('the default home shows the cards of the broadcasts on air in its Live tab', (tester) async {
    await tester.pumpWidget(host(const HomePage()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final pages = tester.widget<TabBarView>(find.byType(TabBarView));
    for (var i = 0; i < pages.children.length && find.byType(LiveHomeBody).evaluate().isEmpty; i++) {
      pages.controller!.animateTo(i);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    expect(find.byType(LiveHomeBody), findsOneWidget);
    expect(find.byKey(marker), findsNWidgets(2), reason: 'a card for each stream on air');
  });

  testWidgets('the sticky home shows the cards of the broadcasts on air in its Live tab', (tester) async {
    await tester.pumpWidget(host(RoomsStickyHome(bloc: GetIt.instance<HomeBloc>())));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // the sticky's own pages (Popular, Live, Friends, ...) are the innermost page view; the outer one is the parent tabs
    final sticky = tester.widgetList<TabBarView>(find.byType(TabBarView)).last;
    sticky.controller!.animateTo(1);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(LiveHomeBody), findsOneWidget);
    expect(find.byKey(marker), findsNWidgets(2), reason: 'a card for each stream on air');
  });

  testWidgets('the sticky home hands its Discover tab the base look args too', (tester) async {
    HomeTabBodyArgs? seen;
    final others = homeTabs.visible().where((e) => e.id != 'discover').toList();
    final real = homeTabs.visible().firstWhere((e) => e.id == 'discover');
    homeTabs.clear();
    for (final e in others) {
      homeTabs.register(e);
    }
    homeTabs.register(HomeTabEntry(
      id: 'discover',
      order: real.order,
      feature: real.feature,
      titleKey: real.titleKey,
      body: (context, args) {
        seen = args;
        return const SizedBox(key: Key('discover-spy'));
      },
    ));

    await tester.pumpWidget(host(RoomsStickyHome(bloc: GetIt.instance<HomeBloc>())));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    // the parent pages (Follow, Popular, Country, Discover) are the first page view in the tree
    final parent = tester.widgetList<TabBarView>(find.byType(TabBarView)).first;
    parent.controller!.animateTo(parent.children.length - 1);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byKey(const Key('discover-spy')), findsOneWidget);
    expect(seen, isNotNull);
    expect(seen!.buildCard, isNotNull, reason: 'the sticky Discover is given the base look, not bare args');
    expect(seen!.horizontalPadding, 10);
  });

  test('the base look hands the cards and the tab switch in one place', () {
    var switched = '';
    final args = baseHomeTabArgs(goToTab: (id) => switched = id);

    expect(args.buildCard, isNotNull);
    expect(args.horizontalPadding, 10);
    args.goToTab!('live');
    expect(switched, 'live');
  });
}
