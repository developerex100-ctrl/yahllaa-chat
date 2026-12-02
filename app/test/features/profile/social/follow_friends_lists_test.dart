import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/core/index.dart' show AppButton, AppDialog, DioException, DioExceptionType, DioFactory, RequestOptions, Response, StringManager;
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_service.dart';
import 'package:general/src/features/profile/social/domain/use_case/follow_unfollow_use_case.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_friends_or_followers_use_case.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_visitors_usecase.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_event.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_state.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_make_follow_unfollow/follow_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/view/page/f_f_f_screen.dart';
import 'package:general/src/features/profile/social/relation_type.dart';
import 'package:general/src/features/profile/social/social_user.dart';

class _Answer implements MakeFollowUseCase, MakeUnFollowUseCase {
  _Answer({this.refuses = false});

  final bool refuses;

  /// the person ids the app asked the server about, in order
  final calls = <String>[];

  @override
  ResultFuture<BaseResponse<String>> call(String params) async {
    calls.add(params);
    if (refuses) return const Left(NetworkExceptions());
    return const Right(BaseResponse<String>(success: true, message: '', data: null));
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A server that answers the unfriend call (or refuses it) and the state reads after it.
class _Dio extends Fake implements DioFactory {
  _Dio({this.refuses = false});

  final bool refuses;
  final posts = <String>[];

  Response<dynamic> _ok(String path, Object? data) =>
      Response<dynamic>(requestOptions: RequestOptions(path: path), data: {'success': true, 'message': 'ok', 'data': data});

  @override
  dynamic noSuchMethod(Invocation i) {
    final path = i.positionalArguments.first as String;
    final name = i.memberName.toString();
    if (name.contains('post')) {
      posts.add(path);
      if (refuses) {
        throw DioException(
          requestOptions: RequestOptions(path: path),
          response: Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 422, data: {'success': false, 'message': 'refused'}),
          type: DioExceptionType.badResponse,
        );
      }
      return Future.value(_ok(path, {'state': 'none'}));
    }
    return Future.value(_ok(path, path.contains('unseen') ? {'count': 0} : {'state': 'none'}));
  }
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

/// The three lists of the follow screen: following (I follow them: "followed", a tap unfollows at once), followers ("follow back", or
/// "followed" when I follow him back) and friends (only "unfriend"; following has no part in it), all drawn from the same facts.
void main() {
  late GetFollowerOrFollowingBloc lists;
  late _Answer answer;

  int mine(String key) => MyDataModel.getInstance().extras.integer(key);

  UserModel person(int id, {bool iFollow = false, bool followsMe = false}) =>
      UserModel.fromJson({'id': id, 'name': 'P$id', 'is_follow': iFollow, 'is_followed': followsMe});

  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  void seed({List<UserModel>? following, List<UserModel>? followers, List<UserModel>? friends, List<UserModel>? visitors}) => lists.emit(lists.state.copyWith(
      getFollowing: following ?? const [], getFollowers: followers ?? const [], getFriends: friends ?? const [], getVisitors: visitors ?? const []));

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    MyDataModel.fromJson(const {'id': 1, 'number_of_followings': 2, 'number_of_fans': 2, 'number_of_friends': 2});
    lists = GetFollowerOrFollowingBloc(getFriendsOrFollowersUseCase: _Uc(), getVisitorsUc: _VisitorsUc());
    di.registerSingleton<GetFollowerOrFollowingBloc>(lists);
    di.registerSingleton<FetchUserDataBloc>(_UserBloc());
    answer = _Answer();
    di.registerSingleton<FollowBloc>(FollowBloc(makeFollowUseCase: answer, makeUnFollowUseCase: answer));
  });

  tearDown(() async {
    const MyDataModel().clearInstance();
    await lists.close();
    await di.reset();
  });

