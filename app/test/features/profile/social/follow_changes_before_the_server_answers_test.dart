import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/social/domain/use_case/follow_unfollow_use_case.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_friends_or_followers_use_case.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_visitors_usecase.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_make_follow_unfollow/follow_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_event.dart';

class _Answer implements MakeFollowUseCase, MakeUnFollowUseCase {
  _Answer(this.gate, {this.refuses = false});

  final Completer<void> gate;
  final bool refuses;

  @override
  ResultFuture<BaseResponse<String>> call(String params) async {
    await gate.future;
    if (refuses) return const Left(NetworkExceptions());
    return const Right(BaseResponse<String>(success: true, message: '', data: null));
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Uc extends Fake implements GetFriendsOrFollowersUseCase {}

class _VisitorsUc extends Fake implements GetVisitorsUc {}

class _UserBloc extends FetchUserDataBloc {
  _UserBloc() : super(_MyDataUc(), _UserDataUc());

  @override
  void add(event) {}
}

class _MyDataUc extends Fake implements FetchMyDataUseCase {}

class _UserDataUc extends Fake implements FetchUserDataUseCase {}

/// "I gave the order, why wait for Pusher?". A follow or an unfollow changes the counts on my profile and the open lists at
/// once; the server's answer comes after, and when it refuses everything goes back and the outcome carries its words.
void main() {
  late GetFollowerOrFollowingBloc lists;

  int mine(String key) => MyDataModel.getInstance().extras.integer(key);

  setUp(() {
    MyDataModel.fromJson(const {'id': 1, 'number_of_followings': 4, 'number_of_fans': 2, 'number_of_friends': 1});
    lists = GetFollowerOrFollowingBloc(getFriendsOrFollowersUseCase: _Uc(), getVisitorsUc: _VisitorsUc());
    di.registerSingleton<GetFollowerOrFollowingBloc>(lists);
    di.registerSingleton<FetchUserDataBloc>(_UserBloc());
  });

  tearDown(() async {
    const MyDataModel().clearInstance();
    await lists.close();
    await di.reset();
  });

  FollowBloc follow(Completer<void> gate, {bool refuses = false}) {
    final answer = _Answer(gate, refuses: refuses);
    return FollowBloc(makeFollowUseCase: answer, makeUnFollowUseCase: answer);
  }

  test('a follow from a profile counts at once, before the server has answered', () async {
    final gate = Completer<void>();
    final bloc = follow(gate);

    final outcome = bloc.performFollow('9');
    await Future<void>.delayed(Duration.zero);
    expect(mine('number_of_followings'), 5, reason: 'the number moved while the call is still open');

    gate.complete();
    expect((await outcome).ok, isTrue);
    expect(mine('number_of_followings'), 5);
    await bloc.close();
  });

  test('an unfollow from a profile counts at once too', () async {
    final gate = Completer<void>();
    final bloc = follow(gate);

    final outcome = bloc.performUnfollow('9');
    await Future<void>.delayed(Duration.zero);
    expect(mine('number_of_followings'), 3);

    gate.complete();
    expect((await outcome).ok, isTrue);
    await bloc.close();
  });

  test('a follow, then an unfollow, from the profile of someone whose lists were never loaded leave the number where it was', () async {
    final bloc = follow(Completer<void>()..complete());
    expect(lists.state.getFollowing, isEmpty, reason: 'nothing was opened in this session');

    expect((await bloc.performFollow('9')).ok, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(mine('number_of_followings'), 5);
    expect((await bloc.performUnfollow('9')).ok, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(mine('number_of_followings'), 4, reason: 'the unfollow counts although he is in no loaded list');
    await bloc.close();
  });

  test('the number of the people I follow never goes below zero, whatever the unfollow finds', () async {
    MyDataModel.fromJson(const {'id': 1, 'number_of_followings': 0, 'number_of_fans': 2, 'number_of_friends': 1});
    final bloc = follow(Completer<void>()..complete());

    expect((await bloc.performUnfollow('9')).ok, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(mine('number_of_followings'), 0);
    await bloc.close();
  });

  test('when the server refuses, the counts and the lists go back and the outcome says so', () async {
    final gate = Completer<void>();
    final bloc = follow(gate, refuses: true);
    final before = lists.state.getFollowing;

    final outcome = bloc.performFollow('9');
    await Future<void>.delayed(Duration.zero);
    expect(mine('number_of_followings'), 5);

    gate.complete();
    final done = await outcome;
    await Future<void>.delayed(Duration.zero);
    expect(done.ok, isFalse);
    expect(done.error, isNotNull);
    expect(mine('number_of_followings'), 4);
    expect(mine('number_of_friends'), 1);
    expect(identical(lists.state.getFollowing, before), isTrue);
    await bloc.close();
  });

  // Friendship is its own relation (a request and its acceptance): following someone, or being followed back, never makes a friend here.
  group('a follow or an unfollow never touches the friends', () {
    UserModel person() => UserModel.fromJson(const {'id': 9, 'name': 'Omar', 'is_following_me': true});

    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    void seed() => lists.emit(lists.state.copyWith(getFollowers: [person()], getVisitors: [person()], getFollowing: [person()], getFriends: [UserModel.fromJson(const {'id': 5, 'name': 'Sara'})]));

    test('following leaves the friends count and list alone', () async {
      seed();
      lists.add(const MakeFollowLocallyEvent(userId: '9'));
      await Future<void>.delayed(Duration.zero);
      expect(mine('number_of_friends'), 1);
      expect(lists.state.getFriends.map((u) => u.id), [5]);
      expect(mine('number_of_followings'), 5);
    });

    test('unfollowing leaves the friends count and list alone', () async {
      seed();
      lists.add(const MakeUnfollowLocallyEvent(userId: '9'));
      await Future<void>.delayed(Duration.zero);
      expect(mine('number_of_friends'), 1);
      expect(lists.state.getFriends.map((u) => u.id), [5]);
    });
  });
}
