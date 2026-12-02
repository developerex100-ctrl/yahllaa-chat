// The price on a product card and the balance in the bar under the products are texts, painted in the text ink: the gold role is the colour of a coin
// and read 1.4:1 to 2.3:1 on the white card of the light look, a number nobody could read beside a coin they could. And the fill buttons of the
// store and the bag (Purchase, Use, Un use) have an edge of the panel's `primaryEdge`: the accent fill of a yellow, a pastel or a white identity is
// 1.0:1 to 1.5:1 on the card it sits on, a button with no shape. Held on the eight identities the server computes, in both looks.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/mall_strings.dart';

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

  const label = 4.5; // a text: WCAG 1.4.3
  const edge = 3.0; // a part of a control that is not text: WCAG 1.4.11

  Future<void> openStore(WidgetTester tester) async {
    await registerStoreScreens(StoreFakes());
    await tester.pumpWidget(kitHost(const MallPage(), scaffold: false));
    await settleStore(tester);
  }

  Future<void> openBag(WidgetTester tester, int index) async {
    await registerStoreScreens(StoreFakes());
    await tester.pumpWidget(kitHost(const BagPage(), scaffold: false));
    await settleStore(tester);
    await tester.tap(find.byType(BagProductItem).at(index));
    await settleStore(tester);
  }

  /// The ink a text is drawn in and the colour painted behind it.
  ({Color ink, Color behind}) onItsSurface(WidgetTester tester, Finder text) {
    final ink = tester.widget<Text>(text).style!.color!;
    final behind = paintedBehind(tester, text);
    expect(behind, isNotNull, reason: 'a picture is painted behind the text: its colours are not the panel\'s');
    return (ink: ink, behind: behind!);
  }

  forEveryIdentity('the price on every product card reads on its card (4.5:1)', (tester, identity, look) async {
    await openStore(tester);
    for (final price in ['120', '250', '400', '90', '1500', '640']) {
      final c = onItsSurface(tester, find.descendant(of: find.byType(MallProductItem), matching: find.text(price)));
      expect(contrast(c.ink, c.behind), greaterThanOrEqualTo(label), reason: 'the price $price ($identity, ${look.name}): ${contrast(c.ink, c.behind).toStringAsFixed(2)}:1 on its card');
    }
  });

  forEveryIdentity('the balance in the bar reads on its bar (4.5:1)', (tester, identity, look) async {
    await openStore(tester);
    final c = onItsSurface(tester, find.text('0'));
    expect(contrast(c.ink, c.behind), greaterThanOrEqualTo(label), reason: 'the balance ($identity, ${look.name}): ${contrast(c.ink, c.behind).toStringAsFixed(2)}:1 on its bar');
  });

  void expectEdge(WidgetTester tester, Finder button, String name, String identity, ThemeChoice look) {
    expect(button, findsOneWidget, reason: name);
    final behind = paintedBehind(tester, button);
    expect(behind, isNotNull, reason: 'a picture is painted behind $name');
    final c = buttonColours(tester, button);
    expect(contrast(c.edge, behind!), greaterThanOrEqualTo(edge), reason: 'the edge of $name ($identity, ${look.name}): ${contrast(c.edge, behind).toStringAsFixed(2)}:1 on its surface');
  }

  forEveryIdentity('the Purchase button of the store has an edge that shows (3:1)', (tester, identity, look) async {
    await openStore(tester);
    expectEdge(tester, find.widgetWithText(ElevatedButton, MallStrings.purchase), 'Purchase', identity, look);
  });

  forEveryIdentity('the Use button of the bag has an edge that shows (3:1)', (tester, identity, look) async {
    await openBag(tester, 1);
    expectEdge(tester, find.widgetWithText(ElevatedButton, MallStrings.use), 'Use', identity, look);
  });

  forEveryIdentity('the Un use button of the bag has an edge that shows (3:1)', (tester, identity, look) async {
    await openBag(tester, 0);
    expectEdge(tester, find.widgetWithText(ElevatedButton, MallStrings.unUse), 'Un use', identity, look);
  });

  testWidgets('the three buttons draw their edge in the panel\'s primary edge, over a fill that stays the accent', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openStore(tester);
    final purchase = buttonColours(tester, find.widgetWithText(ElevatedButton, MallStrings.purchase));
    expect(purchase.edge, AppRole.primaryEdge);
    expect(purchase.fill, AppRole.accent);
    await tester.pumpWidget(const SizedBox());
    await openBag(tester, 1);
    expect(buttonColours(tester, find.widgetWithText(ElevatedButton, MallStrings.use)).edge, AppRole.primaryEdge);
    await tester.pumpWidget(const SizedBox());
    await openBag(tester, 0);
    expect(buttonColours(tester, find.widgetWithText(ElevatedButton, MallStrings.unUse)).edge, AppRole.primaryEdge);
  });
}
