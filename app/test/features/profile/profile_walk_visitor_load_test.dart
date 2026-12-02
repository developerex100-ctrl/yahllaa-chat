import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/presentation/visitor_profile/screens/visitor_profile_page.dart';

import 'profile_walk_harness.dart';

/// A visited profile draws what the server answered for that user and asks for nothing else: it used to also ask
/// `rooms/user/{id}` (a voice-rooms route) and throw the answer away, and without that bloc registered it drew nothing.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('another user\'s profile draws in an install that has no user-rooms bloc', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    expect(tester.takeException(), isNull);
    expect(find.byType(VisitorProfilePage), findsOneWidget);
    expect(find.text('Omar'), findsOneWidget);
    expect(find.text('About Omar'), findsOneWidget);
  });
}
