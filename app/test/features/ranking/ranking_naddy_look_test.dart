// The Naddy Star look of the ranking page (`ranking.board` = `naddy`): what it draws (the light row of boards, the gold period capsule without the hour, the first place under its wide
// frame, the second and third on two cards, dark rows, the reader's gold bar) and what it keeps (the same boards, the same data, the prizes gift). The picture of the page is written to
// NADDY_SHOTS_DIR when that is set (the server run brings it back with REMOTE_PULL).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/animated_asset_renderers.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/animated_media/animation_player_module.dart';
import 'package:general/src/features/ranking/presentation/naddy/naddy_board_view.dart';
import 'package:general/src/features/ranking/ranking_assets.dart';
import 'package:general/src/features/ranking/ranking_looks.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

import '../../support/golden_fonts.dart';
import '../../support/settle_cache_spaces.dart';
import '../../support/translation_files.dart';
import 'ranking_server_fake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late RankingServerAdapter server;

  setUpAll(() async {
    await loadGoldenFonts();
    tmp = Directory.systemTemp.createTempSync('ranking_naddy_look');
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
    server = RankingServerAdapter()..topUsers = {'sender': ['', '', ''], 'receiver': ['', '', ''], 'room': ['', '', ''], 'top_cp': <dynamic>[], 'top_gamer': <dynamic>[]};
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    lookRegistry.clear();
    Look.reset();
    registerThemePalettes();
    RankingModule().registerDependencies(di);
    AnimationPlayerModule().registerDependencies(di);
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    Look.reset();
    animatedAssetRenderers.clear();
    await di.reset();
    Places.clear();
  });

  Future<GlobalKey> pumpPage(WidgetTester tester, {required bool rtl, double width = 360, bool full = true, String look = 'naddy'}) async {
    Localization.load(Locale(rtl ? 'ar' : 'en'), translations: Translations(rtl ? translationsOf('ar') : <String, dynamic>{}));
    await tester.runAsync(() => Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, rtl ? 'ar' : 'en'));
    server.full = full;
    Look.apply({themesPalettePoint: 'nuo', kRankingBoardPoint: look});
    AppThemeMode.setForTest(ThemeChoice.light);
    ConstantsManager.colorsNotifier.value++;
    tester.view.physicalSize = Size(width * 3, 780 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: goldenTheme(ThemeData(fontFamily: 'AppFont')),
          builder: (context, c) => Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'AppFont', fontFamilyFallback: ['NotoSansArabic']), child: c!),
          ),
          home: RepaintBoundary(key: key, child: const RankBoardLookBuilder(initialIndex: 1)),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final context = tester.element(find.byType(Scaffold).first);
    await tester.runAsync(() async {
      for (final p in [
        RankingAssets.naddyStage, RankingAssets.naddyFrame1, RankingAssets.naddyFrame2, RankingAssets.naddyFrame3, RankingAssets.naddyCardBlue, RankingAssets.naddyCardRose,
        RankingAssets.naddyRow, RankingAssets.naddySelf, RankingAssets.naddyCapsule, RankingAssets.naddyPill, RankingAssets.naddyGift,
      ]) {
        await precacheImage(AssetImage(p), context);
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    tester.takeException();
    return key;
  }

  Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
    final dir = Platform.environment['NADDY_SHOTS_DIR'];
    if (dir == null || dir.isEmpty) return;
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      Directory(dir).createSync(recursive: true);
      File('$dir/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  for (final rtl in [true, false]) {
    testWidgets('the page draws the look: capsule of three periods, three places, the rows and the reader bar (${rtl ? 'rtl' : 'ltr'})', (tester) async {
      final key = await pumpPage(tester, rtl: rtl);
      expect(find.byKey(const ValueKey('naddy_period_capsule')), findsOneWidget);
      expect(find.text('Hourly'), findsNothing, reason: 'the look has day, week and month');
      expect(find.byKey(const ValueKey('rank_first_frame')), findsOneWidget);
      expect(find.byKey(const ValueKey('rank_frame_2')), findsOneWidget);
      expect(find.byKey(const ValueKey('rank_frame_3')), findsOneWidget);
      expect(find.byKey(const ValueKey('naddy_card_2')), findsOneWidget);
      expect(find.byKey(const ValueKey('naddy_card_3')), findsOneWidget);
      expect(find.byType(NaddyRow), findsWidgets);
      expect(find.byKey(const ValueKey('naddy_self_bar')), findsOneWidget);
      // the second place is at the left and the third at the right, whatever the direction
      expect(tester.getCenter(find.byKey(const ValueKey('naddy_card_2'))).dx, lessThan(tester.getCenter(find.byKey(const ValueKey('naddy_card_3'))).dx));
      expect(tester.takeException(), isNull);
      await shot(tester, key, 'naddy_rank_${rtl ? 'rtl' : 'ltr'}');
    });
  }

  testWidgets('a board nobody has scored on draws a notice, not the podium', (tester) async {
    await pumpPage(tester, rtl: false, full: false);
    expect(find.byKey(const ValueKey('rank_first_frame')), findsNothing);
    expect(find.byKey(const ValueKey('naddy_period_capsule')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the other looks are untouched: the unified page has no capsule and keeps its four periods', (tester) async {
    await pumpPage(tester, rtl: false, look: 'unified');
    expect(find.byKey(const ValueKey('naddy_period_capsule')), findsNothing);
    expect(find.byKey(const ValueKey('naddy_self_bar')), findsNothing);
    expect(find.text('Hourly'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Real data: the places with a score, a VIP plate, levels, badges and a country; the rows from the fourth; a row the server sent no figure for.
  Map<String, dynamic> person(int rank, String name, {int? score, String flag = 'https://flags.test/eg.png'}) => {
        ...rankingRow(rank, name, score: score, vipImg: 'https://img.test/vip$rank.png', vipAspect: 3.2),
        'sender_level_img': 'https://img.test/s$rank.png',
        'receiver_level_img': 'https://img.test/r$rank.png',
        'achievement_images': [
          {'image': 'https://img.test/a$rank.png'},
        ],
        'country': {'flag': flag},
        'color_name': '',
      };

  Map<String, dynamic> realBoard() => {
        'user': {...rankingSelfCard(rank: 6, score: 1400), 'country': {'flag': 'https://flags.test/eg.png'}},
        'top': [person(1, 'Layan', score: 5600000), person(2, 'Dana', score: 2200000), person(3, 'Rami', score: 1600000)],
        'other': [person(4, 'Sami', score: 1400), person(5, 'Noor'), {...person(6, 'Owner', score: 1400), 'is_me': true}],
        'others_pagination': null,
      };

  void registerBadgePlaces() {
    Places.register('levels.badge', PlaceEntry(id: 'levels', data: {'builder': (BuildContext c, Map<String, Object?> a) => SizedBox(key: ValueKey('level_${a['image']}'), width: 20, height: 12)}));
    Places.register('vip.badge', PlaceEntry(id: 'vip', data: {'builder': (BuildContext c, Map<String, Object?> a) => SizedBox(key: ValueKey('vip_${a['image']}'), width: 30, height: 12)}));
  }

  Finder inPlace(int place, Finder what) => find.descendant(of: find.byKey(ValueKey('naddy_place_$place')), matching: what);

  testWidgets('real data: the short figures, the unit icon, the plates, the badges and the flag of each of the three places', (tester) async {
    registerBadgePlaces();
    server.board = realBoard();
    await pumpPage(tester, rtl: false);
    // the figure of each place is its own, short, with the unit icon after it
    expect(inPlace(1, find.text('5.6M')), findsOneWidget);
    expect(inPlace(2, find.text('2.2M')), findsOneWidget);
    expect(inPlace(3, find.text('1.6M')), findsOneWidget);
    for (final place in [1, 2, 3]) {
      expect(inPlace(place, find.byType(ImageWidget)), findsOneWidget, reason: 'the unit icon of place $place');
      expect(inPlace(place, find.byKey(ValueKey('vip_https://img.test/vip$place.png'))), findsOneWidget, reason: 'the VIP plate of place $place');
      expect(inPlace(place, find.byKey(ValueKey('level_https://img.test/s$place.png'))), findsOneWidget);
      expect(inPlace(place, find.byKey(ValueKey('level_https://img.test/r$place.png'))), findsOneWidget);
      expect(inPlace(place, find.byKey(ValueKey('naddy_flag_${1000 + place}'))), findsOneWidget, reason: 'the flag of place $place');
    }
    // the cards: the second is the blue one at the left, the third the rose one at the right
    DecorationImage cardArt(int place) => (tester.widget<DecoratedBox>(find.descendant(of: find.byKey(ValueKey('naddy_card_$place')), matching: find.byType(DecoratedBox))).decoration as BoxDecoration).image!;
    expect((cardArt(2).image as AssetImage).assetName, RankingAssets.naddyCardBlue);
    expect((cardArt(3).image as AssetImage).assetName, RankingAssets.naddyCardRose);
    expect(tester.getCenter(find.byKey(const ValueKey('naddy_card_2'))).dx, lessThan(tester.getCenter(find.byKey(const ValueKey('naddy_card_3'))).dx));
    // the rows from the fourth: the figure (short), the badges, the flag; the row with no figure draws none and no unit icon
    final rows = find.byType(NaddyRow);
    expect(rows, findsAtLeastNWidgets(2));
    expect(find.descendant(of: rows.at(0), matching: find.text('1.4K')), findsOneWidget);
    expect(find.descendant(of: rows.at(0), matching: find.byType(ImageWidget)), findsOneWidget);
    expect(find.descendant(of: rows.at(0), matching: find.byKey(const ValueKey('vip_https://img.test/vip4.png'))), findsOneWidget);
    expect(find.descendant(of: rows.at(0), matching: find.byKey(const ValueKey('level_https://img.test/s4.png'))), findsOneWidget);
    expect(find.descendant(of: rows.at(0), matching: find.byKey(const ValueKey('naddy_flag_1004'))), findsOneWidget);
    expect(find.descendant(of: rows.at(1), matching: find.byType(ImageWidget)), findsNothing, reason: 'no figure sent: no unit icon either');
    expect(find.descendant(of: rows.at(1), matching: find.text('Noor')), findsOneWidget);
    // the reader's bar
    final bar = find.byKey(const ValueKey('naddy_self_bar'));
    expect(find.descendant(of: bar, matching: find.text('1.4K')), findsOneWidget);
    expect(find.descendant(of: bar, matching: find.text('6')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a person with no badge and no country draws a plain line: no plates, no flag', (tester) async {
    registerBadgePlaces();
    final bare = {...rankingRow(1, 'Layan', score: 900), 'vip_level_img': '', 'sender_level_img': '', 'receiver_level_img': '', 'achievement_images': <dynamic>[], 'country': null};
    server.board = {...realBoard(), 'top': [bare, person(2, 'Dana', score: 2200000), person(3, 'Rami', score: 1600000)]};
    await pumpPage(tester, rtl: false);
    expect(inPlace(1, find.text('900')), findsOneWidget);
    expect(inPlace(1, find.byKey(const ValueKey('vip_'))), findsNothing);
    expect(find.byKey(const ValueKey('naddy_flag_1001')), findsNothing);
    expect(inPlace(2, find.byKey(const ValueKey('vip_https://img.test/vip2.png'))), findsOneWidget);
  });
}