  group('the lists change at once and together', () {
    test('following back a person of the followers list: he says "followed" there and joins the people I follow, my number moves', () async {
      seed(followers: [person(9, followsMe: true)], following: [person(5, iFollow: true)]);

      lists.add(const MakeFollowLocallyEvent(userId: '9'));
      await settle();

      expect(lists.state.getFollowers.single.isFollow, isTrue);
      expect(lists.state.getFollowers.single.isFollowingMe, isTrue, reason: 'he still follows me');
      expect(lists.state.getFollowing.map((u) => u.id), [9, 5]);
      expect(mine('number_of_followings'), 3);
    });

    test('one person, one state: a follow says "followed" for him in the friends and the visitors too, and an unfollow takes it back there', () async {
      seed(
        following: [person(5, iFollow: true)],
        followers: [person(9, followsMe: true)],
        friends: [person(9, followsMe: true)],
        visitors: [person(9)],
      );

      lists.add(const MakeFollowLocallyEvent(userId: '9'));
      await settle();
      expect(lists.state.getFriends.single.isFollow, isTrue, reason: 'the friends row of the same person');
      expect(lists.state.getVisitors.single.isFollow, isTrue, reason: 'the visitors row of the same person');

      lists.add(const MakeUnfollowLocallyEvent(userId: '9'));
      await settle();
      expect(lists.state.getFriends.single.isFollow, isFalse);
      expect(lists.state.getVisitors.single.isFollow, isFalse);
    });

    test('a second tap on a person already followed is not counted twice', () async {
      seed(followers: [person(9, iFollow: true, followsMe: true)], following: [person(9, iFollow: true)]);

      lists.add(const MakeFollowLocallyEvent(userId: '9'));
      await settle();

      expect(mine('number_of_followings'), 2);
      expect(lists.state.getFollowing.map((u) => u.id), [9]);
    });

    test('unfollowing a person of the following list removes him, my number drops, and he says "follow back" in the followers list', () async {
      seed(following: [person(9, iFollow: true, followsMe: true)], followers: [person(9, iFollow: true, followsMe: true)]);

      lists.add(const MakeUnfollowLocallyEvent(userId: '9'));
      await settle();

      expect(lists.state.getFollowing, isEmpty);
      expect(lists.state.getFollowers.single.isFollow, isFalse);
      expect(lists.state.getFollowers.single.isFollowingMe, isTrue, reason: 'unfollowing him does not make him stop following me');
      expect(mine('number_of_followings'), 1);
    });

    test('unfollowing a person who is in the followers list counts too, and he leaves the people I follow', () async {
      seed(following: [person(9, iFollow: true)], followers: [person(9, iFollow: true, followsMe: true)]);

      lists.add(const MakeUnfollowLocallyEvent(userId: '9'));
      await settle();

      expect(lists.state.getFollowing, isEmpty);
      expect(mine('number_of_followings'), 1);
    });

    test('unfriending removes him from the friends and the friends number drops; the follows stay', () async {
      seed(friends: [person(9, iFollow: true, followsMe: true), person(8)], following: [person(9, iFollow: true)], followers: [person(9, followsMe: true)]);

      lists.add(const MakeUnfriendLocallyEvent(userId: '9'));
      await settle();

      expect(lists.state.getFriends.map((u) => u.id), [8]);
      expect(mine('number_of_friends'), 1);
      expect(lists.state.getFollowing.map((u) => u.id), [9]);
      expect(lists.state.getFollowers.map((u) => u.id), [9]);
      expect(mine('number_of_followings'), 2);
      expect(mine('number_of_fans'), 2);
    });

    test('unfriending someone who is not in the list changes nothing', () async {
      seed(friends: [person(8)]);

      lists.add(const MakeUnfriendLocallyEvent(userId: '9'));
      await settle();

      expect(mine('number_of_friends'), 2);
    });
  });

  Future<void> show(WidgetTester tester, RelationType type, List<UserModel> people) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: TabViewBody(entity: people, localList: const [], fType_: type, reqState: RequestState.loaded),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// A tap, then the time the blocs need: they were made in setUp, outside the widget test's fake clock, so their events run on the real
  /// one (runAsync) and the page redraws after.
  Future<void> tapAndWait(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.runAsync(() async {
      await settle();
      await settle();
    });
    await tester.pump();
  }

