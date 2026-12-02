import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/index.dart' show AppButton;
import 'package:general/src/features/profile/social/presentation/blocked_list/blocked_list_screen.dart';
import 'package:general/src/features/profile/social/social_places.dart';
import 'package:general/src/features/profile/social/social_strings.dart';
import 'package:general/src/features/profile/social/social_setup.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:get_it/get_it.dart';

import 'profile_folder_fakes.dart';
import 'profile_walk_harness.dart';

/// The profile's blocked list (the app has one block and the profile owns it): the people the social service holds, an "Unblock" per row,
/// a failed load that never reads "nobody is blocked", the `user.block` place, and the settings row.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  UserEntity person(int id, String name) => UserEntity(id: id, name: name);

  testWidgets('the list shows the blocked people and unblocking one takes him off the list and tells the lists', (tester) async {
    social.blockedUsers = [person(5, 'Zed'), person(6, 'Yara')];
    await pumpWalk(tester, const BlockedListScreen());
    expect(find.text('Zed'), findsOneWidget);
    expect(find.text('Yara'), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, SocialStrings.unblock.tr()).first);
    await tester.pumpAndSettle();

    expect(social.unblockedIds, ['5']);
    expect(find.text('Zed'), findsNothing);
    expect(find.text('Yara'), findsOneWidget);
    expect(social.personUnblockedCount, 1);
  });

  testWidgets('a list that fails to load says so and keeps the retry, it is not "nobody is blocked"', (tester) async {
    social.blockedError = 'offline';
    await pumpWalk(tester, const BlockedListScreen());
    expect(find.text(SocialStrings.noBlocked.tr()), findsNothing);
    expect(find.text('Zed'), findsNothing);

    social.blockedError = null;
    social.blockedUsers = [person(5, 'Zed')];
    await tester.tap(find.byType(AppButton).first);
    await tester.pumpAndSettle();
    expect(find.text('Zed'), findsOneWidget);
  });

  testWidgets('nobody blocked draws the empty state', (tester) async {
    await pumpWalk(tester, const BlockedListScreen());
    expect(find.text(SocialStrings.noBlocked.tr()), findsWidgets);
  });

  testWidgets('a refused unblock keeps the person on the list', (tester) async {
    social.blockedUsers = [person(5, 'Zed')];
    social.unblockError = 'no';
    await pumpWalk(tester, const BlockedListScreen());
    await tester.tap(find.widgetWithText(AppButton, SocialStrings.unblock.tr()));
    await tester.pumpAndSettle();
    expect(find.text('Zed'), findsOneWidget);
    expect(social.personUnblockedCount, 0);
    expect(find.text('no'), findsOneWidget, reason: 'the words of the server reach the person as a toast');
  });

  testWidgets('a pull-down that fails keeps the loaded list and says why', (tester) async {
    social.blockedUsers = [person(5, 'Zed')];
    await pumpWalk(tester, const BlockedListScreen());
    expect(find.text('Zed'), findsOneWidget);

    final before = social.blockedCalls;
    social.blockedError = 'offline';
    await tester.drag(find.text('Zed'), const Offset(0, 400));
    var seen = false;
    for (var i = 0; i < 30 && !seen; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      seen = find.text('offline').evaluate().isNotEmpty;
    }

    expect(social.blockedCalls, before + 1, reason: 'the pull asked the server again');
    expect(find.text('Zed'), findsOneWidget, reason: 'the people stay');
    expect(find.text('offline'), findsOneWidget);
  });

  test('the user.block place answers block, unblock and is_blocked, and is the place a button asks before it shows', () async {
    Places.clear();
    expect(PlaceActions.available('user.block'), isFalse, reason: 'without the profile the button hides');
    final fake = FakeSocialService();
    for (final (place, entry) in socialPlaceEntries(fake)) {
      Places.register(place, entry);
    }
    expect(PlaceActions.available('user.block'), isTrue);

    final blocked = await Places.call('user.block', {'op': 'block', 'userId': '7'});
    expect(blocked!['ok'], isTrue);
    expect(fake.blockedIds, ['7']);
    final lifted = await Places.call('user.block', {'op': 'unblock', 'userId': '7'});
    expect(lifted!['ok'], isTrue);
    expect(fake.unblockedIds, ['7']);
    expect(fake.personUnblockedCount, 1);
    fake.blockStands.add('7');
    expect((await Places.call('user.block', {'op': 'is_blocked', 'userId': '7'}))!['blocked'], isTrue);
    expect((await Places.call('user.block', {'op': 'is_blocked', 'userId': '8'}))!['blocked'], isFalse);
    Places.clear();
  });

  test('the profile fills its blocked-list place and a settings row that opens the list', () {
    Places.clear();
    registerSocialDependencies(GetIt.asNewInstance());
    expect(PlaceActions.available(profileBlockedListPlace), isTrue);
    expect(settingsEntries.all.any((e) => e.id == 'profile_blocked_list' && e.feature == 'profile'), isTrue);
    Places.clear();
  });
}
