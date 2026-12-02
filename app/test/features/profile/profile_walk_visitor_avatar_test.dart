import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'profile_walk_harness.dart';

/// The picture of a visited user opens full screen only when there is one: a user with no picture shows the letter avatar,
/// and tapping it used to open a black empty viewer.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('a user with no picture: the letter avatar does nothing when tapped (no black empty viewer)', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    expect(find.text('O'), findsOneWidget);
    await tester.tap(find.text('O'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });
}
