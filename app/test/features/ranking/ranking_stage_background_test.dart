// The background behind the podium is a picture the admin can swap for each board (`ranking.background.<board>`, the same in every period): the one of the
// open board is drawn, it follows the board being swiped to, and a board with no upload (or one the panel cannot swap) keeps the stage the app ships.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_stage_background.dart';
import 'package:general/src/features/ranking/ranking_assets.dart';
import 'package:general/src/features/ranking/ranking_frames.dart';
import 'package:hive/hive.dart';

const _boards = [1, 2, 3, 4, 5];

Finder _upload(String link) => find.byKey(ValueKey('up:$link'));

Finder get _anyUpload =>
    find.byWidgetPredicate((w) => w.key is ValueKey && (w.key! as ValueKey).value.toString().startsWith('up:'));

Finder get _stage => find.byWidgetPredicate(
  (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == RankingAssets.stage,
);

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('ranking_stage_bg').path));
  setUp(() {
    RemoteIcons.reset();
    RemoteIcons.keepOnDevice = false;
    AppFeatureIcon.uploadBuilder = (url, size, fit, onLoaded) => SizedBox(key: ValueKey('up:$url'), width: 10, height: 10);
  });
  tearDown(() {
    RemoteIcons.reset();
    AppFeatureIcon.uploadBuilder = null;
  });

  Future<TabController> pump(WidgetTester t) async {
    final c = TabController(length: _boards.length, vsync: const TestVSync());
    addTearDown(c.dispose);
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: RankStageBackground(controller: c, legacyIndexes: _boards))),
    );
    return c;
  }

  test('one background key for each of the four boards; the others have none', () {
    expect(RankingFrames.backgroundKey(1), 'ranking.background.wealth');
    expect(RankingFrames.backgroundKey(2), 'ranking.background.charm');
    expect(RankingFrames.backgroundKey(3), 'ranking.background.games');
    expect(RankingFrames.backgroundKey(5), 'ranking.background.lucky');
    expect(RankingFrames.backgroundKey(4), isNull);
    expect(RankingFrames.backgroundKey(6), isNull);
    expect(RankingFrames.backgroundKey(null), isNull);
  });

  testWidgets('the background of the open board is drawn over the stage, and it follows the tab', (t) async {
    RemoteIcons.apply({
      'app_icons': {
        'ranking.background.wealth': 'https://cdn.example.test/w.webp',
        'ranking.background.charm': 'https://cdn.example.test/c.webp',
      },
    });
    final c = await pump(t);
    expect(_upload('https://cdn.example.test/w.webp'), findsOneWidget);
    expect(_upload('https://cdn.example.test/c.webp'), findsNothing);

    c.index = 1;
    await t.pumpAndSettle();
    expect(_upload('https://cdn.example.test/c.webp'), findsOneWidget);
    expect(_upload('https://cdn.example.test/w.webp'), findsNothing);
  });

  testWidgets('a board with no upload keeps the stage the app ships, so does one the panel cannot swap', (t) async {
    RemoteIcons.apply({
      'app_icons': {'ranking.background.wealth': 'https://cdn.example.test/w.webp'},
    });
    final c = await pump(t);
    c.index = 2; // games: no upload
    await t.pumpAndSettle();
    expect(_anyUpload, findsNothing);
    expect(_stage, findsOneWidget);

    c.index = 3; // the agency board: no key at all
    await t.pumpAndSettle();
    expect(_anyUpload, findsNothing);
    expect(_stage, findsOneWidget);
  });

  testWidgets('a server that sends no app_icons leaves the stage on every board', (t) async {
    RemoteIcons.apply(<String, dynamic>{});
    final c = await pump(t);
    for (var i = 0; i < _boards.length; i++) {
      c.index = i;
      await t.pumpAndSettle();
      expect(_anyUpload, findsNothing, reason: 'board $i');
      expect(_stage, findsOneWidget, reason: 'board $i');
    }
  });

  testWidgets('half way through a swipe the background is the one of the board the page is nearer to, not the one the controller still holds', (t) async {
    RemoteIcons.apply({
      'app_icons': {
        'ranking.background.wealth': 'https://cdn.example.test/w.webp',
        'ranking.background.charm': 'https://cdn.example.test/c.webp',
      },
    });
    final c = await pump(t);
    expect(c.index, 0);

    c.offset = 0.4; // animation.value 0.4: still nearer to the first board
    await t.pumpAndSettle();
    expect(_upload('https://cdn.example.test/w.webp'), findsOneWidget);

    c.offset = 0.6; // animation.value 0.6: nearer to the second board; c.index is still 0
    await t.pumpAndSettle();
    expect(c.index, 0, reason: 'the controller has not changed its index yet');
    expect(_upload('https://cdn.example.test/c.webp'), findsOneWidget);
    expect(_upload('https://cdn.example.test/w.webp'), findsNothing);
  });

  testWidgets('a link that is a video is never drawn: the ranking takes pictures only, so the bundled stage stays', (t) async {
    RemoteIcons.apply({
      'app_icons': {'ranking.background.wealth': 'https://cdn.example.test/old.mp4?v=3'},
    });
    await pump(t);
    expect(_anyUpload, findsNothing);
    expect(_stage, findsOneWidget);
  });

  testWidgets('a picture upload is still drawn over the stage', (t) async {
    RemoteIcons.apply({
      'app_icons': {'ranking.background.wealth': 'https://cdn.example.test/w.webp?v=1'},
    });
    await pump(t);
    expect(_upload('https://cdn.example.test/w.webp?v=1'), findsOneWidget);
  });
}
