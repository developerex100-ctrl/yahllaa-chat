import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show StringManager;
import 'package:general/src/features/profile/presentation/visitor_profile/screens/visitor_profile_page.dart';

import 'profile_walk_harness.dart';

/// While another user's profile loads, and when it fails, the page is not the header (the back button used to live in it):
/// the person can still leave, and a failed request can be asked again.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('while the profile loads the back button is there and leaves the page', (tester) async {
    final hold = Completer<void>();
    await pumpWalk(tester, visitorOf(otherFull, mine: false), over: true, other: otherFull, hold: hold);
    expect(find.text('Omar'), findsNothing);
    expect(find.byIcon(Icons.arrow_back_ios), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_ios));
    await tester.pumpAndSettle();
    expect(find.byType(VisitorProfilePage), findsNothing);
    hold.complete();
  });

  testWidgets('when the request fails the back button is there and "try again" asks again', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), over: true, other: otherFull, otherFails: true);
    expect(find.text('Omar'), findsNothing);
    expect(find.byIcon(Icons.arrow_back_ios), findsOneWidget);
    final before = visitedAsked;
    expect(find.text(StringManager.tryAgain.tr()), findsOneWidget, reason: 'the error view offers a retry button');
    await tester.tap(find.text(StringManager.tryAgain.tr()));
    await tester.pump();
    expect(visitedAsked, before + 1);
    await tester.tap(find.byIcon(Icons.arrow_back_ios));
    await tester.pumpAndSettle();
    expect(find.byType(VisitorProfilePage), findsNothing);
  });
}
