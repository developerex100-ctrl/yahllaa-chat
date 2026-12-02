// The board panel runs down to the bottom of its page. A board with few rows used to end its panel at a fixed height and leave the
// rest of the page to the picture behind it: on Room (which has no "you" row under it) that was a black band of 53dp under the
// panel, the unlit foot of the picture, on every period and both skins. The panel is measured where it is PAINTED (its rect on a
// 400x900 phone), against the bottom of the page it sits in: the screen on Room, the top of the "you" row on the others.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/widgets/old_rank_self_row.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/ranking/ranking_strings.dart';

import 'ranking_server_fake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_panel_fills').path);

  late RankingServerAdapter server;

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
    await di.reset();
    Places.clear();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// The panels on the screen now (a page beside the one in view is built but off the screen).
  List<Rect> panelsInView(WidgetTester tester) => [
        for (final e in find.byType(OldRankContainerWidget).evaluate())
          if (tester.getRect(find.byWidget(e.widget)).left < 400 && tester.getRect(find.byWidget(e.widget)).right > 0)
            tester.getRect(find.byWidget(e.widget)),
      ];

  testWidgets('every board, every period: the panel ends where its page ends, with no band of picture under it', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => const MaterialApp(home: OldRankScreen(initialIndex: 0)),
      ),
    );
    await settle(tester);

    final gaps = <String>[];
    var measured = 0;
    final boards = [
      RankingStrings.wealth,
      RankingStrings.charm,
      RankingStrings.games,
      RankingStrings.lucky,
    ];
    final periods = [RankingStrings.hourly, RankingStrings.daily, RankingStrings.weekly, RankingStrings.monthly];
    for (final board in boards) {
      await tester.tap(find.text(board).first);
      await settle(tester);
      for (final period in periods) {
        await tester.tap(find.text(period).first);
        await settle(tester);
        final panels = panelsInView(tester);
        expect(panels, hasLength(1), reason: '$board / $period: one panel in view');
        final self = find.byType(OldRankSelfRow);
        final pageBottom = self.evaluate().isEmpty ? 900.0 : tester.getRect(self.first).top;
        measured++;
        final gap = pageBottom - panels.single.bottom;
        // Below the page end is only a long board scrolling under the "you" row; above it is the band.
        if (gap > 1) gaps.add('$board / $period: panel ends ${gap.toStringAsFixed(1)}dp above its page end');
      }
    }
    expect(measured, boards.length * periods.length);
    expect(gaps, isEmpty, reason: '${gaps.length} of $measured:\n${gaps.join('\n')}');
  });
}
