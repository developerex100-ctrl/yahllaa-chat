// Not a regression test: a SCREENSHOT TOOL for the ranking screens, drawn the way a phone draws them: the app's own theme (`AppLook`, as
// `app.dart` builds it), the design size of `app.dart` (400x900) on a 400x900 frame, a 2.75 pixel ratio, soft shadows, the app's own font
// (`AppFont` is the NotoSans of assets/fonts/app, `Roboto` the one the SDK ships; NotoSans has no Arabic, so the sans-serif that
// `TextWidget` falls back to is Arial here, the nearest thing to what a phone brings), every picture of
// the feature decoded before the picture is taken (an asset is decoded off the test clock; without that the first shot of a run comes out
// with no picture), the colours of one identity and one look, in English (left to right, the keys themselves, which are the English
// source text of the app) or in Arabic (right to left, the words the app ships, over the server's own Arabic of the feature when it is
// given). It does nothing unless RANKING_SHOTS_DIR (where the PNGs go) and RANKING_ROLES_DIR (one `<identity>.json` per identity,
// {light:{roles}, dark:{roles}}, the shape the server's PanelPalette computes) are both set. Optional: RANKING_SHOTS_IDS (comma
// separated, default `red,yellow_cream`), RANKING_SHOTS_LANG (`en`, the default, or `ar`), RANKING_SHOTS_LOOKS (`light,dark`) and
// RANKING_SERVER_REPO (the backend checkout: the Arabic of `Modules/Ranking/Resources/i18n/app/ar.json` goes over the app's own).
//
// The boards are the server's real answer (Modules/Ranking RankingService::prepareResponse, hydrated rows of transformData), full and
// empty, every top tab pressed.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/ranking/presentation/home_cards/ranking_home_cards.dart';
import 'package:general/src/features/ranking/presentation/home_cards/srr_carousel_widget.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/ranking/ranking_strings.dart';

import '../../support/translation_files.dart';
import 'ranking_server_fake.dart';
import '../../support/settle_cache_spaces.dart';

Future<void> _font(String family, List<String> paths) async {
  final files = [for (final p in paths) File(p)];
  if (files.any((f) => !f.existsSync())) return;
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  await l.load();
}

