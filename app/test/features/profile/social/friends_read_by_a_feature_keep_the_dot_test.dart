// Another feature picks one of my friends (a chat, a CP, a group, a PK) through the place `social.friends`. That is the app reading the list
// for it, not a person looking at his new friends, so every ask says `refresh` (the page after the first one too) and the red dot of the
// friends stays. The friends list of the profile, which a person opens, still clears it.

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/features/profile/social/domain/fff_parameter.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_friends_or_followers_use_case.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_visitors_usecase.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_event.dart';
import 'package:general/src/features/profile/social/presentation/social_service.dart';
import 'package:general/src/features/profile/social/social_places.dart';

/// Answers every ask with an empty page of a friends list of three pages, and keeps what it was asked.
class _Lists extends Fake implements GetFriendsOrFollowersUseCase {
  final asked = <FFFParameter>[];

  @override
  ResultFuture<BaseResponse<List<UserModel>>> call(FFFParameter params) async {
    asked.add(params);
    return Right(BaseResponse<List<UserModel>>(
      success: true,
      message: '',
      paginates: PaginatesModel(currentPage: params.page ?? 1, lastPage: 3),
      data: const <UserModel>[],
    ));
  }
}

class _Visitors extends Fake implements GetVisitorsUc {
  @override
  ResultFuture<BaseResponse<List<UserModel>>> call(FFFParameter? params) async =>
      const Right(BaseResponse<List<UserModel>>(success: true, message: '', data: <UserModel>[]));
}

void main() {
  const friends = PeopleSource('social.friends');
  late _Lists lists;
  late GetFollowerOrFollowingBloc bloc;

  setUp(() {
    lists = _Lists();
    bloc = GetFollowerOrFollowingBloc(getFriendsOrFollowersUseCase: lists, getVisitorsUc: _Visitors());
    di.registerSingleton<GetFollowerOrFollowingBloc>(bloc);
    final service = SocialService(follow: () => throw UnimplementedError('no follow call in this test'), lists: () => bloc);
    for (final (place, entry) in socialPlaceEntries(service)) {
      Places.register(place, entry);
    }
  });

  tearDown(() async {
    Places.clear();
    await bloc.close();
    await di.reset();
  });

  /// The bloc is made in setUp, outside the fake clock of the widget test: what it does after an await runs on the real event loop.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }

  /// The friends as a list on a screen: the controller is the one the lists bloc keeps, which is what pages them.
  Future<void> showTheFriends(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 200,
          child: ListView.builder(
            controller: bloc.state.scrollControllerFriends,
            itemCount: 40,
            itemBuilder: (_, __) => const SizedBox(height: 50),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// The person (or the feature's list) scrolls to the end of the page: the bloc's listener asks for the next one when the last page is not reached.
  Future<void> scrollToTheEnd(WidgetTester tester) async {
    final controller = bloc.state.scrollControllerFriends;
    expect(controller.positions, hasLength(1), reason: 'the list is on the screen with the controller of the bloc');
    expect(bloc.state.lastPageFriends, greaterThan(bloc.state.currentPageFriends), reason: 'the first page said there are more');
    controller.jumpTo(controller.position.maxScrollExtent);
    await settle(tester);
  }

  test('a feature reading the friends asks with refresh: the first page, a search, and the list that comes back after an unblock', () async {
    friends.load(showLoading: true);
    friends.load(keyword: 'sa');
    await Places.call('social.blocks', {'op': 'unblocked'});
    await pumpEventQueue();

    expect(
      lists.asked.map((p) => (p.type, p.page, p.keyWord, p.refresh)),
      unorderedEquals([('3', 1, '', true), ('3', 1, 'sa', true), ('3', 1, '', true)]),
      reason: 'type 3 is the friends list; every one of these asks is the app\'s, none is a person opening his friends',
    );
  });

  test('the friends a person opens in the profile ask without it', () async {
    bloc.add(const GetFriendsEvent(loading: true));
    await pumpEventQueue();

    expect(lists.asked.map((p) => (p.type, p.refresh)), [('3', false)]);
  });

  testWidgets('the pages another feature scrolls to say refresh too', (tester) async {
    await showTheFriends(tester);
    friends.listenScroll();
    friends.load();
    await settle(tester);
    expect(lists.asked.map((p) => (p.page, p.refresh)), [(1, true)]);

    await scrollToTheEnd(tester);

    expect(lists.asked.map((p) => (p.page, p.refresh)), [(1, true), (2, true)]);
  });

  testWidgets('the pages of the friends list a person opens say nothing, even after a feature paged the same list', (tester) async {
    await showTheFriends(tester);
    friends.listenScroll();
    friends.stopScroll();
    bloc.add(AddListenerFriendsEvent());
    bloc.add(const GetFriendsEvent(loading: true));
    await settle(tester);
    expect(lists.asked.map((p) => (p.page, p.refresh)), [(1, false)]);

    await scrollToTheEnd(tester);

    expect(lists.asked.map((p) => (p.page, p.refresh)), [(1, false), (2, false)], reason: 'a person scrolling his friends has looked at them');
  });
}
