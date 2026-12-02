// What each look of the ranking page (`ranking.board`) draws, as pictures kept in `goldens/ranking_looks` and compared pixel for pixel:
// `classic` (the first design, what a default install draws) and `unified` (one design for every board), the Wealth board full (light and dark, left to right and right to left, at 390 wide x1.0
// and at 360 wide x1.3) and the board nobody has scored on (light, both directions, 390 wide).
//
// The classic pictures were drawn from the code before the unified page replaced it (fb9cb7aaf^) and the unified ones from the page that
// replaced it (aeb04d020), each in a clean copy of that commit, and they have not been redrawn since: the code here has to give the same
// bytes. Fonts are the same on every machine (test/support/golden_fonts.dart). The right-to-left pictures are Arabic: the texts are the
// server's (I18N_SERVER_REPO names the backend checkout; without it those pictures are skipped).
import 'dart:io';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/animated_asset_renderers.dart'; // LOOKONLY
import 'package:general/src/core/base/look.dart'; // LOOKONLY
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/animated_media/animation_player_module.dart'; // LOOKONLY
import 'package:general/src/features/ranking/ranking_looks.dart'; // LOOKONLY
import 'package:general/src/features/ranking/ranking_module.dart';

import '../../support/golden_fonts.dart';
import '../../support/translation_files.dart';
import 'ranking_server_fake.dart';
import '../../support/settle_cache_spaces.dart';

//SCREEN
Widget screenOf(String look, int index) => RankBoardLookBuilder(initialIndex: index); // SCREENFN

void chooseLook(String look) => Look.apply(look == 'classic' ? const <String, String>{} : <String, String>{'ranking.board': look}); // the point as feature.json declares it, not the constant under test // LOOKONLY

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  final context = tester.element(find.byType(Scaffold).first);
  final pictures = [
    for (final dir in ['lib/src/features/ranking/assets', 'lib/src/components/board_standing/assets'])
      if (Directory(dir).existsSync())
        for (final f in Directory(dir).listSync(recursive: true).whereType<File>())
          if (RegExp(r'\.(png|webp|jpe?g)$', caseSensitive: false).hasMatch(f.path)) f.path.replaceAll('\\', '/'),
  ]..sort();
  await tester.runAsync(() => Future.wait([for (final p in pictures) precacheImage(AssetImage(p), context)]));
  // The animated frames of the classic podium load off the test clock: give them real time to be on the screen before the picture.
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late RankingServerAdapter server;

  setUpAll(() async {
    await loadGoldenFonts();
    tmp = Directory.systemTemp.createTempSync('ranking_looks_goldens');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await settleCacheSpaces();
    await Hive.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // the OS cleans its temp folder
    }
  });

  setUp(() async {
    server = RankingServerAdapter()
      ..topUsers = {
        'sender': ['', '', ''],
        'receiver': ['', '', ''],
        'room': ['', '', ''],
        'top_cp': <dynamic>[],
        'top_gamer': <dynamic>[],
      };
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    lookRegistry.clear(); // LOOKONLY
    Look.reset(); // LOOKONLY
    RankingModule().registerDependencies(di);
    AnimationPlayerModule().registerDependencies(di); // LOOKONLY (the animated-media feature plays the podium frames; in the old tree the page played them itself)
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    Look.reset(); // LOOKONLY
    animatedAssetRenderers.clear(); // LOOKONLY
    await di.reset();
    Places.clear();
  });

  final skipRtl = (Platform.environment['I18N_SERVER_REPO'] ?? '').isEmpty;

  for (final look in ['classic', 'unified']) {
    for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
      for (final rtl in [false, true]) {
        for (final (width, scale) in [(390.0, 1.0), (360.0, 1.3)]) {
          for (final state in ['wealth', 'empty']) {
            if (state == 'empty' && (theme == ThemeChoice.dark || width != 390)) continue; // the empty board: the light look at 390 is enough
            final name = 'board_${look}_${state}_${theme.name}_${rtl ? 'rtl' : 'ltr'}_x${scale}_${width.toInt()}';
            testWidgets(name, skip: rtl && skipRtl, (tester) async {
              Localization.load(Locale(rtl ? 'ar' : 'en'),
                  translations: Translations(rtl ? translationsOf('ar') : <String, dynamic>{}));
              await tester.runAsync(() => Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, rtl ? 'ar' : 'en'));
              server.full = state == 'wealth';
              chooseLook(look); // LOOKONLY
              AppThemeMode.setForTest(theme);
              ConstantsManager.colorsNotifier.value++;
              tester.view.physicalSize = Size(width, 844);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.reset);
              final key = GlobalKey();
              await tester.pumpWidget(
                ScreenUtilInit(
                  designSize: const Size(390, 844),
                  builder: (_, __) => MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: goldenTheme(ThemeData(fontFamily: 'AppFont')),
                    builder: (context, c) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                      child: Directionality(
                        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                        child: DefaultTextStyle.merge(
                            style: const TextStyle(fontFamily: 'AppFont', fontFamilyFallback: ['NotoSansArabic']), child: c!),
                      ),
                    ),
                    home: RepaintBoundary(key: key, child: screenOf(look, 1)),
                  ),
                ),
              );
              await settle(tester);
              tester.takeException();
              await expectLater(find.byKey(key), matchesGoldenFile('goldens/ranking_looks/$name.png'));
            });
          }
        }
      }
    }
  }
}
