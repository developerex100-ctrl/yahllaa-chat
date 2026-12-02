import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/public_id.dart';
import 'package:general/src/features/profile/personal_data/presentation/widgets/country_flag_widget.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:general/src/features/profile/social/presentation/social_service.dart';
import 'package:general/src/features/profile/uid/uid_places.dart';

import 'profile_walk_harness.dart';

/// A user like the owner (a UID, two covers, a country, a birthday, followers, friends, visitors) on his own me tab and on a
/// visited page: every counter is pressed and opens its list, the UID line is the only number drawn, the flag is drawn and the
/// follow button follows. The whole folded profile (uid/, social/, personal_data/) on one screen.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  final owner = <String, Object?>{
    'id': 3,
    'name': 'Sara',
    'uid': '1234567',
    'bio': 'Hello there',
    'number_of_fans': 5,
    'number_of_followings': 6,
    'number_of_friends': 7,
    'profile_visitors': 8,
    'country': {'id': 1, 'iso': 'EG', 'e_name': 'Egypt'},
    'multi_images': [
      {'id': 1, 'img': 'profile/a.jpg'},
      {'id': 2, 'img': 'profile/b.jpg'},
    ],
    'profile': {'joined_at': '2026-01-02', 'gender': 2, 'birthday': '1995-05-05', 'image': ''},
  };

  testWidgets('own me tab: UID line, flag, the four counters and each one opens its list', (tester) async {
    Places.register(publicIdPlace, userUidEntry);
    await pumpWalk(tester, const ProfilePage(), me: owner);

    expect(find.text('UID: 1234567'), findsWidgets);
    expect(find.textContaining('ID: 3'), findsNothing, reason: 'the account id is not drawn beside the UID');
    expect(find.byType(CountryFlagWidget), findsNothing, reason: 'the me card draws no flag; it is inside the profile page');
    for (final count in ['5', '6', '7', '8']) {
      expect(find.text(count), findsWidgets);
    }

    final tabs = {
      ProfileStrings.myFollowing: SocialTab.following,
      ProfileStrings.myFollowers: SocialTab.followers,
      ProfileStrings.friends: SocialTab.friends,
      ProfileStrings.visitors: SocialTab.visitors,
    };
    for (final entry in tabs.entries) {
      await tester.tap(find.text(entry.key.tr()));
      await tester.pump();
    }
    expect(social.opened, tabs.values.toList());
  });

  testWidgets('own me tab: the UID line sits under the name, never above it', (tester) async {
    Places.register(publicIdPlace, userUidEntry);
    await pumpWalk(tester, const ProfilePage(), me: owner);

    final name = find.byKey(const ValueKey('user_name_default_theme'));
    final uid = find.byKey(const ValueKey('id_default_theme'));
    expect(name, findsOneWidget);
    expect(uid, findsOneWidget);
    expect(tester.getTopLeft(uid).dy, greaterThan(tester.getTopLeft(name).dy));
    expect(find.descendant(of: uid, matching: find.text('UID: 1234567')), findsOneWidget);
  });

  // The covers go through the network-image cache (Hive), which a widget test has no folder for: the covers are walked in cover_gallery_walk_test.
  final visited = {...owner}..remove('multi_images');

  testWidgets('a visited page of the same shape: its flag, the follow button follows', (tester) async {
    registerFlagPlace();
    await pumpWalk(tester, visitorOf(visited, mine: false), other: visited);

    expect(find.text('Egypt'), findsNothing, reason: 'the country is not a personal trait: only its flag, beside the age');
    expect(find.text('Personality Tags'), findsNothing);
    expect(find.byType(CountryFlagWidget), findsWidgets);
    await tester.tap(find.text(ProfileStrings.follow.tr()));
    await tester.pump();
    expect(social.followed, ['3']);
  });
}
