import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/presentation/profile/view/components/fff_info_body.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';
import 'package:general/src/features/profile/profile_strings.dart';

import 'profile_walk_harness.dart';

/// the visitors live on the profile, beside following, followers and friends; no feature can move them away.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  final owner = <String, Object?>{
    'id': 3,
    'name': 'Sara',
    'uid': '1234567',
    'number_of_fans': 5,
    'number_of_followings': 6,
    'number_of_friends': 7,
    'profile_visitors': 8,
    'profile': {'joined_at': '2026-01-02'},
  };

  testWidgets('the visitors sit on the me card beside following, followers and friends, with their count', (tester) async {
    await pumpWalk(tester, const ProfilePage(), me: owner);

    for (final title in [ProfileStrings.myFollowing, ProfileStrings.myFollowers, ProfileStrings.friends, ProfileStrings.visitors]) {
      expect(find.text(title.tr()), findsOneWidget, reason: title);
    }
    expect(find.text('8'), findsWidgets);
  });

  testWidgets('another feature filling profile.visitors_home does not take the card away', (tester) async {
    Places.register('profile.visitors_home', const PlaceEntry(id: 'anything', feature: 'a_stand_in'));
    await pumpWalk(tester, const ProfilePage(), me: owner);

    expect(find.text(ProfileStrings.visitors.tr()), findsOneWidget);
    expect(find.text('8'), findsWidgets);
  });

  testWidgets('the friends row: the visitors card follows the friends card with its count and no icon', (tester) async {
    await pumpWalk(tester, const ProfilePage(), me: owner);

    final cards = tester.widgetList<FFLFInfoBody>(find.byType(FFLFInfoBody)).toList();
    final friends = cards.indexWhere((c) => c.title == ProfileStrings.friends.tr());
    expect(friends, isNonNegative);
    expect(cards[friends + 1].title, ProfileStrings.visitors.tr());
    expect(cards[friends + 1].count, '8');

    final visitors = find.byWidget(cards[friends + 1]);
    expect(find.descendant(of: visitors, matching: find.byType(Icon)), findsNothing);
    expect(find.descendant(of: visitors, matching: find.byType(Image)), findsNothing);
    expect(find.descendant(of: visitors, matching: find.byType(ImageIcon)), findsNothing);
  });
}
