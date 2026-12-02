// The three frames of the podium are pictures the admin can swap from the panel (`ranking.frame.<board>.<place>`, twelve keys: four boards, three
// places). A link for the key is drawn in the place of the bundled frame; no link keeps the bundled one, and a board with no style of its own has no key.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/domain/entities/user_top_entity.dart';
import 'package:general/src/features/ranking/domain/rank_standing.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_podium.dart';
import 'package:general/src/features/ranking/ranking_frames.dart';
import 'package:hive/hive.dart';

const _top = [
  UserTopEntity(userId: 11, name: 'Layan', avatar: '', standing: RankStanding(rank: 1)),
  UserTopEntity(userId: 12, name: 'Dana', avatar: '', standing: RankStanding(rank: 2)),
  UserTopEntity(userId: 13, name: 'Rami', avatar: '', standing: RankStanding(rank: 3)),
];

Finder _upload(String link) => find.byKey(ValueKey('up:$link'));

Widget _podium(int? board) => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder: (_, __) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: RankPodium(top: _top, legacyIndex: board)))),
);

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('ranking_podium_frames').path));
  setUp(() {
    RemoteIcons.reset();
    RemoteIcons.keepOnDevice = false;
    AppFeatureIcon.uploadBuilder = (url, size, fit, onLoaded) => SizedBox(key: ValueKey('up:$url'), width: 10, height: 10);
  });
  tearDown(() {
    RemoteIcons.reset();
    AppFeatureIcon.uploadBuilder = null;
  });

  test('twelve keys: wealth, charm, games and lucky, three places each; the other boards have none', () {
    final keys = <String>{
      for (final b in [1, 2, 3, 5])
        for (final p in [1, 2, 3]) RankingFrames.key(b, p)!,
    };
    expect(keys.length, 12);
    expect(RankingFrames.key(1, 1), 'ranking.frame.wealth.first');
    expect(RankingFrames.key(2, 2), 'ranking.frame.charm.second');
    expect(RankingFrames.key(3, 3), 'ranking.frame.games.third');
    expect(RankingFrames.key(5, 1), 'ranking.frame.lucky.first');
    expect(RankingFrames.key(4, 1), isNull);
    expect(RankingFrames.key(6, 1), isNull);
    expect(RankingFrames.key(null, 1), isNull);
    expect(RankingFrames.key(1, 4), isNull);
  });

  testWidgets('a link for each place of the board is drawn, once per place', (t) async {
    RemoteIcons.apply({
      'app_icons': {
        'ranking.frame.charm.first': 'https://cdn.example.test/c1.webp',
        'ranking.frame.charm.second': 'https://cdn.example.test/c2.webp',
        'ranking.frame.charm.third': 'https://cdn.example.test/c3.webp',
      },
    });
    await t.pumpWidget(_podium(2));
    for (final n in [1, 2, 3]) {
      expect(_upload('https://cdn.example.test/c$n.webp'), findsOneWidget, reason: 'place $n');
    }
  });

  testWidgets('a link of another board is not drawn', (t) async {
    RemoteIcons.apply({
      'app_icons': {'ranking.frame.wealth.first': 'https://cdn.example.test/w1.webp'},
    });
    await t.pumpWidget(_podium(2));
    expect(_upload('https://cdn.example.test/w1.webp'), findsNothing);
    await t.pumpWidget(_podium(1));
    expect(_upload('https://cdn.example.test/w1.webp'), findsOneWidget);
  });

  testWidgets('no link (or an empty one): the bundled frames are drawn and nothing is uploaded', (t) async {
    RemoteIcons.apply({
      'app_icons': {'ranking.frame.wealth.first': '  '},
    });
    await t.pumpWidget(_podium(1));
    expect(find.byKey(const ValueKey('rank_first_frame')), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey && (w.key! as ValueKey).value.toString().startsWith('up:')), findsNothing);
    expect(find.byType(Image), findsWidgets, reason: 'the bundled pictures stay');
  });

  testWidgets('a server that sends no app_icons leaves the bundled frames', (t) async {
    RemoteIcons.apply(<String, dynamic>{});
    await t.pumpWidget(_podium(3));
    expect(find.byWidgetPredicate((w) => w.key is ValueKey && (w.key! as ValueKey).value.toString().startsWith('up:')), findsNothing);
  });
}
