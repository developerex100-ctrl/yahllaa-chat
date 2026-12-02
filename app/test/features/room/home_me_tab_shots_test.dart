// A SCREENSHOT TOOL, not a regression test: does nothing unless ME_SHOTS_DIR is set. Draws the "me" tab of the rooms home (my room live, my room
// with nobody in it, no room and empty lists), light and dark, Arabic. The Arabic of the new keys is written here (the server file of the
// rooms module does not carry them yet); the pictures are the design's own, put in the image cache under the URLs the rooms use.
// Drawn with the app's own fonts (NotoSans and the Arabic fixture of the goldens).

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dartz/dartz.dart' show Right;
import 'package:easy_localization/easy_localization.dart' show AssetLoader, EasyLocalization;
import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/cache/image_cache_manager.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/me_view_body.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_state.dart';
import 'package:general/src/features/room/presentation/my_rooms/my_room_card.dart';
import 'package:general/src/features/room/data/model/my_rooms_model.dart';
import 'package:general/src/features/room/room_slots.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/golden_fonts.dart';

const _ar = <String, String>{
  RoomStrings.friends: 'الأصدقاء',
  RoomStrings.following: 'أتابعهم',
  RoomStrings.newest: 'الأحدث',
  RoomStrings.liveNow: 'مباشر الآن',
  RoomStrings.myRoomBadge: 'غرفتي',
  RoomStrings.membersInRoom: '{count} في الغرفة',
  RoomStrings.enterTheRoom: 'دخول الغرفة',
  RoomStrings.openTheRoom: 'فتح الغرفة',
  RoomStrings.noRoomYet: 'ليس لديك غرفة بعد',
  RoomStrings.noRoomYetSub: 'أنشئ غرفتك وادعُ أصدقاءك',
  RoomStrings.createMyRoom: 'إنشاء غرفتي',
  RoomStrings.friendsRoomsNow: 'غرف أصدقائك الآن',
  RoomStrings.followingRoomsNow: 'غرف من تتابعهم الآن',
  RoomStrings.newestRooms: 'أحدث الغرف',
  RoomStrings.roomOwnerLine: 'صاحب الغرفة: {name}',
  RoomStrings.listenersCount: '{count} مستمعين',
  RoomStrings.exploreRooms: 'استكشف الغرف',
  RoomStrings.noRoomsOfFollowing: 'لا توجد غرف لمن تتابعهم الآن',
  RoomStrings.noRoomsHereSub: 'ستظهر هنا عندما تُفتح',
  RoomStrings.enterShort: 'دخول',
};

class _Texts extends AssetLoader {
  const _Texts();
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async => locale.languageCode == 'ar' ? _ar : <String, dynamic>{};
}

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _LoadedUser extends FetchUserDataBloc {
  _LoadedUser() : super(_A(), _B()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(reqState: RequestState.loaded, userEntity: MyDataModel.getInstance()));
  }
}

class _NoAnswer implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => Future.value(Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(const BaseResponse<List<RoomModel>>(success: true, message: '', data: <RoomModel>[])));
}

class _MyUc implements FetchMyRoomDataUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _MyBloc extends FetchMyRoomDataBloc {
  _MyBloc() : super(fetchMyRoomDataUc: _MyUc());
  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void put(FetchMyRoomDataState s) => emit(s);
}

class _HomeBloc extends HomeBloc {
  _HomeBloc() : super(_NoAnswer());
  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void put(HomeState s) => emit(s);
}

const _base = 'https://cdn.example/files/';
const _design = 'E:/New projects/_ops/design/owner-screens-1113/a';
// avatars of the design with the numbered badge cut off (the badge is in the design's sample files, not in the app)
const _avatars = 'E:/DevCache/claude-tmp/claude/7745b49c82465574/29dbd088-4dce-4c6b-89ba-b9af3cb26a30/scratchpad/abdallah/avatars';

