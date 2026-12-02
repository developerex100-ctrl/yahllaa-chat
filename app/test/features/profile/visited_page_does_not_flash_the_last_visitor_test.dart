import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/user_model.dart';

import 'profile_walk_harness.dart';

/// The bloc that answers "a visited user" is one for the whole app, so it still held the last person visited: opening another page showed
/// that person for a moment before the loading began. Nothing of him is drawn on this page; its own person arrives with the answer.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('another person is held from the last visit: his name is never drawn on this page, ours comes with the answer', (tester) async {
    final hold = Completer<void>();
    await pumpWalk(
      tester,
      visitorOf(otherFull, mine: false),
      other: otherFull,
      hold: hold,
      staleOther: UserModel.fromJson(const {'id': 77, 'name': 'Stale Visitor'}),
    );

    expect(find.text('Stale Visitor'), findsNothing);
    expect(find.text('Omar'), findsNothing, reason: 'his answer is still on its way');

    hold.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Omar'), findsOneWidget);
    expect(find.text('Stale Visitor'), findsNothing);
  });
}
