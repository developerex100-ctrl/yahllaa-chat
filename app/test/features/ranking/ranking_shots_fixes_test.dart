import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/domain/entities/user_top_entity.dart';
import 'package:general/src/features/ranking/domain/rank_standing.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_games_mark.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_podium.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_row.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_self_row.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_standing_widget.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_tab_bar.dart';
import 'package:general/src/features/ranking/ranking_assets.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

import 'ranking_server_fake.dart';

/// What the screenshots of the ranking page showed (11-12):
///  - a failed board is drawn on the sheet, in the ink of a surface, not on the dark stage (it was dark on dark);
///  - the lucky board reads its figures with the lucky bag, on the self row, the podium and the rows alike (it was the game pad);
///  - a name with no badges leaves no empty row under it (a 100px hole between the name and "Top 1");
///  - the boards' tab row is scrollable: the board the edge cuts is reached by scrolling (more boards than the width holds, the ones other features register);
///  - a person with no picture gets the letter of their name.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_shots_fixes').path);
  late RankingServerAdapter server;

  setUp(() async {
    server = RankingServerAdapter();
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    RankingModule().registerDependencies(di);
  });
  tearDown(() async {
    await di.reset();
    Places.clear();
  });

  Future<void> open(WidgetTester tester, {int board = 1, double w = 390, double h = 844}) async {
    tester.view.physicalSize = Size(w, h);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => MaterialApp(home: RankScreen(initialIndex: board)),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Iterable<ImageWidget> iconsOf(WidgetTester tester, String asset) =>
      tester.widgetList<ImageWidget>(find.byType(ImageWidget)).where((w) => w.image == asset);

  testWidgets('a failed board is on the sheet with the ink of a surface, and offers a retry', (tester) async {
    server.fail = true;
    await open(tester);
    final error = find.byType(AppErrorView);
    expect(error, findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('rank_sheet')), matching: error), findsOneWidget, reason: 'the error panel is inside the sheet');
    final title = tester.widget<Text>(find.descendant(of: error, matching: find.byType(Text)).first);
    final ink = title.style?.color ?? DefaultTextStyle.of(tester.element(error)).style.color!;
    expect(ColorManager.contrastRatio(ink, AppRole.surface), greaterThanOrEqualTo(4.5), reason: 'the title reads on the sheet');
    final sheet = tester.getRect(find.byKey(const ValueKey('rank_sheet')));
    final panel = tester.getRect(error);
    expect(panel.top, greaterThanOrEqualTo(sheet.top));
    expect(panel.bottom, lessThanOrEqualTo(sheet.bottom + 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('every board has its own unit mark and the lucky board is not the game pad', (tester) async {
    final marks = {for (final board in [1, 2, 3, 5]) board: RankSelfRow.unitIconFor(board)};
    expect((marks[5] as ImageWidget).image, RankingAssets.rankLuckyIcon);
    expect(marks[3], isA<RankGamesMark>(), reason: 'the games board writes the one games icon');
    final pictures = {for (final e in marks.entries) if (e.value is ImageWidget) (e.value as ImageWidget).image};
    expect(pictures.length, 3, reason: 'wealth, charm and lucky read in three different pictures, games in the games icon');
  });

  testWidgets('on the lucky board the self row, the podium and the rows all write the lucky bag, never the game pad', (tester) async {
    await open(tester, board: 5);
    expect(iconsOf(tester, RankingAssets.rankLuckyIcon).length, greaterThanOrEqualTo(3), reason: 'the self row, the first place and a row');
    expect(find.byType(RankGamesMark), findsNothing, reason: 'no games icon on the lucky board');
    expect(find.descendant(of: find.byType(RankSelfRow), matching: find.byWidgetPredicate((w) => w is ImageWidget && w.image == RankingAssets.rankLuckyIcon)), findsOneWidget);
    expect(find.descendant(of: find.byType(RankRow), matching: find.byWidgetPredicate((w) => w is ImageWidget && w.image == RankingAssets.rankLuckyIcon)), findsWidgets);
  });

  testWidgets('a first place with no badges has no hole between the name and its standing, and a row with none centres its name', (tester) async {
    await open(tester);
    final name = tester.getRect(find.text('Layan').first);
    final standing = tester.getRect(find.descendant(of: find.byType(RankPodium), matching: find.byType(RankStandingWidget)));
    expect(standing.top - name.bottom, lessThanOrEqualTo(12), reason: 'the standing sits right under the name');
    final row = tester.getRect(find.byType(RankRow).first);
    final rowName = tester.getRect(find.text('Sami').first);
    expect((rowName.center.dy - row.center.dy).abs(), lessThanOrEqualTo(4), reason: 'the name is centred in its row');
  });

  testWidgets('the tab row of the boards scrolls: a board cut by the edge can be brought in whole', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = TabController(length: 8, vsync: const TestVSync());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => MaterialApp(
          home: Scaffold(body: TopTabBar(controller: controller, titleKeys: [for (var i = 0; i < 8; i++) 'Board number $i'])),
        ),
      ),
    );
    await tester.pump();
    expect(tester.getRect(find.text('Board number 7', skipOffstage: false)).right, greaterThan(360), reason: 'the last board starts off the edge');
    await tester.drag(find.byType(TopTabBar), const Offset(-4000, 0));
    await tester.pump(const Duration(milliseconds: 500));
    final last = tester.getRect(find.text('Board number 7'));
    expect(last.right, lessThanOrEqualTo(360), reason: 'scrolled to the end the last board is whole');
    expect(last.left, greaterThanOrEqualTo(0));
  });

  testWidgets('a person with no picture gets the letter of their name; one with a picture keeps the name for the letter when it fails', (tester) async {
    const standing = RankStanding(rank: 3, score: 5, scoreText: '5', isMe: true);
    Future<void> pump(String avatar) => tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: RankSelfRow(self: UserTopEntity(userId: 9, name: 'Yara', avatar: avatar, standing: standing), index: 2),
            ),
          ),
        ),
      ),
    );
    await pump('');
    await tester.pump();
    expect(find.text('Y'), findsOneWidget, reason: 'no picture: the first letter of the name');
    await pump('https://example.test/yara.png');
    await tester.pump();
    final avatar = tester.widget<UserImage>(find.byType(UserImage));
    expect(avatar.displayName, 'Yara', reason: 'a picture that fails to load falls back to the letter of this name');
  });
}
