import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_event.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_state.dart';
import 'package:general/src/features/profile/social/social_refresh.dart';

import '../../../support/push_shapes.dart';
import 'social_push_shapes.dart';

class _Lists extends Cubit<GetFollowerOrFollowingState> implements GetFollowerOrFollowingBloc {
  _Lists()
      : super(GetFollowerOrFollowingState(
          controller: TextEditingController(),
          scrollControllerVisitor: ScrollController(),
          scrollControllerFriends: ScrollController(),
          scrollControllerFollowers: ScrollController(),
          scrollControllerFollowing: ScrollController(),
        ));

  final events = <Object?>[];

  @override
  void add(Object? event) => events.add(event);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _UserBloc extends FetchUserDataBloc {
  _UserBloc() : super(_MyDataUc(), _UserDataUc());

  final asked = <Object?>[];

  @override
  void add(event) => asked.add(event);
}

class _MyDataUc extends Fake implements FetchMyDataUseCase {}

class _UserDataUc extends Fake implements FetchUserDataUseCase {}

/// nothing waits for Pusher. A push about a follow while the app is open, and the pull down of the menu page, load my counts and
/// the people lists again.
void main() {
  late _Lists lists;
  late _UserBloc user;

  setUp(() {
    lists = _Lists();
    user = _UserBloc();
    di.registerSingleton<GetFollowerOrFollowingBloc>(lists);
    di.registerSingleton<FetchUserDataBloc>(user);
    MyDataModel.fromJson(const {'id': 1});
  });

  tearDown(() async {
    Places.clear();
    const MyDataModel().clearInstance();
    await di.reset();
  });

  test('a follow, a friendship or a visit push refreshes the counts and the lists, sent to one person or to several', () {
    for (final type in ['follow', 'visit-profile', 'friend-request', 'friend-request-accepted']) {
      for (final push in [pushToOnePerson(type), pushToSeveralPeople(type)]) {
        user.asked.clear();
        lists.events.clear();
        refreshOnSocialPush(push);
        expect(user.asked, hasLength(1), reason: '$type as ${push['message-type']}');
        expect(lists.events.whereType<RefreshSocialListsEvent>(), hasLength(1), reason: '$type as ${push['message-type']}');
      }
    }
  });

  test('a push about something else, in either shape, changes nothing', () {
    for (final push in [typedOne, typedMany, numberOne, numberMany, untypedOne, untypedMany, arabicOne, noDataOne, const <String, dynamic>{}]) {
      refreshOnSocialPush(push);
    }
    expect(user.asked, isEmpty);
    expect(lists.events, isEmpty);
  });

  test('the menu page pull down reaches the profile through menu.refresh', () async {
    registerSocialRefresh((_) {});

    final answer = await Places.call('menu.refresh', {});
    expect(answer!['ok'], isTrue);
    expect(user.asked, isEmpty, reason: 'the base reloads my data itself');
    expect(lists.events.whereType<RefreshSocialListsEvent>(), hasLength(1));
  });

  test('on opening, only when the counts are not known yet', () async {
    registerSocialRefresh((_) {});

    final known = MyDataModel.fromJson(const {'id': 1, 'number_of_followings': 3});
    expect(known.extras.has('number_of_followings'), isTrue);
    final skipped = await Places.call('menu.refresh', {'onlyIfUnknown': true});
    expect(skipped!['skipped'], isTrue);
    expect(user.asked, isEmpty);

    const MyDataModel().clearInstance();
    MyDataModel.fromJson(const {'id': 1});
    await Places.call('menu.refresh', {'onlyIfUnknown': true});
    expect(lists.events.whereType<RefreshSocialListsEvent>(), hasLength(1));
  });
}
