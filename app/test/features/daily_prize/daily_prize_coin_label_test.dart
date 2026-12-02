import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart' show AssetLoader, EasyLocalization;
import 'package:easy_localization/src/localization.dart' show Localization;
import 'package:easy_localization/src/translations.dart' show Translations;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/daily_prize/api.dart';
import 'package:general/src/features/daily_prize/daily_prize_module.dart';
import 'package:general/src/features/daily_prize/data/model/daily_prize_model.dart';
import 'package:general/src/features/daily_prize/domain/entities/daily_prize_entity.dart';
import 'package:general/src/features/daily_prize/presentation/bloc/daily_prizes_bloc.dart';
import 'package:general/src/features/daily_prize/presentation/view/daily_prize_dialog.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _arabicCoins = <String, dynamic>{'Coins': 'كوينز'};

class _Arabic extends AssetLoader {
  const _Arabic();
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async => _arabicCoins;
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
    Hive.init(Directory.systemTemp.createTempSync('dp_label_hive').path);
    GetIt.instance.registerSingleton<DioFactory>(_Silent());
    DailyPrizeModule().registerDependencies(GetIt.instance);
  });
  tearDown(() async {
    dailyPrizeActionSlot.clear();
    await GetIt.instance.reset();
  });

  group('GiftModel.fromJson reads the amount', () {
    test('a coin prize carries its amount', () {
      final g = GiftModel.fromJson({'name': '500 coins', 'image': 'coin.png', 'amount': 500});
      expect(g.amount, 500);
      expect(g.name, '500 coins');
    });

    test('an older server sends no amount: it stays null', () {
      expect(GiftModel.fromJson({'name': '500 coins', 'image': 'coin.png'}).amount, isNull);
    });
  });

  Future<void> open(WidgetTester t, GiftEntity gift, {int giftDay = 2}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(375 * 3, 812 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.runAsync(() async => EasyLocalization.ensureInitialized());
    Localization.load(const Locale('ar'), translations: Translations(_arabicCoins), ignorePluralRules: false);
    final bloc = GetIt.instance<DailyPrizesBloc>();
    // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
    bloc.emit(bloc.state.copyWith(
      requestStateGetPrize: RequestState.loaded,
      dailyPrizesEntity: DailyPrizesEntity(
        currentDay: 3,
        totalDays: 2,
        isReceived: false,
        gifts: [for (var d = 1; d <= 7; d++) GiftPerDayEntity(day: d, gift: d == giftDay ? gift : const GiftEntity(name: '', image: ''))],
      ),
    ));
    await t.pumpWidget(EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'none',
      fallbackLocale: const Locale('ar'),
      startLocale: const Locale('ar'),
      assetLoader: const _Arabic(),
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => AppLook(
          builder: (context, look) => MaterialApp(
            theme: look.theme,
            builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
            home: const Material(child: Center(child: DailyPrizeDialog(isNeedCompleteInfoDialog: false))),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('with the Arabic bundle a coin prize reads the number and the Arabic word', (t) async {
    await open(t, const GiftEntity(name: '500 coins', image: 'coin.png', amount: 500));
    expect(find.text('500 كوينز'), findsOneWidget);
    expect(find.text('500 coins'), findsNothing);
  });

  testWidgets('a coin prize from a server that sends no amount shows the name as it came', (t) async {
    await open(t, const GiftEntity(name: '500 coins', image: 'coin.png'));
    expect(find.text('500 coins'), findsOneWidget);
  });

  testWidgets('a prize that is not coins shows its name even when it carries an amount', (t) async {
    await open(t, const GiftEntity(name: 'Gold for 7 days', image: 'files/frame.png', amount: 500));
    expect(find.text('Gold for 7 days'), findsOneWidget);
    expect(find.text('500 كوينز'), findsNothing);
  });

  testWidgets('a coin prize with amount 0 shows its name', (t) async {
    await open(t, const GiftEntity(name: '0 coins', image: 'coin.png', amount: 0));
    expect(find.text('0 coins'), findsOneWidget);
    expect(find.text('0 كوينز'), findsNothing);
  });

  testWidgets('the window that opens after claiming a coin prize reads the Arabic word too', (t) async {
    await open(t, const GiftEntity(name: '1000 coins', image: 'coin.png', amount: 1000), giftDay: 3);
    final bloc = GetIt.instance<DailyPrizesBloc>();
    // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
    bloc.emit(bloc.state.copyWith(requestStateOpenPrize: RequestState.loaded));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('1,000 كوينز'), findsWidgets);
    expect(find.text('1000 coins'), findsNothing);
  });

  testWidgets('the window after claiming a prize that is not coins shows its name, never a number with the coins word', (t) async {
    await open(t, const GiftEntity(name: 'Gold for 7 days', image: 'files/frame.png', amount: 500), giftDay: 3);
    final bloc = GetIt.instance<DailyPrizesBloc>();
    // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
    bloc.emit(bloc.state.copyWith(requestStateOpenPrize: RequestState.loaded));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Gold for 7 days'), findsWidgets);
    expect(find.text('500 كوينز'), findsNothing);
  });
}
