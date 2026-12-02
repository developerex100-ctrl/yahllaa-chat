// The "N times" of an entrance effect in the visitor's honor tab is a text on a card: 4.5:1 on it (WCAG 1.4.3). It was the brand colour itself,
// 1.4:1 to 1.5:1 on a white card for a yellow, a pastel or a white identity in the light look. It is the accent mixed toward the text ink
// (`AppRole.accentText`), the role of a text in the buyer's colour. Held on the eight identities the server computes, in both looks.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/mall_strings.dart';
import 'package:general/src/features/mall/presentation/user_intro/user_intro_section.dart';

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

  /// The three counts the page shows: the entrance owned 0 times says nothing.
  Future<List<Finder>> openHonor(WidgetTester tester) async {
    await registerStoreScreens(StoreFakes());
    await tester.pumpWidget(kitHost(const UserIntroSection(userId: '1')));
    await settleStore(tester);
    final counts = [for (final n in [3, 12, 1]) find.text(MallStrings.countTimes.tr(namedArgs: {'count': '$n'}))];
    for (final c in counts) {
      expect(c, findsOneWidget, reason: 'the entrances owned 3, 12 and 1 times say so');
    }
    return counts;
  }

  forEveryIdentity('the count of an entrance reads on its card (4.5:1)', (tester, identity, look) async {
    for (final count in await openHonor(tester)) {
      final ink = tester.widget<Text>(count).style!.color!;
      final card = paintedBehind(tester, count);
      expect(card, isNotNull, reason: 'a picture is painted behind the count: its colours are not the panel\'s');
      expect(contrast(ink, card!), greaterThanOrEqualTo(4.5), reason: 'the count on its card ($identity, ${look.name}): ${contrast(ink, card).toStringAsFixed(2)}:1');
    }
  });

  testWidgets('the count is the text role of the accent, not the brand colour itself', (tester) async {
    final counts = await openHonor(tester);
    for (final count in counts) {
      expect(tester.widget<Text>(count).style!.color, AppRole.accentText);
    }
  });
}
