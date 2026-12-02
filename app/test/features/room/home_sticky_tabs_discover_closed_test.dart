import 'package:general/src/features/room/room_strings.dart';
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/core/base/places.dart';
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

/// naqi's home (sticky tabs): Follow, Popular, Country, then Discover. Discover is a
/// feature of its own, so with it closed the strip and the pages must shrink together
/// (a controller longer than its pages is a framework assertion).
void main() {
  final errors = <String>[];
  late void Function(FlutterErrorDetails)? prev;

  setUp(() {
    homeTabs.clear();
    registerAllHomeTabs();
    RoomConfig.audioRoomsEnabled = true;
    liveEnabled.value = false;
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
    Places.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    await GetIt.instance.reset();
  });

  Future<void> show(WidgetTester tester) async {
    // The page body draws many unrelated widgets (assets, localisation): only errors
    // about the tab controller and its pages matter here. Set inside the test, the
    // framework installs its own handler before the body runs.
    prev = FlutterError.onError;
    FlutterError.onError = (d) => errors.add('${d.exception}');
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: HomePage(sticky: true)),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    FlutterError.onError = prev;
  }

  bool tabError() => errors.any((e) =>
      e.contains('length property') ||
      e.contains('RangeError') ||
      e.contains('TabController') ||
      e.contains('Controller'));

  testWidgets('Discover closed: the strip drops it and the pages follow',
      (tester) async {
    homeFeatureRows(closed: {'discover'});
    await show(tester);
    expect(find.text(RoomStrings.follow), findsWidgets);
    expect(find.text(RoomStrings.popular), findsWidgets);
    expect(find.text(RoomStrings.discover), findsNothing);
    expect(tabError(), isFalse, reason: errors.join(" | "));
  });

  testWidgets('Discover open: the same strip carries it', (tester) async {
    await show(tester);
    expect(find.text(RoomStrings.discover), findsWidgets);
    expect(tabError(), isFalse, reason: errors.join(" | "));
  });

  testWidgets('rooms off and Discover closed: search and an empty state, no strip',
      (tester) async {
    RoomConfig.audioRoomsEnabled = false;
    homeFeatureRows(closed: {'discover'});
    await show(tester);
    expect(find.byKey(const ValueKey('home_empty_search')), findsOneWidget);
    expect(find.text(RoomStrings.discover), findsNothing);
    expect(find.text(RoomStrings.follow), findsNothing);
    expect(tabError(), isFalse, reason: errors.join(" | "));
  });

  testWidgets('Live alone is not a sticky-skin tab: still the empty state',
      (tester) async {
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = true;
    homeFeatureRows(closed: {'discover'});
    await show(tester);
    expect(find.byKey(const ValueKey('home_empty_search')), findsOneWidget);
  });
}
