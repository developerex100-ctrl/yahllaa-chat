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
    Hive.init(Directory.systemTemp.createTempSync('dp_dir_hive').path);
    GetIt.instance.registerSingleton<DioFactory>(_Silent());
    DailyPrizeModule().registerDependencies(GetIt.instance);
  });
  tearDown(() async {
    dailyPrizeActionSlot.clear();
    await GetIt.instance.reset();
  });

  Future<void> openTheWindow(WidgetTester t, {required bool rtl}) async {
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
        gifts: [for (var d = 1; d <= 7; d++) GiftPerDayEntity(day: d, gift: const GiftEntity(name: '100', image: ''))],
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

  testWidgets('the window has no tasks button until the add-on puts one there, and then it has it', (t) async {
    await openTheWindow(t, rtl: false);
    expect(find.text('Daily tasks'), findsNothing, reason: 'the daily prize alone has no tasks button');

    DailyTasksModule().registerDependencies(GetIt.instance);
    await openTheWindow(t, rtl: false);
    expect(find.text('Daily tasks'), findsOneWidget, reason: 'the add-on registered its action in the slot the window draws');

    dailyPrizeActionSlot.clear();
    await openTheWindow(t, rtl: false);
    expect(find.text('Daily tasks'), findsNothing);
  });

  for (final rtl in [false, true]) {
    testWidgets('the header fade runs start to end and its text is at the start (${rtl ? 'rtl' : 'ltr'})', (t) async {
      await openTheWindow(t, rtl: rtl);
      final header = t
          .widgetList<Container>(find.byType(Container))
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.gradient)
          .whereType<LinearGradient>()
          .single;
      expect(header.begin, AlignmentDirectional.centerStart);
      expect(header.end, AlignmentDirectional.centerEnd);

      final box = t.getRect(find.byType(DailyPrizeDialog));
      final title = t.getRect(find.text('Daily login prize'));
      if (rtl) {
        expect(title.right, greaterThan(box.center.dx), reason: 'the title is on the right half, where the colour is strong');
        expect(header.createShader(box, textDirection: TextDirection.rtl), isNotNull);
      } else {
        expect(title.left, lessThan(box.center.dx));
      }
    });
  }
}
