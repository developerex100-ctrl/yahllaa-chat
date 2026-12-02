// What the walk tests of the profile's screens share: a profile-only install (nothing fills social, chats, gifts...), the
// two blocs the screens read, a router that records what a button pushes, light/dark and left-to-right/right-to-left.

import 'profile_folder_fakes.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart' show userFlag;
import 'package:general/src/core/index.dart' show BaseResponse, NetworkExceptions, ResultFuture, RequestState, MyDataModel, AppLook, AppThemeMode, ThemeChoice, ConstantsManager, GetUserDataParameter;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/core/user_data/user_data_repository.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:dartz/dartz.dart' show Left, Right;
import 'package:general/src/features/profile/presentation/visitor_profile/screens/visitor_profile_page.dart';
import 'package:get_it/get_it.dart';

class _Repo implements UserDataRepository {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// Answers the visited user's request with [json] (the server's `data`).
class _FakeUserUc extends FetchUserDataUseCase {
  _FakeUserUc(this.json) : super(repository: _Repo());
  final Map<String, Object?> json;

  /// What the visited user's request does: how often it was asked, with which query (null for none), whether it is held, whether it fails.
  static int asked = 0;
  static final List<Map<String, String>?> queries = [];
  static Completer<void>? gate;
  static bool fails = false;

  @override
  ResultFuture<BaseResponse<UserModel>> call(GetUserDataParameter params) async {
    asked++;
    queries.add(params.query);
    await gate?.future;
    if (fails) return const Left(NetworkExceptions());
    return Right(BaseResponse<UserModel>(success: true, message: '', data: UserModel.fromJson(json)));
  }
}

/// Answers "my data" with what the signed-in user already holds.
class _FakeMyUc extends FetchMyDataUseCase {
  _FakeMyUc() : super(repository: _Repo());

  /// How often "my data" was asked of the server.
  static int asked = 0;

  @override
  ResultFuture<BaseResponse<MyDataModel>> call() async {
    asked++;
    return Right(BaseResponse<MyDataModel>(success: true, message: '', data: MyDataModel.getInstance()));
  }
}

final myEmpty = <String, Object?>{
  'id': 3,
  'name': 'Sara',
  'uid': '1234567',
  'bio': '',
  'profile': {'joined_at': '2026-01-02'},
};
final myFull = <String, Object?>{
  'id': 3,
  'name': 'Sara',
  'uid': '1234567',
  'bio': 'Hello there',
  'profile': {'joined_at': '2026-01-02', 'gender': 2, 'age': 24, 'image': ''},
};
final otherEmpty = <String, Object?>{
  'id': 9,
  'name': 'Omar',
  'uid': '7654321',
  'bio': '',
  'profile': {'joined_at': '2026-02-03'},
};
final otherFull = <String, Object?>{
  'id': 9,
  'name': 'Omar',
  'uid': '7654321',
  'bio': 'About Omar',
  'profile': {'joined_at': '2026-02-03', 'gender': 1, 'age': 30, 'image': ''},
};

/// The route names a button pushed (the router answers every name but "/" with a stub page) and their arguments.
final List<String> pushed = [];
final List<Object?> pushedArgs = [];
final GlobalKey<NavigatorState> walkNav = GlobalKey<NavigatorState>();

/// The signed-in user's bloc: [other] is what the server answers when another user is asked for;
/// [otherState] is where the visited user's request stands.
class WalkBloc extends FetchUserDataBloc {
  WalkBloc(this.me, Map<String, Object?>? other, {RequestState otherState = RequestState.loaded})
      : super(_FakeMyUc(), _FakeUserUc(other ?? const {})) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(reqState: RequestState.loaded, userEntity: me, reqStateUser: otherState));
  }
  final MyDataModel me;

  void holdOther(UserModel other) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(otherUserEntity: other, reqStateUser: RequestState.loaded));
  }

  /// The signed-in user's data as the server sends it after an edit.
  void setMe(MyDataModel next) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(userEntity: next));
  }
}

/// What the screens asked of the social folder in this test (a fake service in the container).
late FakeSocialService social;

/// The profile feature's `user.flag` place, the way the module registers it: the identity row asks the place for the flag (the base draws none itself).
void registerFlagPlace() => Places.register(
      'user.flag',
      PlaceEntry(id: 'country', feature: 'profile', data: {
        'builder': ((BuildContext context, Map<String, Object?> args) => userFlag(
              context,
              user: args['user'] as UserEntity?,
              iso: args['iso']?.toString(),
              photo: args['photo']?.toString(),
              hidden: args['hidden'] == true,
              height: args['height'] as double?,
              width: args['width'] as double?,
              radius: (args['radius'] as double?) ?? 3,
              cover: args['cover'] == true,
            )),
      }),
    );

void walkSetUp() {
  social = registerProfileFolderFakes();
  pushed.clear();
  pushedArgs.clear();
  _FakeUserUc.asked = 0;
  _FakeUserUc.queries.clear();
  _FakeMyUc.asked = 0;
  _FakeUserUc.gate = null;
  _FakeUserUc.fails = false;
  MyDataModel.fromJson(myEmpty);
}

Future<void> walkTearDown() async {
  Places.clear();
  AppThemeMode.setForTest(null);
  await GetIt.instance.reset();
}

Future<WalkBloc> pumpWalk(
  WidgetTester tester,
  Widget page, {
  bool dark = false,
  bool rtl = false,
  double textScale = 1,
  Map<String, Object?>? other,
  Map<String, Object?>? me,
  bool over = false,
  Completer<void>? hold,
  bool otherFails = false,
  UserModel? staleOther,
}) async {
  _FakeUserUc.gate = hold;
  _FakeUserUc.fails = otherFails;
  AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
  ConstantsManager.colorsNotifier.value++;
  final bloc = WalkBloc(MyDataModel.fromJson(me ?? myEmpty), other);
  // the last person visited, still held by the one bloc of the app
  if (staleOther != null) bloc.holdOther(staleOther);
  GetIt.instance.registerSingleton<FetchUserDataBloc>(bloc);
  tester.view.physicalSize = const Size(375 * 3, 812 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, __) => AppLook(
      builder: (context, look) => MaterialApp(
        theme: look.theme,
        darkTheme: look.theme,
        themeMode: look.themeMode,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: child!),
        ),
        navigatorKey: walkNav,
        onGenerateRoute: (s) {
          if (s.name == '/') {
            return MaterialPageRoute<void>(settings: s, builder: (_) => over ? const Scaffold(body: Text('home')) : page);
          }
          pushed.add(s.name ?? '?');
          pushedArgs.add(s.arguments);
          return MaterialPageRoute<void>(settings: s, builder: (_) => const Scaffold(body: Text('stub')));
        },
      ),
    ),
  ));
  await tester.pump();
  if (over) {
    unawaited(walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => page)));
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 300));
  return bloc;
}

/// How many times the visited user was asked of the server.
int get visitedAsked => _FakeUserUc.asked;

/// The query of each of those asks, in order (`{'is_visit': 'true'}` for a visit, null for an ask that carries none).
List<Map<String, String>?> get visitedQueries => List.unmodifiable(_FakeUserUc.queries);

/// How many times the signed-in user's own data was asked of the server.
int get myAsked => _FakeMyUc.asked;

/// A visited profile: [mine] opens the signed-in user's own (no user id), otherwise [who] is asked for by its id.
Widget visitorOf(Map<String, Object?> who, {required bool mine}) => VisitorProfilePage(
      userId: mine ? null : '${who['id']}',
      userData: mine ? UserModel.fromJson(who) : null,
    );
