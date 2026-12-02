import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/discover/discover_module.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/ranking/domain/use_cases/fetch_top_user_image_rank_uc.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/rooms_home_tabs.dart' show roomsHomeTab;
import 'package:general/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_page.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_tabs.dart';
import 'package:general/src/features/room/home_looks/header_tabs/header_tabs_home_page.dart';
import 'package:general/src/features/room/home_looks/chip_filters/chip_filters_home_page.dart';
import 'package:get_it/get_it.dart';

import 'home_tabs_registration.dart';

class _Never implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Mine implements FetchMyRoomDataUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Rank implements FetchTopUserImageRankUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Carousel implements GetCarouselUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Repo implements RoomsListRepository {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Dio implements DioFactory {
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

/// The rooms' homes (the themed shell and the sticky home) do not know the tab of another feature by name: the tabs besides their own come from the home
/// registry, by position, with their label from the tab itself. A made-up tab stands in for it here.
void main() {
  const fake = 'zz_fake_tab';
  const body = Key('zz-fake-body');

  setUp(() {
    homeTabs.clear();
    homeTabs.register(roomsHomeTab);
    DiscoverModule().registerDependencies(GetIt.instance);
    homeTabs.register(HomeTabEntry(
      id: fake,
      order: 30,
      feature: null,
      titleKey: 'ZZ Fake',
      stickyTitleKey: 'ZZ Fake sticky',
      body: (context, args) => const SizedBox(key: body, height: 40, child: Text('zz fake body')),
    ));
    homeFeatureRows(closed: {'live'});
    ConstantsManager.defaultScreen = '';
    RoomConfig.audioRoomsEnabled = true;
    final di = GetIt.instance;
    di.registerSingleton<RoomsListRepository>(_Repo());
    di.registerSingleton<HomeBloc>(HomeBloc(_Never()));
    di.registerSingleton<FetchMyRoomDataBloc>(FetchMyRoomDataBloc(fetchMyRoomDataUc: _Mine()));
    di.registerSingleton<FetchTopUserImageBloc>(FetchTopUserImageBloc(_Rank()));
    di.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: _Carousel()));
    di.registerSingleton<DioFactory>(_Dio());
    di.registerSingleton<FetchUserDataBloc>(FetchUserDataBloc(_MyData(), _UserData()));
  });

  tearDown(() async {
    homeTabs.clear();
    AppFeatures.reset();
    ConstantsManager.defaultScreen = '';
    RoomConfig.audioRoomsEnabled = false;
    await GetIt.instance.reset();
  });

  Widget host(Widget home) => ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => MaterialApp(home: home));

  test('the strip counts and places the made-up tab from the registry', () {
    expect(ThemedHomeTab.count, 4, reason: 'Related, Trending, the made-up tab, Discover');
    expect(ThemedHomeTab.indexOf(fake), 2);
    expect(ThemedHomeTab.discover, 3);
    expect(ThemedHomeTab.others.map((e) => e.id), [fake]);
    expect(ThemedHomePage.tabLabels.length, 4);
  });

  test('the label of the tab is the tab\'s own', () {
    expect(ThemedHomePage.tabLabels[2], 'ZZ Fake');
  });

  test('the panel\'s default screen can name that tab', () {
    ConstantsManager.defaultScreen = fake;
    expect(ThemedHomeTab.initial, 2);
    ConstantsManager.defaultScreen = 'not_a_tab';
    expect(ThemedHomeTab.initial, ThemedHomeTab.trending);
  });

  for (final skin in <String, Widget Function()>{
    'asri': () => const HeaderTabsHomePage(),
    'zujaji': () => const ChipFiltersHomePage(),
  }.entries) {
    testWidgets('${skin.key}: the made-up tab is drawn at its place in the strip', (tester) async {
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exception is TestFailure) prev?.call(d);
      };
      addTearDown(() => FlutterError.onError = prev);
      await tester.pumpWidget(host(skin.value()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final pages = tester.widgetList<TabBarView>(find.byType(TabBarView)).first;
      expect(pages.children.length, 4);
      expect(pages.controller!.length, 4, reason: 'the controller counts the made-up tab too');
      pages.controller!.animateTo(ThemedHomeTab.indexOf(fake));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byKey(body), findsOneWidget);
    });
  }

  testWidgets('the sticky home draws the made-up tab right after Popular, and Friends and Multi-PK move after it', (tester) async {
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exception is TestFailure) prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(host(RoomsStickyHome(bloc: GetIt.instance<HomeBloc>())));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final sticky = tester.widgetList<TabBarView>(find.byType(TabBarView)).last;
    expect(sticky.children.length, 4, reason: 'Popular, the made-up tab, Friends, Multi-PK');
    expect(sticky.controller!.length, 4, reason: 'the strip counts the made-up tab too');
    sticky.controller!.animateTo(1);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byKey(body), findsOneWidget);
  });

  test('the shell and the sticky home carry no tab name of another feature in their code', () {
    for (final f in [
      'lib/src/features/room/home_looks/shared/themed_home_page.dart',
      'lib/src/features/room/home_looks/shared/themed_home_tabs.dart',
      'lib/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart',
    ]) {
      final src = File(f).readAsStringSync();
      expect(RegExp('''['"]live['"]''').hasMatch(src), isFalse, reason: '$f names the live tab');
      expect(src.contains('ThemesStrings.live'), isFalse, reason: '$f names the live label');
    }
  });
}
