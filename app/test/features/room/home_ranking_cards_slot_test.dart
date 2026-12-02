import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/widgets/home_actions_row.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

/// The wealth/charm cards on the home tab body belong to the ranking feature:
/// the home page draws the tab-body actions and has no ranking card of its own.
void main() {
  tearDown(() {
    homeActions.clear();
    AppFeatures.reset();
  });

  HomeAction card(String id, int order, {String? feature}) => HomeAction(
        id: id,
        order: order,
        feature: feature,
        placement: HomeActionPlacement.tabBody,
        builder: (_) => Container(height: 10, color: Colors.red, child: Text(id)),
      );

  Widget host(Widget row) => MaterialApp(home: Scaffold(body: row));

  testWidgets('nothing registered: no card and no padding gap', (tester) async {
    await tester.pumpWidget(host(const HomeActionsRow(
      placement: HomeActionPlacement.tabBody,
      padding: EdgeInsets.symmetric(vertical: 10),
    )));
    expect(tester.getSize(find.byType(HomeActionsRow)).height, 0);
  });

  testWidgets('tab-body actions stack in order, padded, full width',
      (tester) async {
    homeActions
      ..register(card('b', 2))
      ..register(card('a', 1));
    await tester.pumpWidget(host(const HomeActionsRow(
      placement: HomeActionPlacement.tabBody,
      padding: EdgeInsets.symmetric(vertical: 10),
    )));
    expect(tester.getTopLeft(find.text('a')).dy,
        lessThan(tester.getTopLeft(find.text('b')).dy));
    expect(tester.getSize(find.ancestor(of: find.text('a'), matching: find.byType(Container)).first).width, 800);
    expect(tester.getSize(find.byType(HomeActionsRow)).height, 40);
  });

  testWidgets('header placement does not draw tab-body cards', (tester) async {
    homeActions.register(card('a', 1));
    await tester.pumpWidget(host(const HomeActionsRow()));
    expect(find.text('a'), findsNothing);
  });

  testWidgets('closing the ranking feature hides its card', (tester) async {
    homeActions.register(card('ranking_cards', 1, feature: 'ranking'));
    AppFeatures.applyFromJson({'ranking': {'enabled': false}});
    await tester.pumpWidget(host(
        const HomeActionsRow(placement: HomeActionPlacement.tabBody)));
    expect(find.text('ranking_cards'), findsNothing);
  });

  test('RankingModule registers the cards as a ranking tab-body action', () {
    expect(rankingCardsHomeAction.id, 'ranking_cards');
    expect(rankingCardsHomeAction.feature, 'ranking');
    expect(rankingCardsHomeAction.placement, HomeActionPlacement.tabBody);
  });

  test('the home page no longer owns the ranking cards', () {
    final s = File('lib/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart')
        .readAsStringSync();
    expect(s.contains('RankingsWidget'), isFalse);
    expect(s.contains('_RankingCardWidget'), isFalse);
    expect(s.contains('Routes.rankScreen'), isFalse);
    expect(s.contains('HomeActionsRow('), isTrue);
    expect(s.replaceAll(RegExp(r'\s+'), '').contains('HomeActionsRow(placement:HomeActionPlacement.tabBody'), isTrue,
        reason: 'the cards are drawn on the tab body, not in the header');
  });
}
