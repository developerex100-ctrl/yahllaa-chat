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
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/room/home_looks/header_looks.dart';
import 'package:general/src/features/room/presentation/home/view/home_page.dart';
import 'package:general/src/core/constants/constants_manager.dart';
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

/// The classic home (the tab bar over the lists) shows the games feature's button the same under every header look chosen for voice_rooms.header.
void main() {
  setUp(() {
    homeTabs.clear();
    registerAllHomeTabs();
    homeActions
      ..clear()
      ..register(HomeAction(
        id: 'games',
        order: 10,
        feature: 'games',
        placement: HomeActionPlacement.floating,
        builder: (context) => const Text('games-icon'),
      ));
    Look.reset();
    lookRegistry.clear();
    registerRoomsHeaderLooks();
    RoomConfig.audioRoomsEnabled = true;
    liveEnabled.value = true;
    ConstantsManager.defaultScreen = '';
    final di = GetIt.instance;
    di.registerSingleton<RoomsListRepository>(_Repo());
    di.registerSingleton<HomeBloc>(HomeBloc(_F0()));
    di.registerSingleton<FetchMyRoomDataBloc>(FetchMyRoomDataBloc(fetchMyRoomDataUc: _F4()));
    di.registerSingleton<FetchTopUserImageBloc>(FetchTopUserImageBloc(_F5()));
    di.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: _F6()));
    di.registerSingleton<DioFactory>(_Dio());
  });

  tearDown(() async {
    homeTabs.clear();
    homeActions.clear();
    Look.reset();
    lookRegistry.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = false;
    await GetIt.instance.reset();
  });

  Future<void> show(WidgetTester tester) async {
    final prev = FlutterError.onError;
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: HomePage()),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the games button is the games feature icon whatever header look is chosen: no look draws a games button of its own', (tester) async {
    await show(tester);
    expect(find.text('games-icon'), findsOneWidget);

    for (final look in ['bar_games', 'slim', 'mico', 'classic']) {
      Look.apply({'voice_rooms.header': look});
      await tester.pump();
      expect(find.text('games-icon'), findsOneWidget, reason: look);
    }
  });
}
