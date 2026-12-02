// The pictures the panel can swap (the three frames of the podium and the background behind it) reach the page: the screen hands each board its own
// style slot, so the board that is open draws ITS frames and ITS background, and the other boards' uploads are not drawn on it.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

import 'ranking_server_fake.dart';

const _base = 'https://cdn.example.test/';

Finder _up(String name) => find.byKey(ValueKey('up:$_base$name.webp'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_screen_pictures').path);
  late RankingServerAdapter server;

  setUp(() async {
    server = RankingServerAdapter();
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    RankingModule().registerDependencies(di);
    RemoteIcons.reset();
    RemoteIcons.keepOnDevice = false;
    AppFeatureIcon.uploadBuilder = (url, size, fit, onLoaded) => SizedBox(key: ValueKey('up:$url'), width: 10, height: 10);
    RemoteIcons.apply({
      'app_icons': {
        for (final b in ['wealth', 'charm'])
          for (final p in ['first', 'second', 'third']) 'ranking.frame.$b.$p': '$_base$b-$p.webp',
        'ranking.background.wealth': '${_base}bg-wealth.webp',
        'ranking.background.charm': '${_base}bg-charm.webp',
      },
    });
  });
  tearDown(() async {
    RemoteIcons.reset();
    AppFeatureIcon.uploadBuilder = null;
    await di.reset();
    Places.clear();
  });

  Future<void> open(WidgetTester tester, int board) async {
    server.board = {
      'user': rankingSelfCard(rank: 1, score: 22),
      'top': [rankingRow(1, 'Layan'), rankingRow(2, 'Dana'), rankingRow(3, 'Rami')],
      'other': <dynamic>[],
      'others_pagination': null,
    };
    tester.view.physicalSize = const Size(400, 900);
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

  testWidgets('the charm board draws the charm frames and the charm background, and not the wealth ones', (tester) async {
    await open(tester, 2);
    for (final p in ['first', 'second', 'third']) {
      expect(_up('charm-$p'), findsOneWidget, reason: 'charm $p');
      expect(_up('wealth-$p'), findsNothing, reason: 'wealth $p must not be on the charm board');
    }
    expect(_up('bg-charm'), findsOneWidget);
    expect(_up('bg-wealth'), findsNothing);
  });

  testWidgets('the wealth board draws the wealth frames and the wealth background', (tester) async {
    await open(tester, 1);
    for (final p in ['first', 'second', 'third']) {
      expect(_up('wealth-$p'), findsOneWidget, reason: 'wealth $p');
      expect(_up('charm-$p'), findsNothing);
    }
    expect(_up('bg-wealth'), findsOneWidget);
    expect(_up('bg-charm'), findsNothing);
  });

  testWidgets('a board with no upload draws no uploaded picture at all (the games board here)', (tester) async {
    await open(tester, 3);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey && (w.key! as ValueKey).value.toString().startsWith('up:')), findsNothing);
  });
}
