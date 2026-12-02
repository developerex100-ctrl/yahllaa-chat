import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show StringManager;
import 'package:general/src/features/profile/profile_strings.dart';

import 'profile_walk_harness.dart';

/// The counters strip of a visited profile draws the counters something fills: views come from the features that count them
/// (moments, reels), followers from the social feature; a profile-only install has none.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('no total_views from the server (no moments, no reels): no "Views 0" strip', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    expect(find.text('Omar'), findsOneWidget);
    expect(find.text(StringManager.views.tr()), findsNothing);
  });

  testWidgets('the server sends total_views: the strip draws it', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: {...otherFull, 'total_views': 5});
    expect(find.text(StringManager.views.tr()), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
  });

  /// on another person's page the followers, the friends and the visitors are his alone (the server refuses them too);
  /// what opens is the list of the people he follows.
  testWidgets('a visited page shows the views and the people he follows, never his followers, friends or visitors or their counts', (tester) async {
    final other = {...otherFull, 'total_views': 5, 'number_of_fans': 71, 'number_of_followings': 72, 'number_of_friends': 73, 'profile_visitors': 74};
    await pumpWalk(tester, visitorOf(other, mine: false), other: other);

    expect(find.text(ProfileStrings.theirFollowing.tr()), findsOneWidget);
    expect(find.text(ProfileStrings.myFollowing.tr()), findsNothing, reason: "his page names the list from his side");
    expect(find.text('72'), findsOneWidget);
    for (final locked in [ProfileStrings.myFollowers, ProfileStrings.friends, ProfileStrings.visitors]) {
      expect(find.text(locked.tr()), findsNothing, reason: locked);
    }
    for (final count in ['71', '73', '74']) {
      expect(find.text(count), findsNothing, reason: 'the count of a locked list');
    }

    await tester.tap(find.text(ProfileStrings.theirFollowing.tr()));
    await tester.pump();
    expect(social.othersFollowingOpened, ['${otherFull['id']}']);
    expect(social.opened, isEmpty, reason: 'none of his own-only lists opens');
  });
}
