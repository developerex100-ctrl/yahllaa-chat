import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show AppButton, StringManager;
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:easy_localization/easy_localization.dart';

import 'profile_walk_harness.dart';

/// The "more" button of a visited profile offers block (and unfriend). There is no report from a profile any more (owner's decision 11-10): whoever has a problem talks to customer service.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('more: block is there, there is no report, and block asks the social folder', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text(StringManager.report.tr()), findsNothing, reason: 'a profile has no report any more');
    expect(find.byIcon(Icons.more_horiz), findsNothing, reason: 'the three dots stand upright');
    expect(find.text(ProfileStrings.addToBlacklist.tr()), findsOneWidget);
    await tester.tap(find.text(ProfileStrings.addToBlacklist.tr()));
    await tester.pumpAndSettle();
    expect(social.blockedIds, isEmpty, reason: 'it asks first');
    expect(find.text(ProfileStrings.sureBlock.tr()), findsOneWidget);
    await tester.tap(find.text(StringManager.cancel.tr()));
    await tester.pumpAndSettle();
    expect(social.blockedIds, isEmpty, reason: 'no is no');

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ProfileStrings.addToBlacklist.tr()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, ProfileStrings.addToBlacklist.tr()));
    await tester.pump();
    expect(social.blockedIds, ['9']);
  });
}
