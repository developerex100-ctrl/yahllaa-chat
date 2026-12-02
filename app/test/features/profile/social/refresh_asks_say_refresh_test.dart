// The red dots of the people lists (new followers, new friends, new visitors) go when a PERSON opens a list. The app also asks for the four
// lists by itself (a push about a follow, a friend or a visit while it is open, the pull down of the menu page), and that must not count
// as a look: those asks say `refresh=1`, the asks a person makes by opening, scrolling or searching a list say nothing.

import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/index.dart' show DioFactory, Options, ProgressCallback, CancelToken, RequestOptions, Response;
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/social/data/data_source/social_remote_data_source.dart';
import 'package:general/src/features/profile/social/domain/fff_parameter.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_friends_or_followers_use_case.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_visitors_usecase.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_service.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_event.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/view/page/f_f_f_screen.dart';

/// The server as far as the query goes: the path and the query it was asked with, as Dio puts them on the wire.
class _Dio extends Fake implements DioFactory {
  final sent = <Map<String, String>>[];

  @override
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    bool forceRefresh = false,
    Duration? cacheDuration,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    sent.add({for (final e in (queryParameters ?? const <String, dynamic>{}).entries) e.key: '${e.value}'});
    return Response<dynamic>(
      requestOptions: RequestOptions(path: path, queryParameters: queryParameters ?? {}),
      data: {'success': true, 'message': '', 'data': path.contains('unseen') ? {'count': 0} : <Object?>[]},
    );
  }
}

/// Answers every ask of the three lists with an empty list and keeps what it was asked (and, in [order], when it was asked and when it
/// was answered, next to what the other fakes of the test log). A list named in [hold] answers when its gate opens.
class _Lists extends Fake implements GetFriendsOrFollowersUseCase {
  _Lists(this.order);

  final List<String> order;
  final asked = <FFFParameter>[];
  final hold = <String, Completer<void>>{};

  @override
  ResultFuture<BaseResponse<List<UserModel>>> call(FFFParameter params) async {
    asked.add(params);
    order.add('asked list ${params.type} refresh=${params.refresh}');
    await hold[params.type]?.future;
    order.add('answered list ${params.type}');
    return const Right(BaseResponse<List<UserModel>>(success: true, message: '', data: <UserModel>[]));
  }
}

class _Visitors extends Fake implements GetVisitorsUc {
  _Visitors(this.order);

  final List<String> order;
  final asked = <FFFParameter?>[];
  Completer<void>? hold;

  @override
  ResultFuture<BaseResponse<List<UserModel>>> call(FFFParameter? params) async {
    asked.add(params);
    order.add('asked visitors refresh=${params?.refresh}');
    await hold?.future;
    order.add('answered visitors');
    return const Right(BaseResponse<List<UserModel>>(success: true, message: '', data: <UserModel>[]));
  }
}

/// My data: the bloc that asks for it, with the asks kept in [order] and nothing else done.
class _Me extends FetchUserDataBloc {
  _Me(this.order) : super(_MyDataUc(), _UserDataUc());

  final List<String> order;

  @override
  void add(event) => order.add(event is FetchMyDataEvent ? 'asked my data' : 'asked ${event.runtimeType}');
}

class _MyDataUc extends Fake implements FetchMyDataUseCase {}

class _UserDataUc extends Fake implements FetchUserDataUseCase {}

