// Pulling a profile page down refreshes it: the own page asks for my data again (even when the page is shorter than the screen),
// another person's page asks for that person again.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';
import 'package:general/src/features/profile/presentation/visitor_profile/widgets/visitor_profile_header.dart';

import 'profile_walk_harness.dart';

void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('the own profile page refreshes on a pull down', (tester) async {
    await pumpWalk(tester, const ProfilePage(), me: myFull);
    final before = myAsked;
    await tester.flingFrom(const Offset(187, 650), const Offset(0, 400), 1000); // below the content
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(RefreshIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(myAsked, before + 1);
  });

  testWidgets('another person\'s profile page asks for that person again on a pull down', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    final before = visitedAsked;
    await tester.flingFrom(const Offset(187, 550), const Offset(0, 400), 1000); // below the content
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(visitedAsked, before + 1);
  });

  testWidgets('a short visited page does not scroll away: the header stays, the pull down still refreshes', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    final top = tester.getTopLeft(find.byType(VisitorProfileHeader));
    await tester.flingFrom(const Offset(187, 400), const Offset(0, -500), 1500);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(VisitorProfileHeader)), top, reason: 'the content fits, so nothing moves up');
    final before = visitedAsked;
    await tester.flingFrom(const Offset(187, 400), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(visitedAsked, before + 1);
    expect(tester.getTopLeft(find.byType(VisitorProfileHeader)), top);
  });

  testWidgets('a long visited page scrolls', (tester) async {
    final long = {...otherFull, 'bio': List.filled(400, 'word').join(' ')};
    await pumpWalk(tester, visitorOf(long, mine: false), other: long);
    final top = tester.getTopLeft(find.byType(VisitorProfileHeader));
    await tester.flingFrom(const Offset(187, 400), const Offset(0, -500), 1500);
    await tester.pumpAndSettle();
    final header = find.byType(VisitorProfileHeader);
    expect(header.evaluate().isEmpty || tester.getTopLeft(header).dy < top.dy, isTrue, reason: 'the header moved up or left the screen');
  });

  testWidgets('the status bar is covered once a long page has moved, and left empty while the page is still', (tester) async {
    final cover = find.byKey(const ValueKey('status-bar-cover'));
    final long = {...otherFull, 'bio': List.filled(400, 'word').join(' ')};
    await pumpWalk(tester, visitorOf(long, mine: false), other: long);
    expect(cover, findsNothing, reason: 'not moved yet');
    await tester.flingFrom(const Offset(187, 400), const Offset(0, -500), 1500);
    await tester.pumpAndSettle();
    expect(cover, findsOneWidget, reason: 'the page moved: what scrolls away must not show through the status bar');
    await tester.flingFrom(const Offset(187, 300), const Offset(0, 1500), 3000);
    await tester.pumpAndSettle();
    expect(cover, findsNothing, reason: 'back at the top');
  });

  testWidgets('a short page that stays still never covers the status bar', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    await tester.flingFrom(const Offset(187, 400), const Offset(0, -500), 1500);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('status-bar-cover')), findsNothing);
  });
}
