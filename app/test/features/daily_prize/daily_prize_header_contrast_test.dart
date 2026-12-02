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
    Hive.init(Directory.systemTemp.createTempSync('dp_header_hive').path);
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

  double contrast(Color a, Color b) {
    final l1 = a.computeLuminance(), l2 = b.computeLuminance();
    return (l1 > l2 ? l1 + 0.05 : l2 + 0.05) / (l1 > l2 ? l2 + 0.05 : l1 + 0.05);
  }

  final week = [for (var d = 1; d <= 7; d++) GiftPerDayEntity(day: d, gift: const GiftEntity(name: '500 coins', image: 'coin.png'))];

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      testWidgets('the header text is the themes on-primary on a fade that holds the primary under it (${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'})', (t) async {
        AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
        ConstantsManager.colorsNotifier.value++;
        addTearDown(() => AppThemeMode.setForTest(null));
        await openTheWindow(t, week, rtl: rtl);
        final onPrimary = ColorManager.buttonTextColor;
        final primary = ColorManager.primary;
        final header = t
            .widgetList<Container>(find.byType(Container))
            .map((c) => c.decoration)
            .whereType<BoxDecoration>()
            .map((d) => d.gradient)
            .whereType<LinearGradient>()
            .single;
        expect(header.colors[0], primary);
        expect(header.colors[1], primary, reason: 'the colour holds full strength under the text');
        expect(header.stops![1], greaterThanOrEqualTo(0.7));
        for (final words in ['Daily login prize', 'You have signed in for 2 days']) {
          final style = t.widget<RichText>(find.descendant(of: find.byType(DailyPrizeDialog), matching: find.textContaining(words, findRichText: true)).first).text.style;
          expect(style?.color, onPrimary, reason: '$words is drawn in the theme on-primary, not a literal');
        }
        expect(contrast(onPrimary, primary), greaterThanOrEqualTo(4.5), reason: 'AA for the small subtitle on the strong colour');
      });
    }
  }
}
