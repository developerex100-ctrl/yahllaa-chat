// The Use / Un use button of the bag is a fill in the buyer's accent, so its label is the ink the panel made for that fill (`AppRole.onAccent`, the
// ink of the store's Purchase button), not the page's text ink. The text ink on an accent fill read 2.5:1 to 3.9:1 on the default green, the red and the
// purple, and 1.2:1 on a yellow, a pastel and a white in the dark look: 12 of the 16 looks were under 4.5:1. Held on the eight identities, in both looks.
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

  /// The bag with the item at [index] tapped: 0 is the worn one (the button says Un use), the others are not worn (it says Use).
  Future<void> openBag(WidgetTester tester, int index) async {
    await registerStoreScreens(StoreFakes());
    await tester.pumpWidget(kitHost(const BagPage(), scaffold: false));
    await settleStore(tester);
    await tester.tap(find.byType(BagProductItem).at(index));
    await settleStore(tester);
  }

  Finder button(String title) => find.widgetWithText(ElevatedButton, title);

  forEveryIdentity('the Use button of the bag reads on its fill (4.5:1)', (tester, identity, look) async {
    await openBag(tester, 1);
    expect(button(MallStrings.use), findsOneWidget);
    final c = buttonColours(tester, button(MallStrings.use));
    expect(contrast(c.ink, c.fill!), greaterThanOrEqualTo(label), reason: 'the label of Use on its fill ($identity, ${look.name}): ${contrast(c.ink, c.fill!).toStringAsFixed(2)}:1');
  });

  forEveryIdentity('the Un use button of the bag reads on its fill (4.5:1)', (tester, identity, look) async {
    await openBag(tester, 0);
    expect(button(MallStrings.unUse), findsOneWidget);
    final c = buttonColours(tester, button(MallStrings.unUse));
    expect(contrast(c.ink, c.fill!), greaterThanOrEqualTo(label), reason: 'the label of Un use on its fill ($identity, ${look.name}): ${contrast(c.ink, c.fill!).toStringAsFixed(2)}:1');
  });

  testWidgets('the label is the ink of the accent fill, the same as the store\'s Purchase button, and the fill is the accent', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openBag(tester, 1);
    final c = buttonColours(tester, button(MallStrings.use));
    expect(c.ink, AppRole.onAccent);
    expect(c.fill, AppRole.accent);
    expect(AppRole.onAccent, ColorManager.buttonTextColor, reason: 'what the Purchase button of the store draws its label in');
  });
}
