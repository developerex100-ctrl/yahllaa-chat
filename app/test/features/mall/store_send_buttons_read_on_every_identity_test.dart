// The outlined "Send" button of the store, of the bag and of the people list they open: its edge and its label are the ink of a text action
// (`AppRole.actionInk`: the buyer's accent where it reads 4.5:1 on the card and on the page, the same colour a little deeper where it does not),
// not the brand colour itself. The brand colour of a yellow, a pastel or a white identity is 1.4:1 to 1.5:1 on a white card in the light look:
// a button nobody can find or read. Held on the eight identities the server computes, in both looks.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/presentation/component/mall_send_sheet.dart';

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

  Finder send([Finder? within]) {
    final all = find.widgetWithText(ElevatedButton, StringManager.send);
    return within == null ? all : find.descendant(of: within, matching: all);
  }

  /// The bag with an item that is not worn selected: the bar under the list says Send and Use.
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
  }

  void expectReads(WidgetTester tester, Finder button, String where, String identity, ThemeChoice look) {
    final behind = paintedBehind(tester, button);
    expect(behind, isNotNull, reason: 'a picture is painted behind the Send button of $where: its colours are not the panel\'s ($identity, ${look.name})');
    final c = buttonColours(tester, button);
    expect(contrast(c.ink, behind!), greaterThanOrEqualTo(label),
        reason: 'the label of the Send button of $where ($identity, ${look.name}): ${contrast(c.ink, behind).toStringAsFixed(2)}:1 on its surface');
    expect(contrast(c.edge, behind), greaterThanOrEqualTo(edge),
        reason: 'the edge of the Send button of $where ($identity, ${look.name}): ${contrast(c.edge, behind).toStringAsFixed(2)}:1 on its surface');
  }

  forEveryIdentity('the Send button of the bag reads on its bar', (tester, identity, look) async {
    await openBag(tester);
    expect(send(), findsOneWidget);
    expectReads(tester, send(), 'the bag', identity, look);
  });

  forEveryIdentity('the Send button of the store reads on its bar', (tester, identity, look) async {
    await openStore(tester);
    expect(send(), findsOneWidget);
    expectReads(tester, send(), 'the store', identity, look);
  });

  forEveryIdentity('the Send buttons of the people list read on its sheet', (tester, identity, look) async {
    await openStore(tester);
    await tester.tap(send());
    await settleStore(tester);
    final inSheet = send(find.byType(MallSendSheet));
    expect(inSheet, findsNWidgets(3), reason: 'one for each person the search found');
    for (var i = 0; i < 3; i++) {
      expectReads(tester, inSheet.at(i), 'the people list', identity, look);
    }
  });

  testWidgets('the three buttons draw their edge and label in the text-action role, the same colour on the same panel', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openBag(tester);
    final bag = buttonColours(tester, send());
    expect(bag.ink, AppRole.actionInk);
    expect(bag.edge, AppRole.actionInk);
    await tester.pumpWidget(const SizedBox());
    await openStore(tester);
    final store = buttonColours(tester, send());
    expect(store.ink, AppRole.actionInk);
    expect(store.edge, AppRole.actionInk);
    await tester.tap(send());
    await settleStore(tester);
    final row = buttonColours(tester, send(find.byType(MallSendSheet)).first);
    expect(row.ink, AppRole.actionInk);
    expect(row.edge, AppRole.actionInk);
  });
}
