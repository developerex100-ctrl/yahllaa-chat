// The tab bar of the store sits on the page, so its underline is the text ink, as the bar of the bag and the other bars of a page are, not the buyer's
// brand colour: 1.06:1 to 1.38:1 on the page for a yellow, a pastel and a white identity in the light look, an underline nobody can see.
// The ink of the selected tab is the text ink too (the kit's tab bar paints it, whatever style it is handed). Held on the eight identities, both looks.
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

  Future<({Color page, Color selected, Color underline})> drawn(WidgetTester tester) async {
    await registerStoreScreens(StoreFakes());
    await tester.pumpWidget(kitHost(const MallPage(), scaffold: false));
    await settleStore(tester);
    final bar = find.byType(TabBar);
    expect(bar, findsOneWidget);
    final first = find.descendant(of: bar, matching: find.byType(Text)).first;
    final underline = tester.widget<TabBar>(bar).indicatorColor!;
    return (
      page: paintedBehind(tester, bar)!,
      selected: DefaultTextStyle.of(tester.element(first)).style.color!,
      underline: underline,
    );
  }

  forEveryIdentity('the underline of the selected tab of the store shows on the page (3:1)', (tester, identity, look) async {
    final bar = await drawn(tester);
    expect(contrast(bar.underline, bar.page), greaterThanOrEqualTo(3.0), reason: 'the underline on the page ($identity, ${look.name}): ${contrast(bar.underline, bar.page).toStringAsFixed(2)}:1');
  });

  forEveryIdentity('the selected tab of the store reads on the page (4.5:1)', (tester, identity, look) async {
    final bar = await drawn(tester);
    expect(contrast(bar.selected, bar.page), greaterThanOrEqualTo(4.5), reason: 'the selected tab on the page ($identity, ${look.name}): ${contrast(bar.selected, bar.page).toStringAsFixed(2)}:1');
  });

  testWidgets('the selected tab is the accent text ink and its underline the accent edge, the one tab system of the kit', (tester) async {
    final bar = await drawn(tester);
    expect(bar.selected, AppRole.accentText);
    expect(bar.underline, AppRole.accentEdge);
  });
}
