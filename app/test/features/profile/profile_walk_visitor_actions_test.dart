import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/profile/presentation/visitor_profile/widgets/visitor_action_bar.dart';
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_service.dart';
import 'package:general/src/features/profile/social/social_strings.dart';
import 'package:get_it/get_it.dart';
import 'package:easy_localization/easy_localization.dart';

import 'profile_folder_fakes.dart';
import 'profile_walk_harness.dart';

/// The bottom bar of a visited profile draws what is installed and nothing else: a profile-only install has no chat and no
/// follow, so no bar at all (it used to be an empty strip); with one of them the other's half is not left empty.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  PlaceEntry entry(String feature, Map<String, Object?> data) => PlaceEntry(id: feature, feature: feature, data: data);

  testWidgets('the bar draws the follow button and it follows', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    expect(find.byType(VisitorActionBar), findsOneWidget);
    expect(find.text(ProfileStrings.messageButton.tr()), findsNothing, reason: 'no chats here');
    await tester.tap(find.text(ProfileStrings.follow.tr()));
    await tester.pump();
    expect(social.followed, ['9']);
  });

  testWidgets('with chats.open the bar draws the message button and it opens that user\'s chat', (tester) async {
    final opened = <Map<String, Object?>>[];
    Places.register('chats.open', entry('chats', {
      'openConversation': (BuildContext c, Map<String, Object?> a) async => opened.add(a),
    }));
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    expect(find.text(ProfileStrings.follow.tr()), findsOneWidget, reason: 'follow is always beside the message button');
    await tester.tap(find.text(ProfileStrings.messageButton.tr()));
    await tester.pump();
    expect(opened.single['userId'], '9');
    expect(opened.single['name'], 'Omar');
  });

  FakeFriendRequests friendsOf() => GetIt.instance<FriendRequestsService>() as FakeFriendRequests;

  group('the friend request buttons of a visited profile', () {
    testWidgets('nothing yet: one button that asks him', (tester) async {
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      await tester.tap(find.text(SocialStrings.sendFriendRequest.tr()));
      await tester.pump();
      expect(friendsOf().calls, ['send:9']);
    });

    testWidgets('a second tap while the first answer is on its way asks once', (tester) async {
      final release = Completer<void>();
      friendsOf().hold = release.future;
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      await tester.tap(find.text(SocialStrings.sendFriendRequest.tr()));
      await tester.pump();
      await tester.tap(find.text(SocialStrings.sendFriendRequest.tr()), warnIfMissed: false);
      await tester.pump();
      expect(friendsOf().calls, ['send:9']);
      release.complete();
      await tester.pump();
    });

    testWidgets('the server has not answered yet: no request button at all', (tester) async {
      friendsOf().setState('9', FriendState.unknown);
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      for (final label in [SocialStrings.sendFriendRequest, SocialStrings.cancelRequest, SocialStrings.acceptRequest, SocialStrings.declineRequest]) {
        expect(find.text(label.tr()), findsNothing);
      }
    });

    testWidgets('asked: the button cancels, nothing else', (tester) async {
      friendsOf().setState('9', FriendState.sent);
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      expect(find.text(SocialStrings.sendFriendRequest.tr()), findsNothing);
      await tester.tap(find.text(SocialStrings.cancelRequest.tr()));
      await tester.pump();
      expect(friendsOf().calls, ['cancel:9']);
    });

    testWidgets('he asked me: accept and decline, each answers', (tester) async {
      friendsOf().setState('9', FriendState.received);
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      await tester.tap(find.text(SocialStrings.declineRequest.tr()));
      await tester.pump();
      await tester.tap(find.text(SocialStrings.acceptRequest.tr()));
      await tester.pump();
      expect(friendsOf().calls, ['decline:9', 'accept:9']);
    });

    testWidgets('friends: no request button', (tester) async {
      friendsOf().setState('9', FriendState.friends);
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      for (final label in [SocialStrings.sendFriendRequest, SocialStrings.cancelRequest, SocialStrings.acceptRequest]) {
        expect(find.text(label.tr()), findsNothing);
      }
    });

    testWidgets('my own profile has no bar and so no request button', (tester) async {
      await pumpWalk(tester, visitorOf(myFull, mine: true), other: myFull);
      expect(find.byType(VisitorActionBar), findsNothing);
      expect(find.text(SocialStrings.sendFriendRequest.tr()), findsNothing);
    });
  });
}
