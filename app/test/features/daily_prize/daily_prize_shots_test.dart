// A SCREENSHOT TOOL, not a regression test: does nothing unless DP_SHOTS_DIR and I18N_SERVER_REPO are set. Draws every screen of the daily
// login window and of its tasks add-on (the window with the tasks button, the tasks loading / list / empty / error), light and dark,
// English and Arabic (the Arabic is the server's own, read from the backend checkout).
// The test font is arial (the app font does not load in a test); a square for a missing glyph is not a defect.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart' show AssetLoader, EasyLocalization;
import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/daily_prize/api.dart';
import 'package:general/src/features/daily_prize/daily_prize_assets.dart';
import 'package:general/src/features/daily_prize/daily_prize_module.dart';
import 'package:general/src/features/daily_prize/domain/entities/daily_prize_entity.dart';
import 'package:general/src/features/daily_prize/presentation/bloc/daily_prizes_bloc.dart';
import 'package:general/src/features/daily_prize/presentation/view/daily_prize_dialog.dart';
import 'package:general/src/features/daily_tasks/daily_tasks_module.dart';
import 'package:general/src/features/wallet/wallet_assets.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/translation_files.dart';

class _Texts extends AssetLoader {
  const _Texts(this.texts);
  final Map<String, dynamic> texts;
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async => locale.languageCode == 'ar' ? texts : <String, dynamic>{};
}

/// What the server answers for the tasks call: a body, a thrown error, or nothing yet (the loading screen).
class _Server implements DioFactory {
  Object? answer;

  @override
  dynamic noSuchMethod(Invocation i) {
    final a = answer;
    if (a == null) return Completer<Response>().future;
    if (a is Exception) return Future<Response>.error(a);
    return Future<Response>.value(Response(requestOptions: RequestOptions(), data: a));
  }
}

