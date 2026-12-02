import 'package:general/src/features/room/room_strings.dart';
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/room/room_config.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/home/view/home_page.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/constants/string_manager.dart';
import 'home_tabs_registration.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/ranking/domain/use_cases/fetch_top_user_image_rank_uc.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:get_it/get_it.dart';

class _F0 implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _F4 implements FetchMyRoomDataUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _F5 implements FetchTopUserImageRankUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _F6 implements GetCarouselUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}




/// Every call to the home repository never answers.
class _Repo implements RoomsListRepository {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Dio implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

/// The default home: a DefaultTabController, a TabBar and a TabBarView, each counting the
/// tabs on its own. Closing Discover or the rooms feature (or the panel flags) must shrink
/// all of them together: a controller longer than its pages is a framework assertion.
void main() {
  final errors = <String>[];
  void Function(FlutterErrorDetails)? prev;

  setUp(() {
    homeTabs.clear();
    registerAllHomeTabs();
    RoomConfig.audioRoomsEnabled = true;
    liveEnabled.value = true;
    ConstantsManager.defaultScreen = '';
    errors.clear();
    final di = GetIt.instance;
    di.registerSingleton<RoomsListRepository>(_Repo());
    di.registerSingleton<HomeBloc>(HomeBloc(_F0()));
    di.registerSingleton<FetchMyRoomDataBloc>(
        FetchMyRoomDataBloc(fetchMyRoomDataUc: _F4()));
    di.registerSingleton<FetchTopUserImageBloc>(FetchTopUserImageBloc(_F5()));
    di.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: _F6()));
    di.registerSingleton<DioFactory>(_Dio());
  });

  tearDown(() async {
    if (prev != null) FlutterError.onError = prev;
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = false;
    await GetIt.instance.reset();
  });

  Future<void> show(WidgetTester tester) async {
    // Set inside the test: the framework installs its own handler before the body runs.
    prev = FlutterError.onError;
    FlutterError.onError = (d) => errors.add('${d.exception}');
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: HomePage()),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  /// Every piece that counts tabs agrees, and nothing complained about it.
  void expectOneCount(WidgetTester tester, int expected, String why) {
    final pages = tester.widget<TabBarView>(find.byType(TabBarView));
    final bar = tester.widget<TabBar>(find.byType(TabBar));
    final scope = tester.widget<DefaultTabController>(
        find.byType(DefaultTabController).first);
    expect(pages.children.length, expected, reason: '$why: pages');
    expect(bar.tabs.length, expected, reason: '$why: tabs');
    expect(scope.length, expected, reason: '$why: DefaultTabController');
    expect(pages.controller!.length, expected, reason: '$why: controller');
    expect(errors.where((e) => e.contains('length') || e.contains('RangeError')),
        isEmpty,
        reason: errors.join(' | '));
  }

  testWidgets('all open: Follow, Popular, Live, Discover', (tester) async {
    await show(tester);
    expectOneCount(tester, 4, 'all open');
  });

  testWidgets('Discover closed: three tabs, three pages', (tester) async {
    homeFeatureRows(closed: {'discover'});
    await show(tester);
    expectOneCount(tester, 3, 'discover closed');
    expect(find.text(RoomStrings.discover), findsNothing);
  });

  testWidgets('rooms closed: Live and Discover only', (tester) async {
    homeFeatureRows(closed: {'voice_rooms'});
    await show(tester);
    expectOneCount(tester, 2, 'room closed');
    expect(find.text(RoomStrings.popular), findsNothing);
  });

  testWidgets('rooms and Discover closed, Live open: one tab', (tester) async {
    homeFeatureRows(closed: {'voice_rooms', 'discover'});
    await show(tester);
    expectOneCount(tester, 1, 'room + discover closed');
  });

  testWidgets('rooms, live and Discover all closed: no strip, an empty state',
      (tester) async {
    homeFeatureRows(closed: {'voice_rooms', 'live', 'discover'});
    await show(tester);
    expect(find.byType(TabBarView), findsNothing);
    expect(find.byKey(const ValueKey('home_empty_search')), findsOneWidget);
  });

  testWidgets('a server with no feature rows (empty base): empty state',
      (tester) async {
    AppFeatures.reset();
    await show(tester);
    expect(find.byType(TabBarView), findsNothing);
    expect(find.byKey(const ValueKey('home_empty_search')), findsOneWidget);
  });
}
