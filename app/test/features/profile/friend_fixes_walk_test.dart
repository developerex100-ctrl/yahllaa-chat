import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show ByteData, FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/profile/presentation/visitor_profile/widgets/visitor_action_bar.dart';
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_service.dart';
import 'package:general/src/features/profile/social/social_refresh.dart';
import 'package:general/src/features/profile/social/social_strings.dart';
import 'package:get_it/get_it.dart';

import '../../support/push_shapes.dart';
import 'profile_folder_fakes.dart';
import 'profile_walk_harness.dart';
import 'social/social_push_shapes.dart';

/// After the other person accepts: the bar asks again each time the page opens and follows a push; friends show chat, and the follow button
/// keeps saying what the follow really is (becoming friends or ending it moves nothing); the three dots end the friendship after a question; three buttons on a small phone cut no label.
void main() {
  // the app's own font in place of the test font (whose letters are all a full em wide), so a label takes the room it takes on a phone
  setUpAll(() async {
    final loader = FontLoader('AppFont');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(Future.value(ByteData.view(File('assets/fonts/app/NotoSans-$f.ttf').readAsBytesSync().buffer)));
    }
    await loader.load();
  });
  setUp(walkSetUp);
  tearDown(walkTearDown);

  FakeFriendRequests friendsOf() => GetIt.instance<FriendRequestsService>() as FakeFriendRequests;

  testWidgets('opening the page asks the server for the state again, though one is already held', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    expect(friendsOf().refreshed, contains('9'));
  });

  testWidgets('friends: no request button, the follow button stays as the follow is, and the dots offer Unfriend', (tester) async {
    Places.register('chats.open', PlaceEntry(id: 'chats', feature: 'chats', data: {'openConversation': (BuildContext c, Map<String, Object?> a) async {}}));
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    friendsOf().setState('9', FriendState.friends);
    await tester.pump();
    expect(find.text(SocialStrings.cancelRequest.tr()), findsNothing);
    expect(find.text(SocialStrings.sendFriendRequest.tr()), findsNothing);
    expect(find.text(ProfileStrings.followed.tr()), findsNothing, reason: 'accepting does not follow');
    expect(find.text(ProfileStrings.follow.tr()), findsOneWidget);
    expect(find.text(ProfileStrings.messageButton.tr()), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text(SocialStrings.unfriend.tr()));
    await tester.pumpAndSettle();
    expect(friendsOf().calls, isNot(contains('unfriend:9')), reason: 'it asks first');
    await tester.tap(find.text(SocialStrings.unfriend.tr()).last);
    await tester.pumpAndSettle();
    expect(friendsOf().calls, contains('unfriend:9'));
    expect(find.text(ProfileStrings.follow.tr()), findsOneWidget);
  });

  testWidgets('a followed friend stays Followed after the friendship ends', (tester) async {
    final followed = <String, Object?>{...otherFull, 'is_follow': true};
    await pumpWalk(tester, visitorOf(followed, mine: false), other: followed);
    friendsOf().setState('9', FriendState.friends);
    await tester.pump();
    expect(find.text(ProfileStrings.followed.tr()), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text(SocialStrings.unfriend.tr()));
    await tester.pumpAndSettle();
    await tester.tap(find.text(SocialStrings.unfriend.tr()).last);
    await tester.pumpAndSettle();
    expect(friendsOf().calls, contains('unfriend:9'));
    friendsOf().setState('9', FriendState.none);
    await tester.pump();
    expect(find.text(ProfileStrings.followed.tr()), findsOneWidget, reason: 'unfriending is not unfollowing');
  });

  testWidgets('not friends: the dots do not offer Unfriend', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text(SocialStrings.unfriend.tr()), findsNothing);
  });

  testWidgets('a push that someone accepted asks the held states again', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    final before = friendsOf().refreshedAll;
    refreshOnSocialPush(pushToOnePerson('friend-request-accepted'));
    expect(friendsOf().refreshedAll, before + 1);
    refreshOnSocialPush(pushToSeveralPeople('friend-request-accepted'));
    expect(friendsOf().refreshedAll, before + 2);
    refreshOnSocialPush(typedOne);
    refreshOnSocialPush(typedMany);
    expect(friendsOf().refreshedAll, before + 2, reason: 'a push that is not about people changes nothing');
  });

  testWidgets('three buttons on a narrow phone: no label is cut', (tester) async {
    Places.register('chats.open', PlaceEntry(id: 'chats', feature: 'chats', data: {'openConversation': (BuildContext c, Map<String, Object?> a) async {}}));
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    tester.view.physicalSize = const Size(300 * 3, 700 * 3);
    await tester.pump();
    friendsOf().setState('9', FriendState.none);
    await tester.pump();
    final bar = find.byType(VisitorActionBar);
    for (final text in tester.widgetList<RichText>(find.descendant(of: bar, matching: find.byType(RichText)))) {
      final box = tester.renderObject<RenderParagraph>(find.byWidget(text));
      expect(box.didExceedMaxLines, isFalse, reason: '"${text.text.toPlainText()}" is cut');
    }
    expect(find.descendant(of: bar, matching: find.text(ProfileStrings.follow.tr())), findsOneWidget);
  });
}
