import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart' show AssetLoader, EasyLocalization;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/daily_prize/api.dart';
import 'package:general/src/features/daily_prize/daily_prize_module.dart';
import 'package:general/src/features/daily_prize/domain/entities/daily_prize_entity.dart';
import 'package:general/src/features/daily_prize/presentation/bloc/daily_prizes_bloc.dart';
import 'package:general/src/features/daily_prize/presentation/view/daily_prize_dialog.dart';
import 'package:general/src/features/daily_prize/presentation/view/daily_prize_item.dart';
import 'package:general/src/features/daily_prize/presentation/view/daily_prize_picked.dart';
import 'package:general/src/features/daily_tasks/daily_tasks_module.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoTexts extends AssetLoader {
  const _NoTexts();
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async => <String, dynamic>{};
}

class _Silent implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation i) => Future<Response>.value(Response(requestOptions: RequestOptions(), data: <String, dynamic>{}));
}

/// The window's header text sits at the START edge, where the colour is strong, and the colour fades toward the END edge. In Arabic the start
/// is the right: a gradient that stays left-to-right put the header text on the faded side (white on white, dark on dark).
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  setUpAll(() async {
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
  });
  setUp(() {
    Hive.init(Directory.systemTemp.createTempSync('dp_week_hive').path);
    GetIt.instance.registerSingleton<DioFactory>(_Silent());
    DailyPrizeModule().registerDependencies(GetIt.instance);
  });
  tearDown(() async {
    dailyPrizeActionSlot.clear();
    await GetIt.instance.reset();
  });

  Future<void> openTheWindow(WidgetTester t, List<GiftPerDayEntity> gifts, {int currentDay = 1, bool viaButton = false}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(375 * 3, 812 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.runAsync(() async => EasyLocalization.ensureInitialized());
    final bloc = GetIt.instance<DailyPrizesBloc>();
    // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
    bloc.emit(bloc.state.copyWith(
      requestStateGetPrize: RequestState.loaded,
      dailyPrizesEntity: DailyPrizesEntity(currentDay: currentDay, totalDays: 1, isReceived: false, gifts: gifts),
    ));
    await t.pumpWidget(EasyLocalization(
      supportedLocales: const [Locale('en')],
      path: 'none',
      fallbackLocale: const Locale('en'),
      startLocale: const Locale('en'),
      assetLoader: const _NoTexts(),
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => AppLook(
          builder: (context, look) => MaterialApp(
            theme: look.theme,
            home: Material(
              child: Center(
                child: viaButton
                    ? Builder(
                        builder: (c) => TextButton(
                          onPressed: () => showDialog(context: c, builder: (_) => const Dialog(child: DailyPrizeDialog(isNeedCompleteInfoDialog: false))),
                          child: const Text('open'),
                        ),
                      )
                    : const DailyPrizeDialog(isNeedCompleteInfoDialog: false),
              ),
            ),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));
  }

  GiftPerDayEntity day(int d, {String image = ''}) => GiftPerDayEntity(day: d, gift: GiftEntity(name: image.isEmpty ? '' : '100', image: image));

  GiftPerDayEntity day1Prize() => day(1, image: 'https://example.invalid/p.png');

  testWidgets('one prize on day 1: only day 1 draws a prize, the other six days draw none', (t) async {
    await openTheWindow(t, [day(1, image: 'https://example.invalid/p.png'), for (var d = 2; d <= 7; d++) day(d)]);
    expect(find.byType(DailyPrizeItem), findsNWidgets(7));
    expect(find.byType(ImageViewWidget), findsOneWidget, reason: 'six empty days must not draw a placeholder or repeat the prize');
  });

  testWidgets('a week that came with fewer than seven days does not crash and draws nothing for the missing days', (t) async {
    await openTheWindow(t, [day(1, image: 'https://example.invalid/p.png')]);
    expect(find.byType(DailyPrizeItem), findsNWidgets(7));
    expect(find.byType(ImageViewWidget), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  Future<void> claimAndPop(WidgetTester t, int today) async {
    await openTheWindow(t, [day1Prize(), for (var d = 2; d <= 7; d++) day(d)], currentDay: today, viaButton: true);
    await t.tap(find.text('open'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byType(DailyPrizeDialog), findsOneWidget);
    final bloc = GetIt.instance<DailyPrizesBloc>();
    // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
    bloc.emit(bloc.state.copyWith(requestStateOpenPrize: RequestState.loaded));
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('claiming a day that has no prize closes the window and shows no prize window', (t) async {
    await claimAndPop(t, 3);
    expect(find.byType(DailyPrizePicked), findsNothing);
    expect(find.byType(DailyPrizeDialog), findsNothing);
  });

  testWidgets('claiming the day that has the prize shows the prize window', (t) async {
    await claimAndPop(t, 1);
    expect(find.byType(DailyPrizePicked), findsOneWidget);
  });
}