Map<String, dynamic> _task(int id, String title, {required int count, required int progress, bool collected = false, bool minutes = false}) => {
      'id': id,
      'title': title,
      'day_id': 1,
      'type': 'visit',
      'count': count,
      'unit': minutes ? 'minutes' : 'times',
      'total_points': 10 * id,
      'progress': progress,
      'is_completed': collected,
      'is_collect': collected,
    };

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  final out = Platform.environment['DP_SHOTS_DIR'];
  final serverRepo = Platform.environment['I18N_SERVER_REPO'];
  final enabled = out != null && out.isNotEmpty && serverRepo != null && serverRepo.isNotEmpty;
  late Map<String, dynamic> arabic;
  final key = GlobalKey();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('sans-serif', 'C:/Windows/Fonts/segoeui.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    arabic = translationsOf('ar', serverRepo: serverRepo);
    Directory(out!).createSync(recursive: true);
  });

  late _Server server;
  setUp(() {
    Hive.init(Directory.systemTemp.createTempSync('dp_shots_hive').path);
    server = _Server();
    GetIt.instance.registerSingleton<DioFactory>(server);
    DailyPrizeModule().registerDependencies(GetIt.instance);
    DailyTasksModule().registerDependencies(GetIt.instance);
  });
  tearDown(() async {
    dailyPrizeActionSlot.clear();
    AppThemeMode.setForTest(null);
    await GetIt.instance.reset();
  });

  Future<void> draw(WidgetTester t, String name, Widget Function() page, {required bool dark, required bool rtl, Future<void> Function()? after}) async {
    debugDisableShadows = false;
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    ConstantsManager.colorsNotifier.value++;
    t.view.physicalSize = const Size(375 * 3, 812 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await EasyLocalization.ensureInitialized();
      final box = await Hive.openBox(KeysManager.USER_BOX);
      await box.put(KeysManager.LANG_CODE_KEY, rtl ? 'ar' : 'en');
    });
    // The language is set BEFORE the first build: set after it, the first screen of a run was drawn in the language of the run before it.
    Localization.load(Locale(rtl ? 'ar' : 'en'), translations: Translations(rtl ? arabic : <String, dynamic>{}));
    await t.pumpWidget(EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'none',
      fallbackLocale: const Locale('en'),
      startLocale: Locale(rtl ? 'ar' : 'en'),
      assetLoader: _Texts(arabic),
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => AppLook(
          builder: (context, look) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: look.theme,
            darkTheme: look.theme,
            themeMode: look.themeMode,
            builder: (context, child) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: child!),
            onGenerateRoute: (s) {
              if (s.name == '/') {
                return MaterialPageRoute<void>(settings: s, builder: (_) => RepaintBoundary(key: key, child: page()));
              }
              return DailyTasksModule().generateRoute(s);
            },
          ),
        ),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    if (after != null) await after();
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    // a test clock does not run the image decoder: decode the coin for real before the picture is taken (the dialog itself warms it in the app)
    await t.runAsync(() => precacheImage(AssetImage(WalletAssets.coin), key.currentContext!));
    await t.runAsync(() => precacheImage(AssetImage(DailyPrizeAssets.dailyPrize), key.currentContext!));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/${rtl ? 'ar' : 'en'}_${dark ? 'dark' : 'light'}_$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
    debugDisableShadows = true;
  }

  Widget tasks() => const _TasksRoute();

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      final tag = '${rtl ? 'ar' : 'en'} ${dark ? 'dark' : 'light'}';

      testWidgets('daily login window with the tasks button ($tag)', (t) async {
        if (!enabled) return;
        final bloc = GetIt.instance<DailyPrizesBloc>();
        // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
        bloc.emit(bloc.state.copyWith(
          requestStateGetPrize: RequestState.loaded,
          dailyPrizesEntity: DailyPrizesEntity(
            currentDay: 3,
            totalDays: 2,
            isReceived: false,
            // what appgo-test answers: coin days carry the wallet's coin file name, the frames a storage path (a picture the test cannot download)
            gifts: [
              for (var d = 1; d <= 7; d++)
                GiftPerDayEntity(
                  day: d,
                  gift: d == 1 || d == 7
                      ? GiftEntity(name: rtl ? 'إطار لمدة ${d == 1 ? 11 : 7} أيام' : 'Frame for ${d == 1 ? 11 : 7} days', image: 'files/frame_$d.png')
                      : GiftEntity(name: rtl ? '${[0, 0, 500, 1000, 2000, 3000, 5000][d]} عملة' : '${[0, 0, 500, 1000, 2000, 3000, 5000][d]} coins', image: 'coin.png'),
                ),
            ],
          ),
        ));
        await draw(t, 'window', () => const Material(child: Center(child: DailyPrizeDialog(isNeedCompleteInfoDialog: false))), dark: dark, rtl: rtl);
      });

      testWidgets('tasks, loading ($tag)', (t) async {
        if (!enabled) return;
        server.answer = null;
        await draw(t, 'tasks_loading', tasks, dark: dark, rtl: rtl);
      });

      testWidgets('tasks, list ($tag)', (t) async {
        if (!enabled) return;
        server.answer = {
          'success': true,
          'message': 'ok',
          'data': {
            'total_points': 40,
            'days': [],
            'tasks': [
              _task(1, rtl ? 'زُر صفحة' : 'Visit a page', count: 3, progress: 1),
              _task(2, rtl ? 'اقضِ وقتًا في نشاط' : 'Spend time on an activity', count: 10, progress: 10, minutes: true),
              _task(3, rtl ? 'أضف صورة' : 'Add a photo', count: 1, progress: 1, collected: true),
            ],
          },
        };
        await draw(t, 'tasks_list', tasks, dark: dark, rtl: rtl);
      });

      testWidgets('tasks, empty ($tag)', (t) async {
        if (!enabled) return;
        server.answer = {'success': true, 'message': 'ok', 'data': {'total_points': 0, 'days': [], 'tasks': []}};
        await draw(t, 'tasks_empty', tasks, dark: dark, rtl: rtl);
      });

      testWidgets('tasks, error ($tag)', (t) async {
        if (!enabled) return;
        server.answer = DioException(requestOptions: RequestOptions(), type: DioExceptionType.connectionError);
        await draw(t, 'tasks_error', tasks, dark: dark, rtl: rtl);
      });
    }
  }
}

/// The route the add-on's button opens, built the way its module builds it.
class _TasksRoute extends StatelessWidget {
  const _TasksRoute();

  @override
  Widget build(BuildContext context) {
    final route = DailyTasksModule().generateRoute(const RouteSettings(name: '/daily_tasks_screen'))! as MaterialPageRoute<dynamic>;
    return route.builder(context);
  }
}
