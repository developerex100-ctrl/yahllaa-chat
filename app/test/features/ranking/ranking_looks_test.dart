import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/ranking_looks.dart';

/// The ranking page draws one of two ways: the chosen look decides, a look nobody registered or nobody knows draws the page's own
/// default (`classic`), and the old reading of the theme (`RankingLook`) is gone from the feature.
void main() {
  setUp(() {
    lookRegistry.clear();
    Look.reset();
    registerRankingLooks();
  });
  tearDown(() {
    lookRegistry.clear();
    Look.reset();
  });

  test('the point is the one feature.json declares', () {
    expect(kRankingBoardPoint, 'ranking.board');
  });

  test('the registry holds both looks of the point and nothing else', () {
    expect({for (final e in lookRegistry.all) e.id}, {'$kRankingBoardPoint#classic', '$kRankingBoardPoint#unified', '$kRankingBoardPoint#naddy'});
  });

  test('each look is its own screen', () {
    expect(classicRankBoard(1), isA<OldRankScreen>());
    expect(unifiedRankBoard(1), isA<RankScreen>());
    Look.apply({kRankingBoardPoint: 'classic'});
    expect(Look.of<RankBoardBuilder>(kRankingBoardPoint)!(2), isA<OldRankScreen>());
    Look.apply({kRankingBoardPoint: 'unified'});
    expect(Look.of<RankBoardBuilder>(kRankingBoardPoint)!(2), isA<RankScreen>());
  });

  test('the opened board travels to the screen of either look', () {
    expect((classicRankBoard(3) as OldRankScreen).initialIndex, 3);
    expect((unifiedRankBoard(3) as RankScreen).initialIndex, 3);
  });

  test('an unknown look is the default', () {
    Look.apply({kRankingBoardPoint: 'neon'});
    expect(Look.of<RankBoardBuilder>(kRankingBoardPoint), isNull);
  });

  test('a look nobody registered is the default (no exception)', () {
    lookRegistry.clear();
    Look.apply({kRankingBoardPoint: 'unified'});
    expect(Look.of<RankBoardBuilder>(kRankingBoardPoint), isNull);
  });

  test('a look of another point does not leak in', () {
    Look.apply({'gift.sheet': 'unified'});
    expect(Look.of<RankBoardBuilder>(kRankingBoardPoint), isNull);
  });

  testWidgets('the page draws again when the theme changes while it is open', (tester) async {
    final seen = <String>[];
    Widget probe(int i) => Builder(builder: (c) {
          seen.add('probe');
          return const SizedBox();
        });
    lookRegistry.clear();
    lookRegistry.register(LookRegistration<RankBoardBuilder>(point: kRankingBoardPoint, look: 'unified', value: probe));
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: LookBuilder<RankBoardBuilder>(point: kRankingBoardPoint, builder: (c, look) => look == null ? const Text('default') : look(1))));
    expect(find.text('default'), findsOneWidget);
    Look.apply({kRankingBoardPoint: 'unified'});
    await tester.pump();
    expect(find.text('default'), findsNothing);
    expect(seen, isNotEmpty);
  });

  test('the old reading of the theme is gone from the feature', () {
    final hits = <String>[];
    for (final f in Directory('lib/src/features/ranking').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final text = f.readAsStringSync();
      if (RegExp(r'\bRankingLook\b|isTheme[0-9]|isOldRankingUI').hasMatch(text)) hits.add(f.path);
    }
    expect(hits, isEmpty);
  });
}
