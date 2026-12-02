import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/notification_inbox.dart';
import 'package:general/src/features/layout/notifications/system_messages_source.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_service.dart';
import 'package:general/src/features/profile/social/social_notification_routes.dart';
import 'package:general/src/features/profile/social/social_strings.dart';

import '../profile_folder_fakes.dart';

class _Inbox extends Fake implements SystemMessagesSource {
  int loads = 0;
  @override
  void load({bool showLoading = true}) => loads++;
}

class _Refusing extends FakeFriendRequests {
  _Refusing(this.error);
  final String? error;

  @override
  Future<FriendOutcome> acceptFrom(String userId) async => (ok: false, error: error);
}

InboxItem _item(int id, {Map<String, dynamic> payload = const {'request_id': 5, 'user_id': 9}}) =>
    InboxItem(id: id, kind: 'profile.friend_request', payload: payload);

void main() {
  test('a waiting request row carries accept and decline, and they answer the person in the payload', () async {
    final service = FakeFriendRequests();
    final route = friendRequestInboxRoute(service: () => service);
    final item = _item(1);

    expect(route.id, 'profile.friend_request');
    expect(route.actions.map((a) => a.id), ['accept', 'decline']);
    expect(route.actions.every((a) => a.when!(item)), isTrue);

    expect((await route.actions[0].run(item)).ok, isTrue);
    expect(service.calls, ['accept:9']);
    expect(route.actions.any((a) => a.when!(item)), isFalse, reason: 'answered: the buttons are gone');

    final other = _item(2);
    expect((await route.actions[1].run(other)).ok, isTrue);
    expect(service.calls, ['accept:9', 'decline:9']);
  });

  test('a row without the request id has no buttons, and an answer without the person fails', () async {
    final route = friendRequestInboxRoute(service: FakeFriendRequests.new);
    final bare = _item(3, payload: const {});

    expect(route.actions.any((a) => a.when!(bare)), isFalse);
    final outcome = await route.actions[0].run(bare);
    expect(outcome.ok, isFalse);
  });

  test('a request nobody can answer any more fails with the server\'s words and loses its buttons', () async {
    final route = friendRequestInboxRoute(service: () => _Refusing('gone'));
    final item = _item(4);

    final outcome = await route.actions[0].run(item);

    expect(outcome.ok, isFalse);
    expect(outcome.error, 'gone');
    expect(route.actions.any((a) => a.when!(item)), isTrue, reason: 'a network refusal keeps the buttons for a retry');

    final stale = _item(5);
    final route2 = friendRequestInboxRoute(service: () => _Refusing(null));
    expect((await route2.actions[0].run(stale)).error, SocialStrings.requestNotAvailable);
    expect(route2.actions.any((a) => a.when!(stale)), isFalse, reason: 'no longer waiting: no buttons');
  });

  test('a stale button says what became of the request and the inbox is read again (never a bare "not available")', () async {
    final inbox = _Inbox();
    SystemMessagesSources.provide(inbox);
    addTearDown(SystemMessagesSources.clear);

    final friendsNow = _Refusing(null)..setState('9', FriendState.friends);
    final route = friendRequestInboxRoute(service: () => friendsNow);
    expect((await route.actions[0].run(_item(6))).error, SocialStrings.requestAccepted, reason: 'it was accepted from the friends page');
    expect(inbox.loads, 1);
    expect(friendsNow.refreshed, ['9'], reason: 'the state with him is asked of the server, not guessed');

    final gone = _Refusing(null)..setState('9', FriendState.none);
    final route2 = friendRequestInboxRoute(service: () => gone);
    expect((await route2.actions[0].run(_item(7))).error, SocialStrings.requestNotAvailable);
    expect(inbox.loads, 2);

    final refused = friendRequestInboxRoute(service: () => _Refusing('network'));
    await refused.actions[0].run(_item(8));
    expect(inbox.loads, 2, reason: 'a refusal on the way is not a settled row: no reload, the buttons stay for a retry');
  });

  test('the accepted row is registered under its kind and has no buttons', () {
    expect(friendRequestAcceptedInboxRoute.id, 'profile.friend_request_accepted');
    expect(friendRequestAcceptedInboxRoute.actions, isEmpty);
  });
}
