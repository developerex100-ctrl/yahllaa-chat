import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/push_kinds.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/services/notification/notification_service.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/profile_module.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_event.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_state.dart';
import 'package:get_it/get_it.dart';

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

/// social_refresh_test calls the refresh by hand. This one goes the way a push really goes in: the module registers its listener with the
/// base when the app is built (registerDependencies), and a push that arrives while the app is open reaches it through
/// NotificationService.onForegroundPush. A module that forgets the listener, or a type read from the wrong key, stops the counts and the lists
/// refreshing and nothing else notices.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Lists lists;
  late _UserBloc user;

  setUp(() {
    PushKinds.foregroundListeners.clear();
    lists = _Lists();
    user = _UserBloc();
    di.registerSingleton<GetFollowerOrFollowingBloc>(lists);
    di.registerSingleton<FetchUserDataBloc>(user);
    MyDataModel.fromJson(const {'id': 1});
  });

  tearDown(() async {
    PushKinds.foregroundListeners.clear();
    Places.clear();
    const MyDataModel().clearInstance();
    await di.reset();
  });

  test('the app, once built, hears a follow, a friend request or a visit push that arrives while it is open, in both shapes the server sends', () {
    ProfileModule().registerDependencies(GetIt.asNewInstance());

    for (final type in ['follow', 'visit-profile', 'friend-request', 'friend-request-accepted']) {
      for (final push in [pushToOnePerson(type), pushToSeveralPeople(type)]) {
        user.asked.clear();
        lists.events.clear();

        NotificationService().onForegroundPush(RemoteMessage(data: push));

        expect(user.asked, hasLength(1), reason: '$type as ${push['message-type']}: my counts');
        expect(lists.events.whereType<RefreshSocialListsEvent>(), hasLength(1), reason: '$type as ${push['message-type']}: the lists');
      }
    }
  });

  test('a push about something else changes nothing', () {
    ProfileModule().registerDependencies(GetIt.asNewInstance());

    for (final push in [typedOne, typedMany]) {
      NotificationService().onForegroundPush(RemoteMessage(data: push));
    }

    expect(user.asked, isEmpty);
    expect(lists.events, isEmpty);
  });
}
