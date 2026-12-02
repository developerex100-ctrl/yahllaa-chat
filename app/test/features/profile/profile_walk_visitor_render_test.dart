import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/profile_strings.dart';

import 'profile_walk_harness.dart';

/// The profile page of a user (the signed-in user's own, and another user's) in a profile-only install: empty and full,
/// light and dark, left-to-right and right-to-left, normal and big type. Nothing overflows or throws, and the pencil of the
/// own profile opens the editor.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  for (final mine in [true, false]) {
    for (final dark in [false, true]) {
      for (final rtl in [false, true]) {
        for (final scale in [1.0, 1.6]) {
          for (final full in [false, true]) {
            final who = mine ? (full ? myFull : myEmpty) : (full ? otherFull : otherEmpty);
            final mode = '${mine ? 'own' : 'other'} ${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'} x$scale ${full ? 'full' : 'empty'}';
            testWidgets('profile page $mode draws without errors', (tester) async {
              await pumpWalk(tester, visitorOf(who, mine: mine), dark: dark, rtl: rtl, textScale: scale, me: mine ? who : myEmpty, other: mine ? null : who);
              expect(tester.takeException(), isNull);
              expect(find.text('${who['name']}'), findsOneWidget);
              expect(find.text('ID: ${who['id']}'), findsWidgets);
              expect(find.text(ProfileStrings.joinedOn.tr(namedArgs: {'date': '${(who['profile']! as Map)['joined_at']}'})), findsOneWidget);
              if (full) expect(find.text('${who['bio']}'), findsOneWidget);
            });
          }
        }
      }
    }
  }

  testWidgets('the pencil of the own profile opens the editor', (tester) async {
    await pumpWalk(tester, visitorOf(myFull, mine: true), me: myFull);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    expect(pushed, ['/edit_profile']);
  });
}
