import 'package:general/src/features/daily_prize/daily_prize_strings.dart';
import 'package:general/src/features/daily_prize/daily_prize_assets.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/features/daily_prize/daily_prize_module.dart';
import 'package:general/src/features/daily_prize/daily_prize_strings.dart';
import 'package:general/src/features/daily_prize/data/data_source/daily_prize_remote_data_source.dart';
import 'package:get_it/get_it.dart';

/// Records what the check-in sends and never answers, except [answer].
class _Dio implements DioFactory {
  final calls = <String>[];
  Object? answer;

  @override
  dynamic noSuchMethod(Invocation i) {
    calls.add('${i.memberName == #get ? 'GET' : i.memberName == #post ? 'POST' : '?'} ${i.positionalArguments.first}');
    if (answer != null) {
      return Future.value(Response(
          requestOptions: RequestOptions(path: '${i.positionalArguments.first}'),
          data: answer));
    }
    return Completer<Never>().future;
  }
}

void main() {
  tearDown(() async {
    profileMenuEntries.clear();
    homeShownHooks.clear();
    AppFeatures.reset();
    await GetIt.instance.reset();
  });

  test('the receive call is a POST and the current-day call is a GET', () async {
    final dio = _Dio()..answer = {'message': 'received', 'data': <String, dynamic>{}};
    final remote = DailyPrizeRemoteDataSourceImp(dio);

    expect(await remote.openDailyPrize(), 'received');
    await remote.fetchDailyPrizes();

    expect(dio.calls.length, 2);
    expect(dio.calls[0], startsWith('POST '));
    expect(dio.calls[0], endsWith('/receive-daily-prize'));
    expect(dio.calls[1], startsWith('GET '));
    expect(dio.calls[1], endsWith('/current-day'));
  });

  testWidgets('the row keeps its title and its gift icon', (tester) async {
    DailyPrizeModule().registerDependencies(GetIt.asNewInstance());
    final e = profileMenuEntries.visible().firstWhere((e) => e.id == dailyPrizeMenuEntryId);
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));

    expect(e.titleKey, DailyPrizeStrings.checkIn);
    final icon = e.iconBuilder(ctx);
    expect(icon, isA<ImageWidget>());
    expect((icon as ImageWidget).image, DailyPrizeAssets.dailyPrize);
  });

  testWidgets('tapping the row asks for the prizes (the dialog opens from the slot)', (tester) async {
    final di = GetIt.instance;
    final dio = _Dio();
    di.registerSingleton<DioFactory>(dio);
    DailyPrizeModule().registerDependencies(di);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(navigatorKey: navKey, home: const Scaffold(body: SizedBox())),
    ));
    final e = profileMenuEntries.visible().firstWhere((e) => e.id == dailyPrizeMenuEntryId);

    e.onTap(navKey.currentContext!);
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));

    expect(dio.calls.where((c) => c.endsWith('/current-day')).length, 1);
  });
}
