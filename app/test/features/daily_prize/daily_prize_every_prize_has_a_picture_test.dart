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
import 'package:general/src/core/widgets/person_placeholder.dart';
import 'package:general/src/features/animated_media/widgets/cache_svga_widget.dart';
import 'package:general/src/features/daily_prize/presentation/view/daily_prize_item.dart';
import 'package:general/src/features/wallet/presentation/coin_icon.dart';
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
    Hive.init(Directory.systemTemp.createTempSync('dp_every_hive').path);
    GetIt.instance.registerSingleton<DioFactory>(_Silent());
    DailyPrizeModule().registerDependencies(GetIt.instance);
  });
  tearDown(() async {
    dailyPrizeActionSlot.clear();
    await GetIt.instance.reset();
  });

  Future<void> openTheWindow(WidgetTester t, List<GiftPerDayEntity> gifts, {required bool rtl}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(375 * 3, 812 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.runAsync(() async => EasyLocalization.ensureInitialized());
    final bloc = GetIt.instance<DailyPrizesBloc>();
    // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
    bloc.emit(bloc.state.copyWith(
      requestStateGetPrize: RequestState.loaded,
      dailyPrizesEntity: DailyPrizesEntity(
        currentDay: 3,
        totalDays: 2,
        isReceived: false,
        gifts: gifts,
      ),
    ));
    await t.pumpWidget(EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'none',
      fallbackLocale: const Locale('en'),
      startLocale: Locale(rtl ? 'ar' : 'en'),
      assetLoader: const _NoTexts(),
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => AppLook(
          builder: (context, look) => MaterialApp(
            theme: look.theme,
            builder: (context, child) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: child!),
            home: const Material(child: Center(child: DailyPrizeDialog(isNeedCompleteInfoDialog: false))),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));
  }

  // What appgo-test's /current-day answers: the frame is a storage path, every coin day is the wallet's coin file (which is a 404 there).
  GiftPerDayEntity gift(int d, String name, String image) => GiftPerDayEntity(day: d, gift: GiftEntity(name: name, image: image));
  final week = [
    gift(1, 'Frost Blade Frame for 11 days', 'files/img2_D9XK3rtleryT.svga'),
    gift(2, '500 coins', 'coin.png'),
    gift(3, '1,000 coins', 'coin.png'),
    gift(4, '2,000 coins', 'coin.png'),
    gift(5, '3,000 coins', 'coin.png'),
    gift(6, '5,000 coins', 'coin.png'),
    gift(7, 'Angel Ribbon Frame for 7 days', 'files/img2_fLlrALnB5FGF.svga'),
  ];

  for (final rtl in [false, true]) {
    final dir = rtl ? 'rtl' : 'ltr';

    testWidgets('every coin day draws the coin and its amount, never the person placeholder ($dir)', (t) async {
      await openTheWindow(t, week, rtl: rtl);
      expect(find.byType(CoinIcon), findsNWidgets(5));
      expect(find.byType(PersonPlaceholder), findsNothing);
      for (final n in ['500 coins', '1,000 coins', '2,000 coins', '3,000 coins', '5,000 coins']) {
        expect(find.text(n), findsOneWidget);
      }
    });

    testWidgets('a coin day with its amount is written by the app from the Coins key, not from the English words of the server ($dir)', (t) async {
      final coin = [
        for (var d = 1; d <= 7; d++) GiftPerDayEntity(day: d, gift: GiftEntity(name: '1,000 coins', image: 'coin.png', amount: d == 1 ? 1000 : 500)),
      ];
      await openTheWindow(t, coin, rtl: rtl);
      expect(find.text('1,000 Coins'), findsOneWidget);
      expect(find.text('500 Coins'), findsNWidgets(6));
      expect(find.text('1,000 coins'), findsNothing);
    });

    testWidgets('a prize with a name and no picture draws the theme gift, a day with neither draws nothing ($dir)', (t) async {
      await openTheWindow(t, [gift(1, 'A badge', ''), for (var d = 2; d <= 7; d++) gift(d, '', '')], rtl: rtl);
      expect(find.byIcon(Icons.card_giftcard), findsOneWidget);
      expect(find.byType(PersonPlaceholder), findsNothing);
      expect(find.byType(CoinIcon), findsNothing);
    });

    testWidgets('a relative picture that comes back 404 draws the theme gift in the theme primary, not the person placeholder ($dir)', (t) async {
      EndPoints.setStorageBaseUrl('http://127.0.0.1:9/storage/');
      await openTheWindow(t, [gift(1, 'A frame', 'files/missing_frame.png'), for (var d = 2; d <= 7; d++) gift(d, '', '')], rtl: rtl);
      for (var i = 0; i < 30 && find.byIcon(Icons.card_giftcard).evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await t.pump(const Duration(milliseconds: 500));
      }
      expect(find.byIcon(Icons.card_giftcard), findsOneWidget, reason: 'a picture that cannot be fetched draws the gift, not nothing');
      expect(t.widget<Icon>(find.byIcon(Icons.card_giftcard)).color, ColorManager.primary);
      expect(find.byType(PersonPlaceholder), findsNothing);
    });

    testWidgets('day 7 keeps its picture inside its own cell, centred ($dir)', (t) async {
      await openTheWindow(t, week, rtl: rtl);
      final seven = find.byType(DailyPrizeItem).at(6);
      final cell = t.getRect(seven);
      final art = t.getRect(find.descendant(of: seven, matching: find.byType(CacheSvgaWidget)));
      expect(art.left, greaterThanOrEqualTo(cell.left));
      expect(art.right, lessThanOrEqualTo(cell.right));
      expect((art.center.dx - cell.center.dx).abs(), lessThan(1.0));
      expect(cell.width, t.getRect(find.byType(DailyPrizeItem).at(5)).width, reason: 'day 7 is a cell like the others, so its number sits by its picture');
      expect(cell.left, t.getRect(find.byType(DailyPrizeItem).at(2)).left, reason: 'day 7 sits in the third column, under day 3');
    });
  }
}
