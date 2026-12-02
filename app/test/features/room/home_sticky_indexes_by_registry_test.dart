import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:general/src/features/room/room_params.dart';
import 'package:get_it/get_it.dart';

import 'home_tabs_registration.dart';

/// Never answers a page, and counts the pages asked for by their kind.
class _Never implements FetchRoomsUC {
  final Map<TypeGetRooms, int> asked = {};

  @override
  dynamic noSuchMethod(Invocation i) {
    final params = i.positionalArguments.first as RoomsParameterUC;
    final kind = params.type!;
    asked[kind] = (asked[kind] ?? 0) + 1;
    return Completer<Never>().future;
  }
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

class _Recording extends HomeBloc {
  _Recording(super.uc);
  final List<HomeEvent> seen = <HomeEvent>[];

  @override
  void onEvent(HomeEvent event) {
    seen.add(event);
    super.onEvent(event);
  }

  int friendsListeners() => seen.whereType<FriendsAddListenerEvent>().length;
}

/// The sticky home counts its strip from the registry: Popular, the other registered tabs (a list of another feature each), Friends, Multi-PK. Friends and
/// Multi-PK sit after however many of those there are (none, one, two - the Events tab open or closed), and what each tab asks for follows its place.
void main() {
  late _Recording bloc;
  late _Never pages;
  var onSelected = <String>[];

  HomeTabEntry other(String id, int order) => HomeTabEntry(
        id: id,
        order: order,
        feature: null,
        titleKey: 'Title $id',
        stickyTitleKey: 'Sticky $id',
        body: (context, args) => SizedBox(key: Key('body-$id'), height: 40),
        onSelected: () => onSelected.add(id),
      );

  Future<void> show(WidgetTester tester) async {
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exception is TestFailure) prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => MaterialApp(home: RoomsStickyHome(bloc: bloc))));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  TabController strip(WidgetTester tester) => tester.widgetList<TabBarView>(find.byType(TabBarView)).last.controller!;

  Future<void> go(WidgetTester tester, int index) async {
    strip(tester).animateTo(index);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  setUp(() {
    onSelected = <String>[];
    homeTabs.clear();
    homeTabs.register(roomsHomeTab);
    homeFeatureRows(closed: {'live', 'discover'});
    ConstantsManager.defaultScreen = '';
    RoomConfig.audioRoomsEnabled = true;
    pages = _Never();
    bloc = _Recording(pages);
    final di = GetIt.instance;
    di.registerSingleton<RoomsListRepository>(_Repo());
    di.registerSingleton<HomeBloc>(bloc);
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

  // the strip: how many other tabs are registered -> where Friends and Multi-PK sit
  for (final others in <List<String>>[
    const [],
    const ['zz_live'],
    const ['zz_live', 'zz_events'],
  ]) {
    final friends = 1 + others.length;
    final multiPk = 2 + others.length;

    testWidgets('${others.length} other tab(s): the strip has ${3 + others.length} pages, Friends at $friends and Multi-PK at $multiPk', (tester) async {
      for (var i = 0; i < others.length; i++) {
        homeTabs.register(other(others[i], 30 + i * 10));
      }
      await show(tester);

      expect(strip(tester).length, 3 + others.length);
      expect(find.byKey(const ValueKey('recommend-key')), findsOneWidget, reason: 'Popular is the first page');

      for (var i = 0; i < others.length; i++) {
        await go(tester, 1 + i);
        expect(find.byKey(Key('body-${others[i]}')), findsOneWidget, reason: '${others[i]} is page ${1 + i}');
        expect((pages.asked[TypeGetRooms.friends] ?? 0), 0, reason: 'an other tab never asks for the friends list');
      }

      await go(tester, friends);
      expect(find.byKey(const ValueKey('friends-key')), findsOneWidget, reason: 'Friends is page $friends');
      expect((pages.asked[TypeGetRooms.friends] ?? 0), 1, reason: 'landing on Friends asks for the friends list once');
      expect(bloc.friendsListeners(), 1, reason: 'and installs its scroll listener once');

      await go(tester, multiPk);
      expect(find.byKey(const ValueKey('multi-pk-key')), findsOneWidget, reason: 'Multi-PK is page $multiPk');
      expect((pages.asked[TypeGetRooms.friends] ?? 0), 1, reason: 'Multi-PK does not ask for the friends list');
    });

    testWidgets('${others.length} other tab(s): the other tabs are told when they are landed on by a pull to refresh, Friends is refreshed at $friends', (tester) async {
      for (var i = 0; i < others.length; i++) {
        homeTabs.register(other(others[i], 30 + i * 10));
      }
      await show(tester);

      for (var i = 0; i < others.length; i++) {
        await go(tester, 1 + i);
        await tester.fling(find.byKey(Key('body-${others[i]}')), const Offset(0, 500), 1000, warnIfMissed: false);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      }
      await go(tester, friends);
      final before = bloc.seen.whereType<FetchFriendsRoomsEvent>().where((e) => e.isFirstPage).length;
      await tester.fling(find.byKey(const ValueKey('friends-key')), const Offset(0, 500), 1000, warnIfMissed: false);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      final after = bloc.seen.whereType<FetchFriendsRoomsEvent>().where((e) => e.isFirstPage).length;
      expect(after - before, 1, reason: 'a pull on Friends (page $friends) refreshes the friends list, wherever that is');

      // Multi-PK is refreshed through the popular list, and does not touch the friends list
      await go(tester, multiPk);
      final popularBefore = bloc.seen.whereType<FetchPopularRoomsEvent>().where((e) => e.isFirstPage == true).length;
      await tester.fling(find.byKey(const ValueKey('multi-pk-key')), const Offset(0, 500), 1000, warnIfMissed: false);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(bloc.seen.whereType<FetchPopularRoomsEvent>().where((e) => e.isFirstPage == true).length - popularBefore, 1, reason: 'a pull on Multi-PK (page $multiPk) refreshes the popular list');
      expect(bloc.seen.whereType<FetchFriendsRoomsEvent>().where((e) => e.isFirstPage).length, after, reason: 'and not the friends list');
      for (final id in others) {
        expect(onSelected.where((s) => s == id).length, lessThanOrEqualTo(1), reason: '$id is selected at most by its own pull');
      }
    });
  }

  test('what each page of the strip pages follows its place, with the other tabs counted from the registry', () {
    for (var others = 0; others <= 3; others++) {
      expect(stickyPageAt(0, others), StickyPage.popular, reason: 'Popular is first ($others other)');
      for (var i = 1; i <= others; i++) {
        expect(stickyPageAt(i, others), StickyPage.other, reason: 'page $i is an other tab ($others other)');
      }
      expect(stickyPageAt(1 + others, others), StickyPage.friends, reason: 'Friends follows them ($others other)');
      expect(stickyPageAt(2 + others, others), StickyPage.popular, reason: 'Multi-PK pages the popular list ($others other)');
    }
  });
}