  /// The tab the way the page draws it: from the lists bloc, so a change of the lists redraws it.
  Future<void> showLive(WidgetTester tester, RelationType type) async {
    List<UserModel> of(GetFollowerOrFollowingState s) => switch (type) {
          RelationType.followers => s.getFollowers,
          RelationType.friends => s.getFriends,
          _ => s.getFollowing,
        };
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: BlocBuilder<GetFollowerOrFollowingBloc, GetFollowerOrFollowingState>(
              bloc: lists,
              builder: (_, s) => TabViewBody(entity: of(s), localList: const [], fType_: type, reqState: RequestState.loaded),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  group('what each tab draws next to a person', () {
    testWidgets('following: "Followed" for everyone I follow', (tester) async {
      await show(tester, RelationType.following, [person(1, iFollow: true), person(2, iFollow: true, followsMe: true)]);
      expect(find.text('Followed'), findsNWidgets(2));
      expect(find.text('Follow back'), findsNothing);
      expect(find.text('Unfriend'), findsNothing);
    });

    testWidgets('followers: "Follow back" until I follow him, then "Followed"', (tester) async {
      await show(tester, RelationType.followers, [person(1, followsMe: true), person(2, followsMe: true, iFollow: true)]);
      expect(find.text('Follow back'), findsOneWidget);
      expect(find.text('Followed'), findsOneWidget);
    });

    testWidgets('friends: only "Unfriend", whatever the follow rows say', (tester) async {
      await show(tester, RelationType.friends, [person(1), person(2, iFollow: true, followsMe: true)]);
      expect(find.text('Unfriend'), findsNWidgets(2));
      expect(find.text('Followed'), findsNothing);
      expect(find.text('Follow'), findsNothing);
      expect(find.text('Follow back'), findsNothing);
    });
  });

  group('the tap on the button next to a person', () {
    testWidgets('"Followed" unfollows at once: no question, the call goes out, he leaves the list and my number drops', (tester) async {
      seed(following: [person(9, iFollow: true), person(8, iFollow: true)]);
      await showLive(tester, RelationType.following);

      await tapAndWait(tester, find.text('Followed').first);

      expect(find.byType(AppDialog), findsNothing, reason: 'the owner: a tap on "Followed" is the order, nobody is asked');
      expect(answer.calls, ['9']);
      expect(lists.state.getFollowing.map((u) => u.id), [8]);
      expect(find.text('Followed'), findsOneWidget, reason: 'the row of the other person is the only one left');
      expect(mine('number_of_followings'), 1);
    });

    testWidgets('when the server refuses, the row and its "Followed" button are back and the number is what it was', (tester) async {
      await di.unregister<FollowBloc>();
      answer = _Answer(refuses: true);
      di.registerSingleton<FollowBloc>(FollowBloc(makeFollowUseCase: answer, makeUnFollowUseCase: answer));
      seed(following: [person(9, iFollow: true)]);
      await showLive(tester, RelationType.following);

      await tapAndWait(tester, find.text('Followed'));

      expect(answer.calls, ['9'], reason: 'it asked once');
      expect(lists.state.getFollowing.map((u) => u.id), [9]);
      expect(find.text('Followed'), findsOneWidget);
      expect(mine('number_of_followings'), 2);
    });

    testWidgets('"Follow back" becomes "Followed" with the tap, and the button keeps its width', (tester) async {
      seed(followers: [person(9, followsMe: true)]);
      await showLive(tester, RelationType.followers);
      final before = tester.getSize(find.byType(AppButton)).width;

      await tapAndWait(tester, find.text('Follow back'));

      expect(find.text('Followed'), findsOneWidget);
      expect(find.text('Follow back'), findsNothing);
      expect(tester.getSize(find.byType(AppButton)).width, before, reason: 'a button that hugs its label jumped from 72.7 to 80 dp in Arabic');
    });

    testWidgets('"Unfriend" still asks first, and asks before anything is sent', (tester) async {
      seed(friends: [person(9, iFollow: true, followsMe: true)]);
      await showLive(tester, RelationType.friends);

      await tester.tap(find.text('Unfriend'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(AppDialog), findsOneWidget);
      expect(answer.calls, isEmpty);
      expect(lists.state.getFriends.map((u) => u.id), [9]);
    });

    testWidgets('"Unfriend" answered with Cancel in the question: nothing is sent, he stays in the list and the number is what it was', (tester) async {
      final dio = _Dio();
      di.registerSingleton<FriendRequestsService>(FriendRequestsService(dio));
      seed(friends: [person(9, iFollow: true, followsMe: true)]);
      await showLive(tester, RelationType.friends);
      await tester.tap(find.text('Unfriend'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AppDialog), findsOneWidget);

      await tester.tap(find.text(StringManager.cancel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(AppDialog), findsNothing, reason: 'the question is closed');
      expect(dio.posts, isEmpty, reason: 'no unfriend call went out');
      expect(lists.state.getFriends.map((u) => u.id), [9]);
      expect(mine('number_of_friends'), 2);
    });

    testWidgets('every label a button can show has one width: Followed, Follow back, Follow, Unfriend', (tester) async {
      final widths = <String, double>{};
      for (final (label, type, who) in [
        ('Followed', RelationType.following, person(1, iFollow: true)),
        ('Follow back', RelationType.followers, person(2, followsMe: true)),
        ('Follow', RelationType.following, person(3)),
        ('Unfriend', RelationType.friends, person(4)),
      ]) {
        await show(tester, type, [who]);
        expect(find.text(label), findsOneWidget, reason: label);
        widths[label] = tester.getSize(find.byType(AppButton)).width;
      }

      expect(widths.values.toSet().length, 1, reason: 'one width for all, got $widths');
    });
  });

  group('ending a friendship', () {
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    void friends() => lists.emit(lists.state.copyWith(getFriends: [person(9, iFollow: true, followsMe: true), person(8)], getFollowing: [person(9, iFollow: true)]));

    test('he leaves the list and the number drops when the server says yes; the follow rows stay', () async {
      friends();
      final dio = _Dio();

      final outcome = await FriendRequestsService(dio).unfriend('9');

      expect(outcome.ok, isTrue);
      expect(dio.posts.single, endsWith('/unfriend/9'));
      expect(lists.state.getFriends.map((u) => u.id), [8]);
      expect(mine('number_of_friends'), 1);
      expect(lists.state.getFollowing.map((u) => u.id), [9]);
      expect(mine('number_of_followings'), 2);
    });

    test('when the server refuses he is back in the list and the number is what it was', () async {
      friends();

      final outcome = await FriendRequestsService(_Dio(refuses: true)).unfriend('9');

      expect(outcome.ok, isFalse);
      await settle();
      expect(lists.state.getFriends.map((u) => u.id), [9, 8]);
      expect(mine('number_of_friends'), 2);
    });
  });
}
