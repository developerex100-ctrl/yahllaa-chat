import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/constants/extensions.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/ranking/domain/use_cases/fetch_top_user_image_rank_uc.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/room/room_params.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_tabs.dart';
import 'package:general/src/features/room/home_looks/header_tabs/header_tabs_home_page.dart';
import 'package:general/src/features/room/home_looks/chip_filters/chip_filters_home_page.dart';
import 'package:get_it/get_it.dart';

import 'home_tabs_registration.dart';

/// Answers every page of rooms at once and counts what was asked of the follow list.
class _Repo implements RoomsListRepository {
  int followPages = 0;

  /// true: the first page never comes back (a slow network); [failNext]: the next page comes back as a failure
  bool hang = false;
  bool failNext = false;

  @override
  ResultFuture<BaseResponse<List<RoomModel>>> fetchRooms({required RoomsParameterUC params}) async {
    if (params.type == TypeGetRooms.following) followPages++;
    if (hang) return Completer<Either<NetworkExceptions, BaseResponse<List<RoomModel>>>>().future;
    if (failNext) {
      failNext = false;
      return const Left(NetworkExceptions());
    }
    return const Right(BaseResponse<List<RoomModel>>(
      success: true,
      message: '',
      paginates: PaginatesModel(currentPage: 1, lastPage: 1),
      data: <RoomModel>[RoomModel(id: 1), RoomModel(id: 2)],
    ));
  }

  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Recording extends HomeBloc {
  _Recording(super.uc);
  final List<HomeEvent> seen = <HomeEvent>[];

  @override
  void onEvent(HomeEvent event) {
    seen.add(event);
    super.onEvent(event);
  }

  int count<T extends HomeEvent>() => seen.whereType<T>().length;

  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void put(HomeState s) => emit(s);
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

class _Dio implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

/// The Follow slice of [HomeBloc] (its first page and its scroll listener) has ONE owner in the themed home: the page. asri's Related body used to own it
/// from its own initState while zujaji's page did, behind a `pageOwnsFollowSlice` flag; whichever owner a look had, a second one would have fetched
/// twice. Now both bodies only draw it, so a look that is only a view (header tabs, chip filters) cannot double the fetch.
void main() {
  late _Repo repo;
  late _Recording bloc;

  setUp(() {
    homeTabs.clear();
    registerAllHomeTabs();
    RoomConfig.audioRoomsEnabled = true;
    liveEnabled.value = true;
    ConstantsManager.defaultScreen = '';
    repo = _Repo();
    bloc = _Recording(FetchRoomsUC(repo));
    final di = GetIt.instance;
    di.registerSingleton<RoomsListRepository>(repo);
    di.registerSingleton<HomeBloc>(bloc);
    di.registerSingleton<FetchMyRoomDataBloc>(FetchMyRoomDataBloc(fetchMyRoomDataUc: _Mine()));
    di.registerSingleton<FetchTopUserImageBloc>(FetchTopUserImageBloc(_Rank()));
    di.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: _Carousel()));
    di.registerSingleton<DioFactory>(_Dio());
  });

  tearDown(() async {
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = false;
    await GetIt.instance.reset();
  });