void main() {
  late List<String> order;
  late _Lists lists;
  late _Visitors visitors;
  late GetFollowerOrFollowingBloc bloc;

  setUp(() {
    order = [];
    lists = _Lists(order);
    visitors = _Visitors(order);
    bloc = GetFollowerOrFollowingBloc(getFriendsOrFollowersUseCase: lists, getVisitorsUc: visitors);
    di.registerSingleton<GetFollowerOrFollowingBloc>(bloc);
  });

  tearDown(() async {
    await bloc.close();
    await di.reset();
  });

  group('the query that reaches the server', () {
    test('a list asked for by the app itself carries refresh=1, a list a person opens carries nothing', () async {
      final dio = _Dio();
      final source = SocialRemoteDataSourceImp(dioFactory: dio);

      await source.getFriendsOrFollowers(const FFFParameter(type: '2', page: 1, keyWord: '', refresh: true));
      await source.getFriendsOrFollowers(const FFFParameter(type: '2', page: 1, keyWord: ''));

      expect(dio.sent, [
        {'keywords': '', 'type': '2', 'page': '1', 'refresh': '1'},
        {'keywords': '', 'type': '2', 'page': '1'},
      ]);
    });

    test('so does the visitors list', () async {
      final dio = _Dio();
      final source = SocialRemoteDataSourceImp(dioFactory: dio);

      await source.getVisitors(page: const FFFParameter(type: '1', page: 1, keyWord: '', refresh: true));
      await source.getVisitors(page: const FFFParameter(type: '1', page: 1, keyWord: ''));
      await source.getVisitors();

      expect(dio.sent, [
        {'keywords': '', 'page': '1', 'refresh': '1'},
        {'keywords': '', 'page': '1'},
        {'keywords': ''},
      ]);
    });
  });

  group('the asks of the lists bloc', () {
    test('RefreshSocialListsEvent asks the four lists from their first page and says refresh in every ask', () async {
      bloc.add(RefreshSocialListsEvent());
      await pumpEventQueue();

      expect(lists.asked.map((p) => p.type).toList()..sort(), ['1', '2', '3'], reason: 'the people I follow, who follow me, the friends');
      expect(visitors.asked, hasLength(1), reason: 'and the visitors');
      for (final ask in [...lists.asked, ...visitors.asked.whereType<FFFParameter>()]) {
        expect(ask.refresh, isTrue, reason: 'list ${ask.type}: the app asked by itself, nobody opened it');
        expect(ask.page, 1);
      }
    });

    test('a person opening, scrolling or searching a list asks without it', () async {
      bloc.add(const GetFriendsEvent(loading: true));
      bloc.add(const GetFollowersEvent(loading: true));
      bloc.add(const GetFollowersThemEvent(loading: true));
      bloc.add(const GetVisitorsEvent(loading: true));
      bloc.add(const GetFriendsEvent(keyWord: 'sara'));
      await pumpEventQueue();

      expect(lists.asked, hasLength(4));
      expect(visitors.asked, hasLength(1));
      expect([...lists.asked, ...visitors.asked.whereType<FFFParameter>()].any((p) => p.refresh), isFalse);
    });
  });

  /// The bloc is made in setUp, outside the fake clock of the widget test: what it does after an await runs on the real event loop.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }

  Future<void> open(WidgetTester tester, int index) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: FFFScreen(index: index)),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await settle(tester);
  }

  group('a list a person has on the screen when the app refreshes by itself', () {
    late _Me me;

    setUp(() {
      di.registerSingleton<FriendRequestsService>(FriendRequestsService(_Dio()));
      me = _Me(order);
      di.registerSingleton<FetchUserDataBloc>(me);
    });

    /// What each list was asked with: the flag of every ask, by list (the screen is opened on 0 following, 1 followers, 2 friends, 3 visitors).
    Map<String, bool> refreshOfEach() => {
          for (final p in lists.asked) 'list ${p.type}': p.refresh,
          for (final p in visitors.asked.whereType<FFFParameter>()) 'visitors': p.refresh,
        };

    for (final (index, key, name) in [
      (0, 'list 1', 'the people I follow'),
      (1, 'list 2', 'the people who follow me'),
      (2, 'list 3', 'the friends'),
      (3, 'visitors', 'the visitors'),
    ]) {
      testWidgets('$name on the screen: it asks like an opening, the other three say refresh', (tester) async {
        await open(tester, index);
        lists.asked.clear();
        visitors.asked.clear();

        bloc.add(RefreshSocialListsEvent());
        await settle(tester);

        expect(refreshOfEach(), {
          for (final k in ['list 1', 'list 2', 'list 3', 'visitors']) k: k != key,
        }, reason: 'the list the person looks at says nothing, so the server moves its mark and the dot does not stay at 1');
      });

      testWidgets('$name on the screen: my data is asked again once its answer is in, not before', (tester) async {
        await open(tester, index);
        order.clear();
        final gate = Completer<void>();
        if (index == 3) {
          visitors.hold = gate;
        } else {
          lists.hold['${index + 1}'] = gate;
        }

        bloc.add(RefreshSocialListsEvent());
        await settle(tester);
        expect(order, isNot(contains('asked my data')), reason: 'the list on the screen has not answered yet: its mark has not moved on the server');

        gate.complete();
        await settle(tester);

        final answered = order.indexOf(index == 3 ? 'answered visitors' : 'answered list ${index + 1}');
        expect(answered, isNonNegative);
        expect(order.where((e) => e == 'asked my data'), hasLength(1));
        expect(order.indexOf('asked my data'), greaterThan(answered), reason: 'my data comes after the answer, so the dot it brings is the server\'s 0');
      });
    }

    testWidgets('the screen goes away: the list says refresh again, and the refresh asks no my data of its own', (tester) async {
      await open(tester, 1);
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      order.clear();
      lists.asked.clear();
      visitors.asked.clear();

      bloc.add(RefreshSocialListsEvent());
      await settle(tester);

      expect(refreshOfEach(), {'list 1': true, 'list 2': true, 'list 3': true, 'visitors': true});
      expect(order, isNot(contains('asked my data')), reason: 'nothing was looked at, so no dot is settled; the caller asks my data itself');
    });

    testWidgets('a list that is on two screens stays on the screen when the second one goes away', (tester) async {
      final second = ValueNotifier<bool>(true);
      addTearDown(second.dispose);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: second,
            builder: (_, showSecond, __) => Stack(children: [
              const FFFScreen(key: ValueKey('first'), index: 1),
              if (showSecond) const FFFScreen(key: ValueKey('second'), index: 1),
            ]),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await settle(tester);
      expect(find.byType(FFFScreen), findsNWidgets(2), reason: 'two screens of the people who follow me');

      second.value = false;
      await tester.pump();
      await settle(tester);
      expect(find.byType(FFFScreen), findsOneWidget, reason: 'the second one is gone, the first is still there');
      order.clear();
      lists.asked.clear();
      visitors.asked.clear();

      bloc.add(RefreshSocialListsEvent());
      await settle(tester);

      expect(refreshOfEach()['list 2'], isFalse, reason: 'the first screen of the people who follow me is still there');
      expect(refreshOfEach()['list 1'], isTrue);
    });
  });

  group('opening the screen of a list', () {
    setUp(() {
      di.registerSingleton<FriendRequestsService>(FriendRequestsService(_Dio()));
    });

    for (final (index, type, name) in [(0, '1', 'the people I follow'), (1, '2', 'the people who follow me'), (2, '3', 'the friends')]) {
      testWidgets('$name: one ask for list $type and it does not say refresh', (tester) async {
        await open(tester, index);

        expect(lists.asked.map((p) => (p.type, p.refresh, p.page)), [(type, false, 1)]);
        expect(visitors.asked, isEmpty);
      });
    }

    testWidgets('the visitors: one ask and it does not say refresh', (tester) async {
      await open(tester, 3);

      expect(visitors.asked.map((p) => (p?.refresh, p?.page)), [(false, 1)]);
      expect(lists.asked, isEmpty);
    });
  });
}
