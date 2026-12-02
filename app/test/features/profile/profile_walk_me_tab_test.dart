import 'dart:ui' as ui show TextDirection;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/menu_places.dart' show MenuActionsSlot;
import 'package:general/src/core/base/slots.dart' show ProfileMenuEntry, profileMenuEntries;
import 'package:general/src/core/index.dart' show Routes, StringManager;
import 'package:general/src/features/layout/presentation/menu/profile_card.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';
import 'package:general/src/features/profile/profile_strings.dart';

import 'profile_walk_harness.dart';

/// The "me" tab of a profile-only install: empty and full, light and dark, left-to-right and right-to-left, narrow type and
/// big type. Nothing overflows, and the user card has no edit icon (editing is inside the profile page).
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      for (final scale in [1.0, 1.6]) {
        for (final full in [false, true]) {
          final mode =
              '${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'} x$scale ${full ? 'full' : 'empty'}';
          testWidgets('me tab $mode draws without errors', (tester) async {
            await pumpWalk(
              tester,
              const ProfilePage(),
              dark: dark,
              rtl: rtl,
              textScale: scale,
              me: full ? myFull : myEmpty,
            );
            expect(tester.takeException(), isNull);
            expect(find.text('Sara'), findsOneWidget);
            expect(
              find.text(full ? 'Hello there' : ProfileStrings.bio.tr()),
              findsOneWidget,
            );
          });
        }
      }
    }
  }

  // the person+pencil icon leaves the user card (editing lives inside the profile page); the header actions (the bell) take the corner.
  testWidgets('the user card has no edit icon; the header actions slot is in its corner', (
    tester,
  ) async {
    await pumpWalk(tester, const ProfilePage(), me: myFull);
    expect(find.byKey(const ValueKey('profile_edit_button')), findsNothing);
    expect(find.bySemanticsLabel(ProfileStrings.editProfile.tr()), findsNothing);
    final slot = find.byType(MenuActionsSlot);
    expect(slot, findsOneWidget);
    final name = find.text('Sara');
    final isRtl = Directionality.of(tester.element(name)) == ui.TextDirection.rtl;
    final slotX = tester.getCenter(slot).dx;
    final nameX = tester.getCenter(name).dx;
    expect(isRtl ? slotX < nameX : slotX > nameX, isTrue);
  });

  testWidgets('the me tab draws the four counters of the social folder', (
    tester,
  ) async {
    await pumpWalk(tester, const ProfilePage(), me: myFull);
    for (final title in [
      ProfileStrings.myFollowers,
      ProfileStrings.myFollowing,
      ProfileStrings.friends,
      ProfileStrings.visitors,
    ]) {
      expect(find.text(title.tr()), findsOneWidget);
    }
    expect(find.text(ProfileStrings.theirFollowing.tr()), findsNothing, reason: "my page names the lists from my side, not his");
  });

  // The owner saw an empty rounded strip under the hero card on his phone (2026-10-31): the wallet card drawn with no rows.
  testWidgets(
    'a profile-only me tab draws one menu card and no empty wallet card',
    (tester) async {
      await pumpWalk(tester, const ProfilePage(), me: myFull);
      expect(find.byType(ProfileCard), findsOneWidget);
    },
  );

  // The owner saw the page move under his finger when it had nothing more to show (2026-11-01): it scrolls only when it is taller than the screen.
  ScrollPosition scrollPosition(WidgetTester tester) =>
      tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;

  testWidgets('the me tab does not scroll when its content fits the screen', (
    tester,
  ) async {
    await pumpWalk(tester, const ProfilePage(), me: myFull);
    final position = scrollPosition(tester);
    expect(position.maxScrollExtent, 0);
    // the page can be pulled (the pull down refreshes it), but there is nothing to scroll: it does not move
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -200),
    );
    await tester.pump();
    expect(position.pixels, 0);
  });

  // The menu is a grid: a profile-only page is 282 dp and fits a phone, so the page scrolls only when the features give it more rows than
  // the screen holds (a 300 dp window used to be shorter than the old list-only page and is taller than this one, 2026-11-04). Forty
  // tiles are ten rows of the grid: the Settings row that ends the page starts below the fold, the page scrolls to it, and it opens.
  testWidgets('the me tab scrolls when its rows are taller than the screen: the Settings row at the end is reached and opens', (
    tester,
  ) async {
    for (var i = 0; i < 40; i++) {
      profileMenuEntries.register(ProfileMenuEntry(
        id: 'tile$i',
        order: i,
        titleKey: 'tile$i',
        iconBuilder: (_) => const Icon(Icons.star),
        onTap: (_) {},
      ));
    }
    addTearDown(profileMenuEntries.clear);
    await pumpWalk(tester, const ProfilePage(), me: myFull);

    final scroller = find.byType(SingleChildScrollView);
    final window = tester.getRect(scroller);
    final position = scrollPosition(tester);
    final settings = find.text(StringManager.settings.tr());
    expect(tester.getRect(find.text('tile0')).bottom, lessThan(window.bottom), reason: 'the first tile is on the screen');
    expect(tester.getRect(settings).top, greaterThan(window.bottom), reason: 'the Settings row, last of the page, is below the fold');
    expect(position.maxScrollExtent, greaterThan(0));
    expect(position.physics.shouldAcceptUserOffset(position), isTrue);

    await tester.drag(scroller, const Offset(0, -6000));
    await tester.pump();
    expect(position.pixels, closeTo(position.maxScrollExtent, 0.5), reason: 'the drag took it to the end');
    expect(tester.getRect(settings).bottom, lessThanOrEqualTo(window.bottom), reason: 'the Settings row is on the screen now');
    await tester.tap(settings);
    expect(pushed, contains(Routes.settingsScreen));
  });
}