Future<void> _shot(WidgetTester tester, String file) async {
  await tester.runAsync(() async {
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final img = await layer.toImage(view.paintBounds, pixelRatio: 2.75);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    File(file).writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

/// Real shadows (the glows are shadows): flutter_test turns them off, and checks at the end of every test that they are off again.
Future<void> _withShadows(Future<void> Function() body) async {
  debugDisableShadows = false;
  try {
    await body();
  } finally {
    debugDisableShadows = true;
  }
}

/// Every picture the ranking screens can draw: what the feature and the standing label ship.
final List<String> _pictures = [
  for (final dir in ['lib/src/features/ranking/assets', 'lib/src/components/board_standing/assets'])
    if (Directory(dir).existsSync())
      for (final f in Directory(dir).listSync(recursive: true).whereType<File>())
        if (RegExp(r'\.(png|webp|jpe?g)$', caseSensitive: false).hasMatch(f.path)) f.path.replaceAll('\\', '/'),
]..sort();

/// Lets the screen draw, then decodes every picture of the feature (off the test clock: an asset the screen asked for is not on the frame
/// until it is decoded, and the first shot of a run used to come out with no picture), then lets the frames land.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  final context = tester.element(find.byType(Scaffold).first);
  await tester.runAsync(() => Future.wait([for (final p in _pictures) precacheImage(AssetImage(p), context)]));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final out = Platform.environment['RANKING_SHOTS_DIR'];
  final rolesDir = Platform.environment['RANKING_ROLES_DIR'];
  final ids = (Platform.environment['RANKING_SHOTS_IDS'] ?? 'red,yellow_cream').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  final lang = (Platform.environment['RANKING_SHOTS_LANG'] ?? 'en').trim();
  if (lang != 'ar' && lang != 'en') throw ArgumentError.value(lang, 'RANKING_SHOTS_LANG', 'ar or en');
  final looks = (Platform.environment['RANKING_SHOTS_LOOKS'] ?? 'light,dark').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  final serverRepo = Platform.environment['RANKING_SERVER_REPO'];
  final enabled = out != null && out.isNotEmpty && rolesDir != null && rolesDir.isNotEmpty;
  final arabic = lang == 'ar';

  late RankingServerAdapter server;
  late Directory hiveDir;

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', [for (final w in ['Regular', 'Medium', 'Bold']) 'assets/fonts/app/NotoSans-$w.ttf']);
    await _font('Roboto', [for (final w in ['regular', 'medium', 'bold']) 'C:/flutter/bin/cache/artifacts/material_fonts/roboto-$w.ttf']);
    await _font('sans-serif', ['C:/Windows/Fonts/arial.ttf']);
    await _font('MaterialIcons', ['C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf']);
    Directory(out).createSync(recursive: true);
    hiveDir = Directory.systemTemp.createTempSync('ranking_shots_hive_');
    Hive.init(hiveDir.path);
    await Hive.openBox(KeysManager.USER_BOX);
    await Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, lang);
    // English loads no words at all: the key of a text is its English source. Arabic is what the app ships, and over it what the server
    // sends for this feature (the merged map takes the last file that defines a key).
    final words = <String, dynamic>{};
    if (arabic) {
      words.addAll(translationsOf('ar'));
      if (serverRepo != null && serverRepo.isNotEmpty) {
        final module = File('$serverRepo/Modules/Ranking/Resources/i18n/app/ar.json');
        if (!module.existsSync()) throw StateError('no ${module.path}');
        words.addAll(jsonDecode(module.readAsStringSync()) as Map<String, dynamic>);
      }
    }
    Localization.load(Locale(lang), translations: Translations(words));
  });

  tearDownAll(() async {
    if (!enabled) return;
    await settleCacheSpaces();
    await Hive.close();
    try {
      hiveDir.deleteSync(recursive: true);
    } on FileSystemException {
      // The temp folder is the OS's to clean.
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
    RankingModule().registerDependencies(di);
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    await di.reset();
    Places.clear();
  });

  void installIdentity(String name) {
    final roles = jsonDecode(File('$rolesDir/$name.json').readAsStringSync()) as Map<String, dynamic>;
    PanelColors.install({'version': name, 'light': roles['light'], 'dark': roles['dark']});
  }

  Future<void> pump(WidgetTester tester, Widget screen, {required String name, required bool dark}) async {
    installIdentity(name);
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    ConstantsManager.colorsNotifier.value++;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => AppLook(
          builder: (context, l) => MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: Locale(lang),
            theme: l.theme,
            darkTheme: l.theme,
            themeMode: l.themeMode,
            builder: (ctx, w) => Directionality(textDirection: arabic ? TextDirection.rtl : TextDirection.ltr, child: w!),
            home: screen,
          ),
        ),
      ),
    );
    await _settle(tester);
  }

  final boards = [
    ('wealth', RankingStrings.wealth),
    ('charm', RankingStrings.charm),
    ('games', RankingStrings.games),
    ('lucky', RankingStrings.lucky),
  ];

  for (final name in ids) {
    for (final look in looks) {
      final dark = look == 'dark';
      final stem = '$out/${name}_${look}_$lang';

      for (final skin in ['new']) {
        testWidgets('${name}_${look}_${lang}_${skin}_boards', (tester) => _withShadows(() async {
          if (!enabled) return;
          await pump(
            tester,
            const RankScreen(initialIndex: 1),
            name: name,
            dark: dark,
          );
          for (final b in boards) {
            await tester.tap(find.text(b.$2.tr()).first);
            await _settle(tester);
            await _shot(tester, '${stem}_${skin}_${b.$1}.png');
          }
        }));

        // The screen opened straight on Room, the way the home carousel's Room card opens it: nothing taps a tab first.
        testWidgets('${name}_${look}_${lang}_${skin}_room_firstopen', (tester) => _withShadows(() async {
          if (!enabled) return;
          await pump(tester, const RankScreen(initialIndex: 0), name: name, dark: dark);
          await _shot(tester, '${stem}_${skin}_room_firstopen.png');
        }));

        // A server nobody has scored on yet: the Wealth board with no rows.
        testWidgets('${name}_${look}_${lang}_${skin}_empty', (tester) => _withShadows(() async {
          if (!enabled) return;
          server.full = false;
          await pump(tester, const RankScreen(initialIndex: 1), name: name, dark: dark);
          await _shot(tester, '${stem}_${skin}_empty.png');
        }));
      }

      testWidgets('${name}_${look}_${lang}_home', (tester) => _withShadows(() async {
        if (!enabled) return;
        await pump(
          tester,
          const Scaffold(body: Column(children: [SizedBox(height: 60), RankingHomeCards(), SizedBox(height: 24), SRRCarouselWidget()])),
          name: name,
          dark: dark,
        );
        di<FetchTopUserImageBloc>().add(const FetchTopUserImageEvent());
        await _settle(tester);
        // The stars carousel slides on by itself every 5 s, and the page in the middle is the whole one (the two beside it are cut): one shot
        // for each of its four pages, the first page under the plain name.
        final pages = [
          ('', RankingStrings.charmStar),
          ('_wealth', RankingStrings.wealthStar),
          ('_game', RankingStrings.gameStar),
        ];
        for (var i = 0; i < pages.length; i++) {
          final title = find.text(pages[i].$2.tr());
          // Frame by frame until the page is the one in the middle (the carousel's own clock decides when it slides, every 5 s, 0.6 s a
          // slide), then the rest of the slide: the next one is 4 s away, so nothing moves under the shot.
          for (var f = 0; f < 200; f++) {
            if (title.evaluate().isNotEmpty && (tester.getCenter(title).dx - 200).abs() < 2) break;
            await tester.pump(const Duration(milliseconds: 50));
          }
          for (var f = 0; f < 3; f++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(title, findsOneWidget, reason: 'the title of page $i is on the screen');
          expect(tester.getCenter(title).dx, closeTo(200, 2), reason: 'page $i is the one in the middle');
          await _shot(tester, '${stem}_home${pages[i].$1}.png');
        }
      }));
    }
  }
}