  Future<void> openRelatedTab(WidgetTester tester, Widget page) async {
    final prev = FlutterError.onError;
    // the page draws many unrelated widgets (their layout complaints are not this test's); a failed expectation is
    FlutterError.onError = (d) {
      if (d.exception is TestFailure) prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => MaterialApp(home: page)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final pages = tester.widget<TabBarView>(find.byType(TabBarView));
    pages.controller!.animateTo(ThemedHomeTab.related);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  for (final skin in <String, Widget Function()>{
    'asri': () => const HeaderTabsHomePage(),
    'zujaji': () => const ChipFiltersHomePage(),
  }.entries) {
    testWidgets('${skin.key}: opening the Related tab fetches the Follow page once and installs one scroll listener', (tester) async {
      await openRelatedTab(tester, skin.value());

      expect(bloc.count<FollowAddListenerEvent>(), 1, reason: 'one scroll listener on the follow grid');
      expect(repo.followPages, 1, reason: 'one request for page 1 of the follow list');
    });

    testWidgets('${skin.key}: leaving and coming back to the Related tab adds nothing more', (tester) async {
      bloc.put(bloc.state.copyWith(reqStateFollow: RequestState.loaded));
      await openRelatedTab(tester, skin.value());
      // the Related body has a page view of its own: the page's is the first in the tree
      final pages = tester.widgetList<TabBarView>(find.byType(TabBarView)).first;
      expect(pages.controller!.index, ThemedHomeTab.related, reason: 'the Related tab is open');
      pages.controller!.animateTo(ThemedHomeTab.trending);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(pages.controller!.index, ThemedHomeTab.trending, reason: 'we left it');
      pages.controller!.animateTo(ThemedHomeTab.related);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(pages.controller!.index, ThemedHomeTab.related, reason: 'and came back to it');

      expect(bloc.count<FetchFollowRoomsEvent>(), 0, reason: 'the list is loaded: coming back asks for nothing');
      expect(bloc.count<FollowAddListenerEvent>(), 1);
      expect(repo.followPages, 0);
    });

    testWidgets('${skin.key}: with the follow list already loaded, opening the Related tab asks for nothing and still installs the listener once', (tester) async {
      bloc.put(bloc.state.copyWith(reqStateFollow: RequestState.loaded));

      await openRelatedTab(tester, skin.value());

      expect(bloc.count<FetchFollowRoomsEvent>(), 0, reason: 'a loaded list is not asked for again');
      expect(bloc.count<FollowAddListenerEvent>(), 1);
    });

    testWidgets('${skin.key}: the page takes its follow listener away when it goes', (tester) async {
      await openRelatedTab(tester, skin.value());

      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      expect(bloc.count<FollowRemoveListenerEvent>(), 1, reason: 'the page that installed the listener removes it, and nobody else does');
    });
  }

  test('no Related body installs or removes the follow listener, and the page has no ownership flag', () {
    for (final f in ['header_tabs/widgets/header_tabs_related_body.dart', 'chip_filters/widgets/chip_filters_related_body.dart']) {
      final src = File('lib/src/features/room/home_looks/$f').readAsStringSync();
      expect(src.contains('FollowAddListenerEvent'), isFalse, reason: f);
      expect(src.contains('FollowRemoveListenerEvent'), isFalse, reason: f);
    }
    for (final f in [...Directory('lib/src/features/themes').listSync(recursive: true), ...Directory('lib/src/features/room/home_looks').listSync(recursive: true)].whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      expect(f.readAsStringSync().contains('pageOwnsFollowSlice'), isFalse, reason: f.path);
    }
  });

  group('the first page of the follow list is asked for once, and a refresh or a retry is never swallowed', () {
    test('two asks for the first page while it is on its way are one request', () async {
      repo.hang = true;
      bloc.add(const FetchFollowRoomsEvent());
      bloc.add(const FetchFollowRoomsEvent());
      await Future<void>.delayed(Duration.zero);

      expect(repo.followPages, 1);
    });

    test('a pull to refresh while the first page is still on its way is its own request', () async {
      repo.hang = true;
      bloc.add(const FetchFollowRoomsEvent());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const FetchFollowRoomsEvent(isFollowLoading: false, isFirstPage: true));
      await Future<void>.delayed(Duration.zero);

      expect(repo.followPages, 2, reason: 'the refresh asks again');
    });

    test('a first page that failed is asked for again', () async {
      repo.failNext = true;
      bloc.add(const FetchFollowRoomsEvent());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(bloc.state.reqStateFollow.isLoading, isFalse, reason: 'the failure ended the loading');
      expect(repo.followPages, 1);

      bloc.add(const FetchFollowRoomsEvent());
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(repo.followPages, 2, reason: 'the retry is a new request');
      expect(bloc.state.reqStateFollow.isLoaded, isTrue);
    });
  });
}
