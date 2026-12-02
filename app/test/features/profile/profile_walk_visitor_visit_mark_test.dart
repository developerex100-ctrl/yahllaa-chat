import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show StringManager;

import 'profile_walk_harness.dart';

/// Opening another person's profile IS a visit, and the server records it (and pushes the visited person) only for the ask that says
/// `is_visit=true`. The page says it on its first ask and on "try again" (the first one failed), and not on a pull down (the same visit
/// seen again) nor on my own page (nobody's visit): every visit and every push of the social feature starts here.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  const visit = {'is_visit': 'true'};

  Future<void> pullDown(WidgetTester tester, double y) async {
    await tester.flingFrom(Offset(187, y), const Offset(0, 400), 1000); // below the content
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  testWidgets('another person\'s page opens with ONE ask for him, and it says is_visit', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);

    expect(visitedQueries, [visit]);
    expect(myAsked, 0, reason: 'the signed-in user is not asked for at all');
  });

  testWidgets('a pull down on his page asks again WITHOUT is_visit: the same visit seen again, not a new one', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);

    await pullDown(tester, 550);

    expect(visitedQueries, [visit, null]);
  });

  testWidgets('"try again" after the first ask failed says is_visit again: that ask never recorded the visit', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull, otherFails: true);
    expect(visitedQueries, [visit]);

    await tester.tap(find.text(StringManager.tryAgain.tr()));
    await tester.pump();

    expect(visitedQueries, [visit, visit]);
  });

  testWidgets('my own page asks for nobody, and its pull down asks for my data, not for a visit', (tester) async {
    await pumpWalk(tester, visitorOf(myFull, mine: true), me: myFull);
    expect(visitedQueries, isEmpty);
    final before = myAsked;

    await pullDown(tester, 550);

    expect(myAsked, before + 1, reason: 'the pull down reloaded my data');
    expect(visitedQueries, isEmpty, reason: 'and made no visit');
  });
}
