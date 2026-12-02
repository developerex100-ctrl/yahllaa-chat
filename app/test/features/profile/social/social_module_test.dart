import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/routes/routes.dart';
import 'package:general/src/features/profile/social/social_routes.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_make_follow_unfollow/follow_bloc.dart';
import 'package:general/src/features/profile/social/presentation/social_service.dart';
import 'package:general/src/features/profile/profile_module.dart';
import 'package:get_it/get_it.dart';


/// The social folder of the profile plugs into the app in three places: the places the other screens read, the follow
/// screen's route, and the two push notifications. Without the profile module the places answer "nothing".
void main() {
  late GetIt di;

  setUp(() {
    di = GetIt.asNewInstance();
    Places.clear();
    notificationRoutes.clear();
  });

  tearDown(() {
    Places.clear();
    notificationRoutes.clear();
  });

  group('a build without the profile module', () {
    test('the places are empty and every ask answers nothing', () async {
      const friends = PeopleSource('social.friends');

      expect(PlaceActions.available('social.follow'), isFalse);
      expect(friends.available, isFalse);
      expect(friends.loaded, isTrue, reason: 'nothing to wait for');
      expect(friends.feed.value.people, isEmpty);
      final followed = await PlaceActions.run('social.follow', {'op': 'follow', 'userId': '7'});
      expect(followed.ok, isFalse);
      expect(followed.unavailable, isTrue);
      friends.load();
      friends.listenScroll();
      friends.stopScroll();
      PlaceActions.fire('social.relations', {'op': 'preload_visitors'});
      PlaceActions.fire('social.blocks', {'op': 'blocked', 'userId': '1'});
    });

    test('a push for a follow or a visit goes to the home fallback', () {
      expect(notificationRouteFor('follow'), isNull);
      expect(notificationRouteFor('visit-profile'), isNull);
    });
  });

  group('with the profile module', () {
    test('it provides the port and the two push routes', () {
      // everything it registers is lazy: registering touches nothing of the network
      ProfileModule().registerDependencies(di);

      for (final place in ['social.follow', 'social.relations', 'social.blocks', 'social.friends', 'social.friendship']) {
        expect(PlaceActions.available(place), isTrue, reason: place);
      }
      expect(notificationRouteFor('follow')?.id, 'follow');
      expect(notificationRouteFor('visit-profile')?.id, 'visit-profile');
      expect(notificationRouteFor('friend-request')?.id, 'friend-request');
      expect(notificationRouteFor('friend-request-accepted')?.id, 'friend-request-accepted');
      expect(di.isRegistered<FollowBloc>(), isTrue);
      expect(di.isRegistered<GetFollowerOrFollowingBloc>(), isTrue);
    });

    test('the two push routes open the follow screen on the right tab', () {
      ProfileModule().registerDependencies(di);
      final pushed = <RouteSettings>[];
      final nav = _RecordingNavigator(pushed);

      notificationRouteFor('follow')!.open(nav.state, const {});
      notificationRouteFor('visit-profile')!.open(nav.state, const {});

      expect(pushed.map((r) => [r.name, r.arguments]), [
        [SocialRoutes.friendFollowing, SocialTab.followers.index],
        [SocialRoutes.friendFollowing, SocialTab.visitors.index],
      ]);
    });

    test('the friend push routes open the requests page and the friends list', () {
      ProfileModule().registerDependencies(di);
      final pushed = <RouteSettings>[];
      final nav = _RecordingNavigator(pushed);

      notificationRouteFor('friend-request')!.open(nav.state, const {});
      notificationRouteFor('friend-request-accepted')!.open(nav.state, const {});

      expect(pushed.map((r) => [r.name, r.arguments]), [
        [SocialRoutes.friendRequests, null],
        [SocialRoutes.friendFollowing, SocialTab.friends.index],
      ]);
    });

    test('the follow screen route is served by the profile', () {
      final module = ProfileModule();

      expect(module.generateRoute(const RouteSettings(name: Routes.welcome)), isNull, reason: 'not its route');
      expect(module.generateRoute(const RouteSettings(name: SocialRoutes.friendFollowing, arguments: 0)), isA<MaterialPageRoute>());
    });
  });

}

/// A navigator whose pushNamed calls are written down.
class _RecordingNavigator {
  _RecordingNavigator(this.pushed);

  final List<RouteSettings> pushed;

  late final NavigatorState state = _Recorder(pushed);
}

class _Recorder extends Fake implements NavigatorState {
  _Recorder(this.pushed);

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) => '_Recorder';

  final List<RouteSettings> pushed;

  @override
  Future<T?> pushNamed<T extends Object?>(String routeName, {Object? arguments}) {
    pushed.add(RouteSettings(name: routeName, arguments: arguments));
    return Future<T?>.value();
  }
}
