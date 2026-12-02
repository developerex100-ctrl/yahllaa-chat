import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';

import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/profile/social/social_routes.dart';
import 'package:general/src/features/profile/social/social_unread_counter.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/profile/social/domain/use_case/follow_unfollow_use_case.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_event.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_state.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_make_follow_unfollow/follow_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_make_follow_unfollow/follow_event.dart';
import 'package:general/src/features/profile/social/presentation/social_service.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/profile/social/social_places.dart';

/// The social feature's answer to the base's SocialPort: the follow call and what follows from it, my friends as a
/// view of the lists' state, and the follow screen. The use cases and the lists bloc are stubs; what is checked is
/// what the port promises the screens that call it.
class _Follow implements MakeFollowUseCase {
  _Follow(this.answer);

  final Either<NetworkExceptions, BaseResponse<String>> answer;
  final List<String> asked = [];

  @override
  ResultFuture<BaseResponse<String>> call(String params) async {
    asked.add(params);
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Unfollow implements MakeUnFollowUseCase {
  _Unfollow(this.answer);

  final Either<NetworkExceptions, BaseResponse<String>> answer;
  final List<String> asked = [];

  @override
  ResultFuture<BaseResponse<String>> call(String params) async {
    asked.add(params);
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Lists extends Cubit<GetFollowerOrFollowingState>
    implements GetFollowerOrFollowingBloc {
  _Lists()
      : super(GetFollowerOrFollowingState(
          controller: TextEditingController(),
          scrollControllerVisitor: ScrollController(),
          scrollControllerFriends: ScrollController(),
          scrollControllerFollowers: ScrollController(),
          scrollControllerFollowing: ScrollController(),
        ));

  final List<Object?> events = [];

  @override
  void add(Object? event) => events.add(event);

  void show(GetFollowerOrFollowingState s) => emit(s);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _ok = Right<NetworkExceptions, BaseResponse<String>>(
    BaseResponse<String>(success: true, message: '', data: null));

void main() {
  late _Lists lists;

  setUp(() {
    lists = _Lists();
    di.registerSingleton<GetFollowerOrFollowingBloc>(lists);
    di.registerSingleton<FetchUserDataBloc>(_UserBloc());
  });

  tearDown(() async {
    Places.clear();
    await di.reset();
  });

  SocialService portWith({
    Either<NetworkExceptions, BaseResponse<String>> followAnswer = _ok,
    Either<NetworkExceptions, BaseResponse<String>> unfollowAnswer = _ok,
    _Follow? follow,
    _Unfollow? unfollow,
  }) {
    final bloc = FollowBloc(
      makeFollowUseCase: follow ?? _Follow(followAnswer),
      makeUnFollowUseCase: unfollow ?? _Unfollow(unfollowAnswer),
    );
    addTearDown(bloc.close);
    return SocialService(follow: () => bloc, lists: () => lists);
  }

  group('follow', () {
    test('a follow that works is done, and the follow lists change locally', () async {
      final use = _Follow(_ok);
      final port = portWith(follow: use);

      final outcome = await port.follow('7');

      expect(outcome.ok, isTrue);
      expect(use.asked, ['7']);
      expect(lists.events.whereType<MakeFollowLocallyEvent>().single.userId, '7');
    });

    test('a follow that fails says why and leaves the lists as they were', () async {
      final port = portWith(followAnswer: const Left(BadRequest('nope')));

      final outcome = await port.follow('7');

      expect(outcome.ok, isFalse);
      expect(outcome.error, 'nope');
      expect(lists.events.map((e) => e.runtimeType.toString()), ['MakeFollowLocallyEvent', 'RestoreSocialEvent'],
          reason: 'the lists changed ahead of the answer and came back when it was no');
    });


    test('an unfollow works and fails the same way', () async {
      final use = _Unfollow(_ok);
      expect((await portWith(unfollow: use).unfollow('7')).ok, isTrue);
      expect(use.asked, ['7']);
      expect(lists.events.whereType<MakeUnfollowLocallyEvent>().single.userId, '7');

      final failed = await portWith(unfollowAnswer: const Left(BadRequest('no'))).unfollow('7');
      expect(failed.ok, isFalse);
      expect(failed.error, 'no');
    });

    test('the bloc keeps its optimistic events for the screens of the feature', () async {
      final use = _Follow(_ok);
      final bloc = FollowBloc(makeFollowUseCase: use, makeUnFollowUseCase: _Unfollow(_ok));
      addTearDown(bloc.close);
      final states = <Object>[];
      final sub = bloc.stream.listen(states.add);
      addTearDown(sub.cancel);

      bloc.add(const FollowEvent(userEntity: UserEntity(id: 7)));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(use.asked, ['7']);
      expect(states, isNotEmpty, reason: 'the success is shown at once, before the call ends');
    });
  });

  group('my friends', () {
    test('the feed starts from the lists state and follows it', () async {
      final port = portWith();
      final feed = port.friendsFeed;
      expect(feed.value.people, isEmpty);

      const friend = UserModel(id: 5, name: 'Sara');
      lists.show(lists.state.copyWith(
        getFriends: [friend],
        getFriendsRequest: RequestState.loaded,
        getFriendsMessage: 'm',
      ));
      await Future<void>.delayed(Duration.zero);

      expect(feed.value.people.map((u) => u.id), [5]);
      expect(feed.value.request, RequestState.loaded);
      expect(feed.value.message, 'm');
      expect(feed.value.scrollController, same(lists.state.scrollControllerFriends));
      expect(identical(port.friendsFeed, feed), isTrue, reason: 'one feed for every picker');
    });

    test('the feed does not tell about a change that is not about the friends', () async {
      final port = portWith();
      var rebuilt = 0;
      port.friendsFeed.addListener(() => rebuilt++);

      lists.show(lists.state.copyWith(getFollowersMessage: 'x'));
      await Future<void>.delayed(Duration.zero);

      expect(rebuilt, 0);
    });

    test('loading and paging go to the lists bloc, and "loaded" reads its state', () async {
      final port = portWith();

      port.loadFriends(showLoading: true, keyword: 'sa');
      port.listenFriendsScroll();
      port.stopFriendsScroll();

      final load = lists.events.whereType<GetFriendsEvent>().single;
      expect([load.loading, load.keyWord], [true, 'sa']);
      expect(lists.events.whereType<AddListenerFriendsEvent>(), hasLength(1));
      expect(lists.events.whereType<RemoveListenerFriendsEvent>(), hasLength(1));
      expect(port.friendsLoaded, isFalse);
      lists.show(lists.state.copyWith(getFriendsRequest: RequestState.loaded));
      expect(port.friendsLoaded, isTrue);
    });

    test('a block takes the person out of the list on screen, an unblock reloads my friends', () {
      final port = portWith();

      port.personBlocked('9');
      port.personUnblocked();

      final removed = lists.events.whereType<RemoveUserEvent>().single;
      expect(removed.userId, '9');
      expect(lists.events.whereType<GetFriendsEvent>().single.loading, isFalse);
    });

    test('the visitors list is fetched ahead of the screen', () {
      portWith().preloadVisitors();

      expect(lists.events.whereType<GetVisitorsEvent>().single.loading, isTrue);
    });
  });

  testWidgets('the follow screen opens on the tab asked for', (tester) async {
    final opened = <RouteSettings>[];
    await tester.pumpWidget(MaterialApp(
      onGenerateRoute: (s) {
        opened.add(s);
        return MaterialPageRoute(builder: (_) => const SizedBox(), settings: s);
      },
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => portWith().openRelations(context, SocialTab.friends),
          child: const Text('go'),
        ),
      ),
    ));

    await tester.tap(find.text('go'));
    await tester.pump();

    final route = opened.firstWhere((r) => r.name == SocialRoutes.friendFollowing);
    expect(route.arguments, SocialTab.friends.index);
    expect(SocialTab.following.index, 0);
    expect(SocialTab.followers.index, 1);
    expect(SocialTab.visitors.index, 3, reason: 'the tab order is the route argument the app has always sent');
  });

  testWidgets('opening a list clears the unread counter of that list only', (tester) async {
    MyDataModel.fromJson(const {
      'id': 1,
      'unread_counter': {'followers': 2, 'friend': 1, 'visitor': 4, 'followeds': 3},
    });
    addTearDown(() => const MyDataModel().clearInstance());
    await tester.pumpWidget(MaterialApp(
      onGenerateRoute: (s) => MaterialPageRoute(builder: (_) => const SizedBox(), settings: s),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => portWith().openRelations(context, SocialTab.visitors),
          child: const Text('go'),
        ),
      ),
    ));

    await tester.tap(find.text('go'));
    await tester.pump();

    final held = unreadCounterField.of(MyDataModel.getInstance().extras)!;
    expect(held.count('visitor'), 0);
    expect(held.count('followers'), 2);
    expect(held.count('friend'), 1);
    expect(held.count('followeds'), 3);
  });

  group('the places the rest of the app reads', () {
    void fill(SocialService port) {
      for (final (place, entry) in socialPlaceEntries(port)) {
        Places.register(place, entry);
      }
    }

    test('social.follow answers ok, or the error of a failed call', () async {
      final use = _Follow(_ok);
      fill(portWith(follow: use));
      final ok = await PlaceActions.run('social.follow', {'op': 'follow', 'userId': '7'});
      expect(ok.ok, isTrue);
      expect(use.asked, ['7']);

      Places.clear();
      fill(portWith(followAnswer: Left(NetworkExceptions.getDioException(Exception('boom')))));
      final bad = await PlaceActions.run('social.follow', {'op': 'follow', 'userId': '7'});
      expect(bad.ok, isFalse);
      expect(bad.unavailable, isFalse);
    });

    test('social.follow unfollows on the unfollow op', () async {
      final use = _Unfollow(_ok);
      fill(portWith(unfollow: use));
      await PlaceActions.run('social.follow', {'op': 'unfollow', 'userId': '4'});
      expect(use.asked, ['4']);
    });

    test('social.blocks and social.relations reach the lists', () async {
      fill(portWith());
      await Places.call('social.blocks', {'op': 'blocked', 'userId': '9'});
      await Places.call('social.blocks', {'op': 'unblocked'});
      await Places.call('social.relations', {'op': 'preload_visitors'});
      expect(lists.events.whereType<RemoveUserEvent>().single.userId, '9');
      expect(lists.events.whereType<GetFriendsEvent>().single.loading, isFalse);
      expect(lists.events.whereType<GetFriendsEvent>().single.refresh, isTrue, reason: 'the friends that come back after an unblock are the app\'s read: the dot stays');
      expect(lists.events.whereType<GetVisitorsEvent>().single.loading, isTrue);
      expect(lists.events.whereType<GetVisitorsEvent>().single.refresh, isFalse, reason: 'the visitors a person taps on to open are a look');
    });

    test('social.friends loads with the keyword and shows the lists state through PeopleSource', () async {
      fill(portWith());
      const friends = PeopleSource('social.friends');
      expect(friends.available, isTrue);
      friends.load(showLoading: true, keyword: 'sa');
      friends.listenScroll();
      friends.stopScroll();
      await Future<void>.delayed(Duration.zero);
      final load = lists.events.whereType<GetFriendsEvent>().single;
      expect([load.loading, load.keyWord, load.refresh], [true, 'sa', true], reason: 'a feature picking a friend: the app\'s read, the dot stays');
      expect(lists.events.whereType<AddListenerFriendsEvent>(), hasLength(1));
      expect(lists.events.whereType<AddListenerFriendsEvent>().single.refresh, isTrue, reason: 'and the pages it scrolls to are the app\'s too');
      expect(lists.events.whereType<RemoveListenerFriendsEvent>(), hasLength(1));
      expect(friends.loaded, isFalse);
      lists.show(lists.state.copyWith(getFriendsRequest: RequestState.loaded));
      expect(friends.loaded, isTrue);
      expect(friends.feed.value.people, isEmpty);
    });

    test('social.visitors loads, listens to the scroll, follows the lists and counts what I have not seen', () async {
      MyDataModel.fromJson(const {
        'id': 1,
        'profile_visitors': 8,
        'unread_counter': {'visitor': 4},
      });
      addTearDown(() => const MyDataModel().clearInstance());
      fill(portWith());
      const visitors = PeopleSource('social.visitors');
      expect(visitors.available, isTrue);

      visitors.load(showLoading: true, keyword: 'sa');
      visitors.listenScroll();
      visitors.stopScroll();
      await Future<void>.delayed(Duration.zero);
      final load = lists.events.whereType<GetVisitorsEvent>().single;
      expect([load.loading, load.keyWord], [true, 'sa']);
      expect(lists.events.whereType<AddListenerVisitorsEvent>(), hasLength(1));
      expect(lists.events.whereType<RemoveListenerVisitorsEvent>(), hasLength(1));

      lists.show(lists.state.copyWith(getVisitors: const [UserModel(id: 9, name: 'Salma')]));
      expect(visitors.feed.value.people.single.name, 'Salma');

      expect(Places.read<int Function()>('social.visitors', 'count')!(), 8);
      expect(Places.read<int Function()>('social.visitors', 'unread')!(), 4);
      final seen = Places.read<ValueListenable<int> Function()>('social.visitors', 'unread_changes')!();
      expect(seen.value, 4);
      final bell = <int>[];
      seen.addListener(() => bell.add(seen.value));
      MyDataModel.updateInstance(extras: MyDataModel.getInstance().extras.withValue('unread_counter', {'visitor': 5}));
      (di<FetchUserDataBloc>() as _UserBloc).poke();
      await Future<void>.delayed(Duration.zero);
      expect(bell, [5]);

      await Places.call('social.visitors', {'op': 'mark_seen'});
      expect(Places.read<int Function()>('social.visitors', 'unread')!(), 0);
    });
  });
}

class _UserBloc extends FetchUserDataBloc {
  _UserBloc() : super(_MyDataUc(), _UserDataUc());

  @override
  void add(event) {}

  void poke() => emit(state.copyWith(reqState: RequestState.loading));
}

class _MyDataUc extends Fake implements FetchMyDataUseCase {}

class _UserDataUc extends Fake implements FetchUserDataUseCase {}
