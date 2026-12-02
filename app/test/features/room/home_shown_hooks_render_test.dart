import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/daily_prize/daily_prize_module.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/home/view/home_page.dart';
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




int prizeFetches = 0;

/// Every call to the home repository never answers.
class _Repo implements RoomsListRepository {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

/// The network under the daily prize's own data source: counts the check-in's
/// current-day request, never answers.
class _Dio implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName == #get && '${i.positionalArguments.first}'.endsWith('/current-day')) {
      prizeFetches++;
    }
    return Completer<Never>().future;
  }
}

/// Home shown -> homeShownHooks run -> the real DailyPrizeModule loads the
/// prizes. Nothing here imports the daily prize into the home page.
void main() {
  tearDown(() async {
    homeShownHooks.clear();
    profileMenuEntries.clear();
    AppFeatures.reset();
    await GetIt.instance.reset();
  });

  testWidgets('showing the home page loads the daily prize through the hook',
      (tester) async {
    prizeFetches = 0;
    final di = GetIt.instance;
    di.registerSingleton<RoomsListRepository>(_Repo());
    di.registerSingleton<HomeBloc>(
        HomeBloc(_F0()));
    di.registerSingleton<FetchMyRoomDataBloc>(
        FetchMyRoomDataBloc(fetchMyRoomDataUc: _F4()));
    di.registerSingleton<FetchTopUserImageBloc>(FetchTopUserImageBloc(_F5()));
    di.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: _F6()));
    di.registerSingleton<DioFactory>(_Dio());
    DailyPrizeModule().registerDependencies(di);

    final prev = FlutterError.onError;
    // The page body draws many unrelated widgets; only the hook matters here.
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = prev);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: HomePage()),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(prizeFetches, 1);
  });
}
