// The frame of the item chosen in the store and in the bag is a part of the screen that says "this one": 3:1 on the card it frames and on the page
// round it (WCAG 1.4.11), whatever brand colour the buyer picked. It was the brand colour itself, 1.4:1 to 1.5:1 on a white card for a yellow, a pastel or
// a white identity in the light look. Held on the eight identities the server computes, in both looks.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';

import '../../core/ui/conversation_kit_helpers.dart';
import '../../core/ui/identity_roles.dart';
import 'support/store_screens.dart';

void main() {
  late Directory tmp;
  setUpAll(() async => tmp = await openStoreHive());
  tearDownAll(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });
  tearDown(() async => di.reset());

  const edge = 3.0; // a part of a control that is not text: WCAG 1.4.11

  /// The card of the chosen item: the frame it draws, the card colour inside it and the page colour outside it.
  ({Color frame, Color card, Color page}) chosen(
    WidgetTester tester,
    Type item,
  ) {
    final framed = find.descendant(
      of: find.byType(item),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).border != null,
      ),
    );
    Color frameOf(Element e) =>
        ((e.widget as Container).decoration! as BoxDecoration)
            .border!
            .top
            .color;
    final shown = framed.evaluate().where((e) => frameOf(e).a != 0).toList();
    expect(shown.length, 1, reason: 'one chosen item has a frame that shows');
    for (final e in framed.evaluate().where((e) => frameOf(e).a == 0)) {
      expect(
        frameOf(e),
        ColorManager.transparent,
        reason:
            'a card that is not chosen keeps a clear frame (or none): the chosen one only is seen',
      );
    }
    final cards = find.byWidget(shown.single.widget);
    final d = tester.widget<Container>(cards).decoration! as BoxDecoration;
    return (
      frame: (d.border! as Border).top.color,
      card: d.color!,
      page: paintedBehind(tester, cards)!,
    );
  }

  Future<void> openBag(WidgetTester tester) async {
    await registerStoreScreens(StoreFakes());
    await tester.pumpWidget(kitHost(const BagPage(), scaffold: false));
    await settleStore(tester);
    await tester.tap(find.byType(BagProductItem).at(1));
    await settleStore(tester);
  }

  Future<void> openStore(WidgetTester tester) async {
    await registerStoreScreens(StoreFakes());
    await tester.pumpWidget(kitHost(const MallPage(), scaffold: false));
    await settleStore(tester);
    await tester.tap(find.byType(MallProductItem).at(1));
    await settleStore(tester);
  }

  void expectShows(
    ({Color frame, Color card, Color page}) c,
    String where,
    String identity,
    ThemeChoice look,
  ) {
    expect(
      contrast(c.frame, c.card),
      greaterThanOrEqualTo(edge),
      reason:
          'the frame of the chosen item of $where on its card ($identity, ${look.name}): ${contrast(c.frame, c.card).toStringAsFixed(2)}:1',
    );
    expect(
      contrast(c.frame, c.page),
      greaterThanOrEqualTo(edge),
      reason:
          'the frame of the chosen item of $where on the page ($identity, ${look.name}): ${contrast(c.frame, c.page).toStringAsFixed(2)}:1',
    );
  }

  forEveryIdentity('the frame of the chosen item of the bag shows (3:1)', (
    tester,
    identity,
    look,
  ) async {
    await openBag(tester);
    expectShows(chosen(tester, BagProductItem), 'the bag', identity, look);
  });

  forEveryIdentity('the frame of the chosen item of the store shows (3:1)', (
    tester,
    identity,
    look,
  ) async {
    await openStore(tester);
    expectShows(chosen(tester, MallProductItem), 'the store', identity, look);
  });

  testWidgets(
    'both frames are the same role, and it is not the brand colour itself',
    (tester) async {
      await openBag(tester);
      final bag = chosen(tester, BagProductItem).frame;
      await tester.pumpWidget(const SizedBox());
      await openStore(tester);
      final store = chosen(tester, MallProductItem).frame;
      expect(bag, store);
      expect(bag, AppRole.focusRing);
    },
  );
}