void main() {
  final out = Platform.environment['ME_SHOTS_DIR'];
  final enabled = out != null && out.isNotEmpty;
  final key = GlobalKey();

  setUpAll(() async {
    if (!enabled) return;
    await loadGoldenFonts();
    final tmp = Directory.systemTemp.createTempSync('me_shots');
    Hive.init('${tmp.path}/hive');
    EndPoints.androidPath = tmp.path;
    EndPoints.iosPath = tmp.path;
    EndPoints.setStorageBaseUrl(_base);
    final cache = AssetCacheManager();
    for (final f in ['cover.jpg', 'av1.jpg', 'av2.jpg', 'av3.jpg']) {
      final kept = await cache.keepLocalFile('$_base$f', File('${f.startsWith('av') ? _avatars : _design}/$f'));
      debugPrint('KEPT $f ${kept?.path}');
    }
    Directory(out).createSync(recursive: true);
  });

  setUp(() {
    MyDataModel.fromJson(const {'id': 42});
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_LoadedUser());
    homeRoomsHeaderCards.register(myRoomCardSlot);
  });
  tearDown(() async {
    homeRoomsHeaderCards.clear();
    AppThemeMode.setForTest(null);
    MyDataModel.getInstance().clearInstance();
    await GetIt.instance.reset();
  });

  MyRoom mine(int visitors) => MyRoom.fromJson({
        'id': 7,
        'name': 'تبتبت',
        'cover': '${_base}cover.jpg',
        'visitors_count': visitors,
        'visitors_images': ['${_base}av1.jpg', '${_base}av2.jpg', '${_base}av3.jpg'],
      });

  RoomEntity room(String name, String owner, int listeners, String av) =>
      RoomEntity(id: listeners, name: name, visitorsCount: listeners, ownerName: owner, cover: '${_base}cover.jpg', ownerImage: '$_base$av');

  Future<void> shot(WidgetTester t, String name, {required bool dark, required FetchMyRoomDataState mineState, required HomeState Function(HomeState) homeState, int tab = 0}) async {
    debugDisableShadows = false;
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    ConstantsManager.colorsNotifier.value++;
    t.view.physicalSize = const Size(375 * 3, 812 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await EasyLocalization.ensureInitialized();
      final box = await Hive.openBox(KeysManager.USER_BOX);
      await box.put(KeysManager.LANG_CODE_KEY, 'ar');
    });
    Localization.load(const Locale('ar'), translations: Translations(Map<String, dynamic>.of(_ar)));
    final mineBloc = _MyBloc();
    GetIt.instance.registerSingleton<FetchMyRoomDataBloc>(mineBloc);
    final bloc = _HomeBloc();
    bloc.put(homeState(bloc.state));
    await t.pumpWidget(EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'none',
      fallbackLocale: const Locale('en'),
      startLocale: const Locale('ar'),
      assetLoader: const _Texts(),
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => AppLook(
          builder: (context, look) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: goldenTheme(look.theme),
            darkTheme: goldenTheme(look.theme),
            themeMode: look.themeMode,
            builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
            home: RepaintBoundary(
              key: key,
              child: Scaffold(
                backgroundColor: ColorManager.background,
                body: SafeArea(child: Padding(padding: const EdgeInsets.only(top: 56), child: MeViewBody(bloc: bloc))),
              ),
            ),
          ),
        ),
      ),
    ));
    mineBloc.put(mineState);
    await t.pump();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    }
    if (tab != 1) {
      await t.tap(find.byKey(ValueKey('me_switch_${tab == 0 ? 0 : 2}')));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }
    await t.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/ar_${dark ? 'dark' : 'light'}_$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
    debugDisableShadows = true;
  }

  for (final dark in [false, true]) {
    testWidgets('my room live, friends list (${dark ? 'dark' : 'light'})', (t) async {
      if (!enabled) return;
      await shot(
        t,
        'friends',
        dark: dark,
        mineState: FetchMyRoomDataState(requestState: RequestState.loaded, rooms: MyRoomsModel(audio: mine(12))),
        homeState: (s) => s.copyWith(
          reqStateFriends: RequestState.loaded,
          friends: [room('سهرة الجمعة', 'دينا', 8, 'av1.jpg'), room('ركن الأغاني', 'تجربة 2', 21, 'av2.jpg'), room('مجلس الأصدقاء', 'نور الهدى', 34, 'av3.jpg')],
          reqStateFollow: RequestState.loaded,
          follow: [room('ليالي الطرب', 'سارة المنصوري', 9, 'av3.jpg')],
        ),
      );
    });

    testWidgets('no room, nobody followed is live (${dark ? 'dark' : 'light'})', (t) async {
      if (!enabled) return;
      await shot(
        t,
        'empty',
        dark: dark,
        tab: 1,
        mineState: const FetchMyRoomDataState(requestState: RequestState.loaded),
        homeState: (s) => s.copyWith(reqStateFollow: RequestState.empty, follow: const []),
      );
    });
  }

  testWidgets('my room with nobody in it (light)', (t) async {
    if (!enabled) return;
    await shot(
      t,
      'room_not_live',
      dark: false,
      mineState: FetchMyRoomDataState(requestState: RequestState.loaded, rooms: MyRoomsModel(audio: mine(0))),
      homeState: (s) => s.copyWith(reqStateFriends: RequestState.loaded, friends: [room('سهرة الجمعة', 'دينا', 8, 'av1.jpg')]),
    );
  });
}
