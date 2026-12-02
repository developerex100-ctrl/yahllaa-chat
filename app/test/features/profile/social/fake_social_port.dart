import 'package:general/src/features/profile/social/follow_outcome.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';

import 'package:general/src/core/model/user_model.dart';

/// Stands in for the social feature in the tests of the screens that ask it for
/// something (a follow button, a friends picker): it fills the `social.*`
/// places the way the feature does, records what was asked, and answers with
/// what the test sets. `FakeSocialPort().install()` and `Places.clear()` in
/// tearDown (the rooms' follow buttons still read the SocialPort, so it
/// provides that too until they move).
class FakeSocialPort {
  FakeSocialPort({this.outcome = const FollowOutcome.done(), List<UserModel> friends = const []})
      : feed = ValueNotifier<PeopleFeed>(PeopleFeed(people: friends));

  FollowOutcome outcome;
  final ValueNotifier<PeopleFeed> feed;

  final List<String> followed = [];
  final List<String> unfollowed = [];
  final List<String> opened = [];
  final List<String> friendLoads = [];
  int visitorsPreloaded = 0;
  final List<String> blocked = [];
  int unblocked = 0;
  bool loaded = false;

  FakeSocialPort install() {
        PlaceEntry entry(String id, Future<Map<String, Object?>> Function(Map<String, Object?>) call,
            [Map<String, Object?> data = const {}]) =>
        PlaceEntry(id: 'social', feature: 'profile', data: {'call': call, ...data});
    Places.register(
        'social.follow',
        entry('follow', (args) async {
          final id = '${args['userId']}';
          if (args['op'] == 'unfollow') {
            unfollowed.add(id);
          } else {
            followed.add(id);
          }
          return ActionOutcome.fromAnswer(
                  outcome.ok ? {'ok': true} : {'ok': false, 'error': outcome.error})
              .toAnswer();
        }));
    Places.register(
        'social.relations',
        entry('relations', (args) async {
          if (args['op'] == 'open') opened.add('${args['tab']}');
          if (args['op'] == 'preload_visitors') visitorsPreloaded++;
          return const {'ok': true};
        }));
    Places.register(
        'social.blocks',
        entry('blocks', (args) async {
          if (args['op'] == 'blocked') blocked.add('${args['userId']}');
          if (args['op'] == 'unblocked') unblocked++;
          return const {'ok': true};
        }));
    Places.register(
        'social.friends',
        entry('friends', (args) async {
          if (args['op'] == 'load') friendLoads.add('${args['keyword'] ?? ''}');
          return const {'ok': true};
        }, {
          'feed': () => feed,
          'loaded': () => loaded,
        }));
    return this;
  }

  Future<FollowOutcome> follow(String userId) async {
    followed.add(userId);
    return outcome;
  }

  Future<FollowOutcome> unfollow(String userId) async {
    unfollowed.add(userId);
    return outcome;
  }
}
