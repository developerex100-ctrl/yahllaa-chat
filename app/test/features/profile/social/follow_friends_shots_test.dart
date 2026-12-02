// Not a regression test: a SCREENSHOT TOOL for the three people lists of the follow screen (the people I follow, my followers, my
// friends) and the unfriend question. It does nothing unless FOLLOW_FRIENDS_SHOTS_DIR and FOLLOW_FRIENDS_SHOTS_AR_BUNDLE (the ar.json files the
// server hands the app, joined with `;`: the base's and the Profile feature's) are set: the PNGs go to the directory, in Arabic, light and dark.
//
// It draws the way the phone does: the app's own theme (`LightTheme.theme`, light and dark by the palette, as app.dart builds it), the app's
// ScreenUtil design size (400x900) and flags, real shadows, 2.75 pixels per dp on a 1080x2400 screen, and the friends page with its friend
// requests action in the bar.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/index.dart' show AppBarWidget, ColorManager, DioFactory, Hive, KeysManager, LightTheme, RequestOptions, Response, di;
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/social/domain/use_case/follow_unfollow_use_case.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_friends_or_followers_use_case.dart';
import 'package:general/src/features/profile/social/domain/use_case/get_visitors_usecase.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_service.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_get_f_f_f/get_follower_or_following_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/bloc/bloc_make_follow_unfollow/follow_bloc.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/view/page/f_f_f_screen.dart';
import 'package:general/src/features/profile/social/relation_type.dart';
import 'package:general/src/features/profile/social/social_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Answer implements MakeFollowUseCase, MakeUnFollowUseCase {
  @override
  ResultFuture<BaseResponse<String>> call(String params) async => const Right(BaseResponse<String>(success: true, message: '', data: null));

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A server that has two friend requests waiting (the count on the add-friend icon of the friends page).
class _Dio extends Fake implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation i) => Future.value(Response<dynamic>(
        requestOptions: RequestOptions(path: i.positionalArguments.first as String),
        data: {
          'success': true,
          'message': 'ok',
          'data': {'count': 2},
        },
      ));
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

class _Bundle extends AssetLoader {
  const _Bundle(this.file);
  final String file;

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async => {
        for (final one in file.split(';')) ...jsonDecode(File(one).readAsStringSync()) as Map<String, dynamic>,
      };
}

Future<void> _font(String family, String file) async {
  if (!File(file).existsSync()) return;
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(File(file).readAsBytesSync().buffer)));
  await loader.load();
}

void main() {
  final dir = Platform.environment['FOLLOW_FRIENDS_SHOTS_DIR'];
  final bundle = Platform.environment['FOLLOW_FRIENDS_SHOTS_AR_BUNDLE'];
  final enabled = dir != null && bundle != null;
  final key = GlobalKey();
  late Directory tmp;

  UserModel person(int id, String name, {bool iFollow = false, bool followsMe = false}) =>
      UserModel.fromJson({'id': id, 'name': name, 'profile': const {'image': ''}, 'is_follow': iFollow, 'is_followed': followsMe});

  // the phone: a 1080x2400 screen at 2.75 pixels per dp, so the picture is the screen the person holds
  const density = 2.75;

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: density);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('$dir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    });
  }

  setUpAll(() async {
    if (!enabled) return;
    Directory(dir).createSync(recursive: true);
    tmp = await Directory.systemTemp.createTemp('menna_follow_friends_shots');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    if (!enabled) return;
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  final people = {
    RelationType.following: ('My following', [person(1, 'تجربة 4', iFollow: true), person(2, 'تجربة 5', iFollow: true, followsMe: true), person(3, 'Hana QA A', iFollow: true)]),
    RelationType.followers: ('My followers', [person(4, 'QA John A', followsMe: true), person(2, 'تجربة 5', iFollow: true, followsMe: true), person(5, 'دينا', followsMe: true)]),
    RelationType.friends: ('Friends', [person(1, 'تجربة 4'), person(2, 'تجربة 5', iFollow: true, followsMe: true), person(6, 'Hana QA A')]),
  };

  for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final entry in people.entries) {
      testWidgets('draw ${entry.key.name} ${theme.name}', (tester) async {
        SharedPreferences.setMockInitialValues({});
        await EasyLocalization.ensureInitialized();
        await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
        await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
        await tester.runAsync(() => Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, 'ar'));
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = density;
        addTearDown(tester.view.reset);
        // the test engine paints a shadow as a hard outline unless this is off; a phone paints it soft. The framework checks that the
        // test left it as it found it BEFORE the tear-downs run, so it is put back in the body (finally), not in addTearDown.
        debugDisableShadows = false;
        AppThemeMode.setForTest(theme);
        addTearDown(() => AppThemeMode.setForTest(null));

        MyDataModel.fromJson(const {'id': 1, 'number_of_followings': 3, 'number_of_fans': 3, 'number_of_friends': 3});
        await di.reset();
        final lists = GetFollowerOrFollowingBloc(getFriendsOrFollowersUseCase: _Uc(), getVisitorsUc: _VisitorsUc());
        di.registerSingleton<GetFollowerOrFollowingBloc>(lists);
        di.registerSingleton<FetchUserDataBloc>(_UserBloc());
        di.registerSingleton<FollowBloc>(FollowBloc(makeFollowUseCase: _Answer(), makeUnFollowUseCase: _Answer()));
        di.registerSingleton<FriendRequestsService>(FriendRequestsService(_Dio()));
        addTearDown(() async {
          const MyDataModel().clearInstance();
          await lists.close();
          await di.reset();
        });

        const locale = Locale('ar');
        try {
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: EasyLocalization(
              supportedLocales: const [locale],
              path: 'unused',
              fallbackLocale: locale,
              saveLocale: false,
              assetLoader: _Bundle(bundle!),
              startLocale: locale,
              child: Builder(
                // app.dart: the design size and the flags the phone runs with
                builder: (context) => ScreenUtilInit(
                  designSize: const Size(400, 900),
                  minTextAdapt: true,
                  splitScreenMode: true,
                  ensureScreenSize: true,
                  useInheritedMediaQuery: true,
                  enableScaleText: () => true,
                  builder: (_, __) => MaterialApp(
                    debugShowCheckedModeBanner: false,
                    // app.dart: one theme for both looks, the palette decides light or dark
                    theme: LightTheme.theme,
                    darkTheme: LightTheme.theme,
                    themeMode: AppThemeMode.themeMode,
                    localizationsDelegates: context.localizationDelegates,
                    supportedLocales: context.supportedLocales,
                    locale: context.locale,
                    home: Scaffold(
                      backgroundColor: ColorManager.scaffoldBg,
                      // f_f_f_screen.dart: the friends page carries the friend requests action
                      appBar: AppBarWidget(
                        title: entry.value.$1.tr(),
                        backgroundColor: ColorManager.scaffoldBg,
                        actions: entry.key == RelationType.friends ? const [FriendRequestsAction()] : null,
                      ),
                      body: Column(
                        children: [
                          Expanded(
                            child: TabViewBody(entity: entry.value.$2, localList: const [], fType_: entry.key, reqState: RequestState.loaded),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ));
          await tester.pumpAndSettle();
          await shot(tester, '${entry.key.name}_ar_${theme.name}');

          if (entry.key == RelationType.friends) {
            await tester.tap(find.text(SocialStrings.unfriend.tr()).first);
            await tester.pumpAndSettle();
            await shot(tester, 'friends_unfriend_question_ar_${theme.name}');
          }
        } finally {
          debugDisableShadows = true;
        }
      }, skip: !enabled);
    }
  }
}
