import 'package:general/src/core/base/public_id.dart';
import 'package:general/src/components/id_look/decorated_id_view.dart';
import 'package:general/src/components/id_look/id_look_entity.dart';
import 'package:general/src/components/id_look/id_decorations.dart';
import 'package:general/src/features/special_id/presentation/look/special_id_line.dart';
import 'package:general/src/features/special_id/presentation/look/special_id_args.dart';
import 'package:general/src/features/special_id/special_id_view.dart';
// app#756 / app#203: the room's profile card must draw the worn profile frame
// even when the device's cached frame list predates it, and the store/bag
// preview must be that same card with the user's real data and no live buttons.
import 'package:general/src/features/mall/test_mall_bag_param.dart';
import 'package:general/src/features/profile/uid/uid_places.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/mall/bag_types.dart';
import 'dart:async';
import 'package:general/src/features/mall/mall.dart';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/widgets/identity/identity_row.dart';
import 'package:general/src/features/room/presentation/room_look_previews.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/utils/methods.dart';
import 'package:general/src/features/animated_media/widgets/cache_pag_widget.dart';
import 'package:general/src/features/animated_media/widgets/cache_vap_widget.dart';
import 'package:general/src/components/utd_stream/catalog_lookup.dart';
import 'package:general/src/features/mall/data/model/vip_frames_model.dart';
import 'package:general/src/features/mall/look_caches.dart';
import 'package:general/src/features/mall/look_catalogs.dart';
import 'package:general/src/features/badges/data/user_badges_model.dart';
import 'package:general/src/features/profile/social/domain/use_case/follow_unfollow_use_case.dart';
import 'package:general/src/features/badges/domain/badges_use_cases.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/room/data/data_source/base_room_remote_data_source.dart';
import 'package:general/src/features/room/domain/base_repository/room_base_repository.dart';
import 'package:general/src/features/room/engine/use_case/fetch_users_data_uc.dart';
import 'package:general/src/features/room/presentation/component/profile/user_room_profile.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/features/special_id/presentation/special_id_showcase.dart';
import 'package:general/src/features/special_id/presentation/special_id_store_kind.dart';
import 'package:general/src/features/mall/presentation/controller/test_items_controller.dart';
import 'package:general/src/features/room/data/model/extra_profile_data_model.dart';
import 'package:general/src/features/badges/bloc/get_user_badges_bloc.dart';
import 'package:general/src/features/room/domain/use_case/extra_profile_data_uc.dart';
import 'package:general/src/components/utd_stream/user_in_room_model.dart';
import 'package:general/src/features/room/presentation/component/profile/bloc/extra_data_profile_bloc.dart';
import 'package:general/src/features/room/presentation/component/profile/new_profile_body.dart';
import 'package:general/src/features/room/presentation/component/profile/profile_body.dart';
import 'package:general/src/features/room/presentation/component/profile/profile_card_preview.dart';
import 'package:general/src/features/room/presentation/component/profile/profile_frame_catalog.dart';
import 'package:general/src/features/room/presentation/component/profile/profile_frame_preview.dart';
import 'package:general/src/features/room/room.dart';

/// Use cases that never answer, so the card's own fetches stay pending.
class _HangExtra implements ExtraProfileDataUc {
  @override
  ResultFuture<BaseResponse<ExtraProfileDataModel>> call(String params) =>
      Completer<Either<NetworkExceptions, BaseResponse<ExtraProfileDataModel>>>()
          .future;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _HangBadges implements UserBadgeUc {
  @override
  ResultFuture<BaseResponse<UserBadgesModel>> call(int params) =>
      Completer<Either<NetworkExceptions, BaseResponse<UserBadgesModel>>>()
          .future;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _FakeExtraBloc extends FetchExtraDataBloc {
  _FakeExtraBloc() : super(_HangExtra());
}

class _FakeBadgesBloc extends GetUserBadgesBloc {
  _FakeBadgesBloc() : super(userBadgeUc: _HangBadges());
}

const _frameUrl = 'https://c/frames/1040.png';

Map<String, dynamic> _ware(int id, String url, String type) => {
      'id': id,
      'img2': url,
      'level': 0,
      'image_type': type,
      'half_image_profile': false,
    };

/// The /users/details answer the room card is built from, as the server
/// words it: the worn frame is `profile_frame_id`.
class _DetailsDio implements DioFactory {
  _DetailsDio(this.frameId, {this.idStyle});
  final Object? frameId;
  final Map<String, dynamic>? idStyle;
  @override
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    bool forceRefresh = false,
    Duration? cacheDuration,
    bool serveCacheOn5xx = true,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async =>
      Response(requestOptions: RequestOptions(path: path), data: {
        'success': true,
        'message': '',
        'data': [
          {
            'id': 4608519,
            'name': 'Utd Steam',
            'uid': '4608519',
            'profile_frame_id': frameId,
            if (idStyle != null) 'id_style': idStyle,
          },
        ],
      });
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _DetailsRepo implements RoomBaseRepository {
  _DetailsRepo(this.source);
  final BaseRoomRemoteDataSource source;
  @override
  ResultFuture<BaseResponse<List<UserModel>>> fetchUsersData(
          {required List<String> userIds}) async =>
      Right(await source.fetchUsersData(userIds: userIds));
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _cacheFrames(List<Map<String, dynamic>> wares) =>
    HiveManager().saveData(
        LookCaches.framesBox, LookCaches.vipFramesKey, jsonEncode(wares));

UserInRoomModel _user({String frameId = '1040'}) => UserInRoomModel(
      id: 7,
      name: 'Sara',
      image: '',
      uid: '77',
      profileFrameId: frameId,
      gender: 1,
      age: 20,
    );

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: child)),
      ),
    );

Widget _newBody(UserInRoomModel user, {ProfileFramePreview? preview}) =>
    NewProfileBody(
      roomData: EnterRoomModel(),
      userData: user,
      isMyProfile: false,
      userId: '${user.id}',
      preview: preview,
    );

Widget _oldBody(UserInRoomModel user) => ProfileBody(
      roomData: EnterRoomModel(),
      userData: user,
      isMyProfile: false,
      userId: '${user.id}',
    );

Finder _frameImage(String url) => find.byWidgetPredicate(
    (w) => w is ImageViewWidget && w.url == url,
    description: 'frame image $url');

void main() {
  setUpAll(() => Places.register(
        'profile.id_look',
        PlaceEntry(id: 'special_id', feature: 'special_id', data: {
          'line': (Map<String, Object?> args) {
            final line = SpecialIdArgs.fromMap(args);
            if (Methods.safeHexColor(line.color) == null) return null;
            return SpecialIdLine(args: line);
          },
        }),
      ));
  setUpAll(() => IdDecorations.provide((a) => SpecialIdLine(args: SpecialIdArgs(value: a.value, color: a.color, animation: a.animation, animate: a.animate, lineStyle: a.lineStyle, plainColor: a.plainColor, surface: a.surface))));

  Places.register(publicIdPlace, userUidEntry);
  // what the special ID feature fills in the public ID place: the line of a user who wears a look (the identity row asks for it)
  Places.register(
    publicIdPlace,
    PlaceEntry(id: 'special_id', feature: 'special_id', data: {
      'line': (PublicIdLine line) {
        final look = specialIdLookOf(line.extras);
        if (look == null) return null;
        return SpecialIdLine(args: SpecialIdArgs(value: line.value, color: look.color, animation: look.animation, animate: line.animate, lineStyle: line.lineStyle, plainColor: line.plainColor, surface: line.surface));
      },
    }),
  );
  registerRoomLookPreviews();
  late int fetches;

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('pfc').path);
  });

  setUp(() async {
    EndPoints.setStorageBaseUrl('https://c/');
    LookCatalogs.register();
    fetches = 0;
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerFactory<FetchExtraDataBloc>(() => _FakeExtraBloc());
    di.registerFactory<GetUserBadgesBloc>(() => _FakeBadgesBloc());
    ProfileFrameCatalog.fetchFresh = () async {
      fetches++;
      final ware = VipFramesModel.fromJson(_ware(1040, _frameUrl, 'png'));
      return [CatalogItem(id: ware.id ?? 0, image: ware.image ?? '', imageType: ware.imageType ?? '')];
    };
  });

  tearDown(() async {
    await di.reset();
  });

  for (final entry in {
    'new card': _newBody,
    'classic card': _oldBody,
  }.entries) {
    group(entry.key, () {
      testWidgets('draws a worn frame that the cached list does not have',
          (tester) async {
        await tester.runAsync(() => _cacheFrames([_ware(1, 'https://c/old.png', 'png')]));
        await tester.runAsync(() async {
          await tester.pumpWidget(_host(entry.value(_user())));
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pump();
        expect(fetches, 1);
        expect(_frameImage(_frameUrl), findsOneWidget);
      });

      testWidgets('a cached frame draws at once without asking the server',
          (tester) async {
        await tester.runAsync(() => _cacheFrames([_ware(1040, _frameUrl, 'png')]));
        await tester.pumpWidget(_host(entry.value(_user())));
        expect(_frameImage(_frameUrl), findsOneWidget);
        expect(fetches, 0);
      });

      testWidgets('no worn frame: nothing drawn, nothing fetched',
          (tester) async {
        await tester.runAsync(() => _cacheFrames([_ware(1040, _frameUrl, 'png')]));
        await tester.pumpWidget(_host(entry.value(_user(frameId: '0'))));
        expect(_frameImage(_frameUrl), findsNothing);
        expect(fetches, 0);
      });
    });
  }

  for (final entry in {'new card': _newBody, 'classic card': _oldBody}.entries) {
    testWidgets('${entry.key}: a pag frame goes to the PAG player',
        (tester) async {
      final seen = <String>[];
      PagPlayerHook.builder = ({
        required String url,
        double? width,
        double? height,
        required bool loop,
        Widget? fallback,
      }) {
        seen.add(url);
        return const SizedBox(key: Key('pag-slot'));
      };
      addTearDown(() => PagPlayerHook.builder = null);
      await tester.runAsync(() => _cacheFrames([_ware(1040, 'https://c/frames/1040.pag', 'pag')]));
      await tester.pumpWidget(_host(entry.value(_user())));
      expect(seen, ['https://c/frames/1040.pag']);
    });
  }

  for (final entry in {'new card': _newBody, 'classic card': _oldBody}.entries) {
    testWidgets('${entry.key}: the declared pag type alone routes to PAG (no extension)',
        (tester) async {
      final seen = <String>[];
      PagPlayerHook.builder = ({
        required String url,
        double? width,
        double? height,
        required bool loop,
        Widget? fallback,
      }) {
        seen.add(url);
        return const SizedBox(key: Key('pag-slot'));
      };
      addTearDown(() => PagPlayerHook.builder = null);
      await tester.runAsync(() => _cacheFrames([_ware(1040, 'https://c/frames/1040', 'pag')]));
      await tester.pumpWidget(_host(entry.value(_user())));
      expect(seen, ['https://c/frames/1040']);
    });
  }

  testWidgets('a vap frame uses the vap player, not a still image',
      (tester) async {
    await tester.runAsync(() => _cacheFrames([_ware(1040, 'https://c/frames/1040.mp4', 'vap')]));
    await tester.pumpWidget(_host(_newBody(_user())));
    expect(find.byType(CachedVapWidget), findsOneWidget);
  });

  group('the whole chain, server answer to drawn frame', () {
    Future<void> openCardFor(WidgetTester tester, Object? frameId) async {
      di.registerFactory<FetchUsersDataUc>(() =>
          FetchUsersDataUc(_DetailsRepo(RoomRemoteDataSourceImp(_DetailsDio(frameId)))));
      await tester.runAsync(() async {
        await _cacheFrames([_ware(1040, _frameUrl, 'png')]);
        await UsersCache().removeUser(4608519);
        await tester.pumpWidget(_host(UserRoomProfile(
            roomData: EnterRoomModel(), userId: '4608519')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      // The fetch's 5s timeout timer.
      await tester.pump(const Duration(seconds: 6));
    }

    testWidgets('users/details profile_frame_id 1040 reaches the card as a frame',
        (tester) async {
      await openCardFor(tester, '1040');
      expect(find.textContaining('Utd Steam'), findsWidgets);
      expect(_frameImage(_frameUrl), findsOneWidget);
    });

    testWidgets('a numeric profile_frame_id works the same', (tester) async {
      await openCardFor(tester, 1040);
      expect(_frameImage(_frameUrl), findsOneWidget);
    });

    testWidgets("profile_frame_id '0' (nothing worn) draws no frame",
        (tester) async {
      await openCardFor(tester, '0');
      expect(find.textContaining('Utd Steam'), findsWidgets);
      expect(_frameImage(_frameUrl), findsNothing);
      expect(fetches, 0);
    });

    testWidgets('the cache round trip keeps the worn frame', (tester) async {
      await tester.runAsync(() async {
        await UsersCache().setUser(UserInRoomModel(
            id: 4608519, name: 'Utd Steam', profileFrameId: '1040'));
      });
      final back = UsersCache().getUser(4608519)!;
      expect(back.profileFrameId, '1040');
    });
  });

  group('the special ID on the room card', () {
    UserInRoomModel special() => UserInRoomModel(
          id: 7,
          name: 'Sara',
          image: '',
          uid: '22222',
          gender: 1,
          age: 20,
          imageColorEntity:
              const ImageColorEntity(color: '#E91E63', animation: 'glow'),
        );

    SpecialIdArgs idOf(WidgetTester tester) => tester.widget<SpecialIdLine>(find.byType(SpecialIdLine).first).args;

    for (final entry in {'new card': _newBody, 'classic card': _oldBody}.entries) {
      testWidgets('${entry.key}: the ID reads "ID:" then the value in its color and effect',
          (tester) async {
        await tester.pumpWidget(_host(entry.value(special())));
        final id = idOf(tester);
        expect(id.value, '22222');
        expect(id.color, '#E91E63');
        expect(id.animation, 'glow');
        expect(find.byKey(SpecialIdLine.labelKey), findsOneWidget);
        expect(find.text('ID:'), findsOneWidget);
        expect(find.text('22222'), findsOneWidget);
      });

      testWidgets('${entry.key}: an ordinary ID is the single "ID: value" line',
          (tester) async {
        await tester.pumpWidget(_host(entry.value(UserInRoomModel(
            id: 7, name: 'Sara', image: '', uid: '777', gender: 1, age: 20))));
        expect(find.text('ID: 777'), findsOneWidget);
        expect(find.byKey(SpecialIdLine.labelKey), findsNothing);
      });
    }

    testWidgets('my own card shows my CURRENT ID look, not the stale cached one',
        (tester) async {
      MyDataModel.fromJson({
        'id': 7,
        'name': 'Sara',
        'uid': '22222',
        'special_ware_id': 1054,
        'id_style': {'color': '#FFFFFF', 'animation': 'glow'},
      });
      await tester.runAsync(() async {
        await _cacheFrames([]);
        // What the card cached hours ago, before the panel restyled the ID.
        await UsersCache().setUser(UserInRoomModel(
            id: 7, name: 'Sara', image: '', uid: '22222', gender: 1, age: 20));
        await tester.pumpWidget(_host(
            UserRoomProfile(roomData: EnterRoomModel(), userId: '7')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      final id = idOf(tester);
      expect(id.color, '#FFFFFF');
      expect(id.animation, 'glow');
      expect(id.value, '22222');
      await tester.pump(const Duration(seconds: 6));
      MyDataModel.getInstance().clearInstance();
    });

    testWidgets(
        "someone else's card takes the server's fresh ID look over the cached one",
        (tester) async {
      MyDataModel.fromJson({'id': 99, 'uid': '1'});
      di.registerFactory<FetchUsersDataUc>(() => FetchUsersDataUc(_DetailsRepo(
          RoomRemoteDataSourceImp(_DetailsDio('0',
              idStyle: {'color': '#00AA00', 'animation': 'pulse'})))));
      await tester.runAsync(() async {
        await _cacheFrames([]);
        // Cached hours ago, before the panel restyled the ID.
        await UsersCache().setUser(UserInRoomModel(
            id: 4608519,
            name: 'Utd Steam',
            image: '',
            uid: '22222',
            gender: 1,
            age: 20,
            imageColorEntity:
                const ImageColorEntity(color: '#E91E63', animation: 'glow')));
        await tester.pumpWidget(_host(
            UserRoomProfile(roomData: EnterRoomModel(), userId: '4608519')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      final id = idOf(tester);
      expect(id.color, '#00AA00', reason: 'the fresh payload, not the cache');
      expect(id.animation, 'pulse');
      await tester.pump(const Duration(seconds: 6));
      MyDataModel.getInstance().clearInstance();
    });

    testWidgets("someone else's card keeps what it was built with",
        (tester) async {
      MyDataModel.fromJson({
        'id': 99,
        'uid': '1',
        'id_style': {'color': '#00FF00', 'animation': 'pulse'},
      });
      await tester.runAsync(() async {
        await _cacheFrames([]);
        await UsersCache().setUser(special());
        await tester.pumpWidget(_host(
            UserRoomProfile(roomData: EnterRoomModel(), userId: '7')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      final id = idOf(tester);
      expect(id.color, '#E91E63');
      expect(id.animation, 'glow');
      await tester.pump(const Duration(seconds: 6));
      MyDataModel.getInstance().clearInstance();
    });
  });

  group('the store preview of a special ID', () {
    testWidgets('is my profile card with THIS ID, its color and its effect',
        (tester) async {
      MyDataModel.fromJson({'id': 7, 'name': 'Mohamed Real', 'uid': '4108'});
      await tester.runAsync(() => _cacheFrames([]));
      await tester.runAsync(() async {
        await tester.pumpWidget(_host(const ProfileCardPreview(
          idValue: '555',
          idStyle: ImageColorEntity(color: '#E91E63', animation: 'neon'),
        )));
      });
      await tester.pump();
      final id = tester.widget<SpecialIdLine>(find.byType(SpecialIdLine).first).args;
      expect(id.value, '555');
      expect(id.color, '#E91E63');
      expect(id.animation, 'neon');
      expect(find.text('ID:'), findsOneWidget);
      expect(find.textContaining('Mohamed Real'), findsOneWidget,
          reason: 'the rest of the card is my real data');
      expect(find.textContaining('4108'), findsNothing,
          reason: 'my own number is replaced by the previewed one');
    });

    testWidgets('tapping a special ID in the store opens that card, not a picture',
        (tester) async {
      MyDataModel.fromJson({'id': 7, 'name': 'Mohamed Real', 'uid': '4108'});
      await tester.runAsync(() => _cacheFrames([]));
      late BuildContext ctx;
      await tester.pumpWidget(_host(Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      const SpecialIdStoreKind().previewTap(
        ctx,
        const MallEntity(
          name: 'label',
          title: '555',
          idStyle: ImageColorEntity(color: '#E91E63', animation: 'glow'),
        ),
        MallOrBagType.kind,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final card = tester.widget<ProfileCardPreview>(find.byType(ProfileCardPreview));
      expect(card.idValue, '555');
      expect(card.idStyle!.animation, 'glow');
      expect(_frameImage('https://c/black-square.png'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('the showcase cell is the same ID widget on the card surface; '
        'every value has the pill, and it reads 4.5:1 (khaled v28)', (tester) async {
      Widget cell(String color) => _host(SpecialIdShowcase(
          value: '555', color: color, animation: 'glow', width: 700));
      for (final color in ['#E91E63', '#14121C', '#FFFFFF']) {
        await tester.pumpWidget(cell(color));
        expect(find.byType(SpecialIdLine), findsOneWidget);
        final pill = tester.widget<Container>(find.byKey(SpecialIdLine.capsuleKey)).decoration! as BoxDecoration;
        expect(ColorManager.contrastRatio(Methods.safeHexColor(color)!, pill.color!), greaterThanOrEqualTo(4.5), reason: color);
      }
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('preview', () {
    testWidgets(
        'is the room card with MY real data and the chosen frame, '
        'and ignores touches', (tester) async {
      MyDataModel.fromJson({
        'id': 41,
        'name': 'Mohamed Real',
        'uid': '4108',
      });
      await tester.runAsync(() => _cacheFrames([]));
      await tester.runAsync(() async {
        await tester.pumpWidget(_host(const ProfileCardPreview(
          frame: ProfileFramePreview(image: _frameUrl, imageType: 'png'),
        )));
      });
      await tester.pump();
      expect(find.byType(NewProfileBody).evaluate().length +
              find.byType(ProfileBody).evaluate().length,
          1);
      expect(_frameImage(_frameUrl), findsOneWidget,
          reason: 'the previewed frame, though no profile_frame_id is worn');
      expect(find.textContaining('Mohamed Real'), findsOneWidget);
      expect(fetches, 0, reason: 'a preview never asks for a worn frame');
      expect(
        find.ancestor(
            of: find.byType(NewProfileBody).evaluate().isNotEmpty
                ? find.byType(NewProfileBody)
                : find.byType(ProfileBody),
            matching: find.byWidgetPredicate(
                (w) => w is IgnorePointer && w.ignoring)),
        findsWidgets,
        reason: 'buttons are dead in a preview',
      );
    });
  });

  group('the small profile sheet is as tall as its data, the ID is right under the name', () {
    UserInRoomModel withAgency() => const UserInRoomModel(
          id: 7,
          name: 'Sara',
          image: '',
          uid: '77',
          profileFrameId: '0',
          gender: 1,
          age: 20,
          myAgency: {'id': 5, 'name': 'Falcon', 'image': ''},
        );

    for (final entry in {'new card': _newBody, 'classic card': _oldBody}.entries) {
      testWidgets('${entry.key}: a user with little to show gets a shorter sheet than one with an agency card', (tester) async {
        tester.view.physicalSize = const Size(375, 812);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final previousHandler = FlutterError.onError;
        final problems = <String>[];
        FlutterError.onError = (d) => problems.add(d.exceptionAsString().split('\n').first);
        addTearDown(() => FlutterError.onError = previousHandler);
        await tester.pumpWidget(_host(entry.value(_user(frameId: '0'))));
        final few = tester.getSize(find.byType(entry.key == 'new card' ? NewProfileBody : ProfileBody)).height;
        await tester.pumpWidget(_host(entry.value(withAgency())));
        final full = tester.getSize(find.byType(entry.key == 'new card' ? NewProfileBody : ProfileBody)).height;

        FlutterError.onError = previousHandler;
        expect(problems, isEmpty);
        // the classic body has no agency card: its height is its content's either way, never the cap
        expect(few, entry.key == 'new card' ? lessThan(full) : lessThanOrEqualTo(full));
        expect(few, lessThan(812 * 0.75), reason: 'wraps its content, not the cap');
        expect(full, lessThanOrEqualTo(812 * 0.75 + 1));
      });

      testWidgets('${entry.key}: the ID is in the first row of the identity block (with the flag and age), under the name, and the levels row is under it', (tester) async {
        tester.view.physicalSize = const Size(375, 812);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_host(entry.value(_user(frameId: '0'))));
        await tester.pump();

        expect(find.byKey(const ValueKey('profile_id_row')), findsNothing, reason: 'the ID has no line of its own any more');
        final name = tester.getRect(find.byType(GradientNameText));
        final chips = tester.getRect(find.byKey(const ValueKey('identity_block_chips')));
        final marks = tester.getRect(find.byKey(const ValueKey('identity_block_marks')));
        expect(find.descendant(of: find.byKey(const ValueKey('identity_block_chips')), matching: find.text('ID: 77')), findsOneWidget, reason: 'the ID is written in the first row');
        expect(chips.top, greaterThanOrEqualTo(name.bottom - 1));
        expect(chips.top - name.bottom, lessThan(24), reason: 'the first row follows the name at once');
        expect(marks.top, greaterThanOrEqualTo(chips.bottom - 1), reason: 'the levels row is under the first');
      });
    }

    testWidgets('a worn frame keeps its top whole: the frame box starts above the sheet and is clipped, not squeezed', (tester) async {
      await tester.runAsync(() => _cacheFrames([_ware(1040, _frameUrl, 'png')]));
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(_newBody(_user())));
      final frame = tester.getRect(_frameImage(_frameUrl));
      final sheet = tester.getRect(find.byType(NewProfileBody));

      expect(frame.top, lessThan(sheet.top), reason: 'the ornament starts above the sheet');
      expect(frame.height, greaterThan(sheet.height), reason: 'the frame keeps its own size and the sheet clips it');
    });

    for (final entry in {'new card': (_newBody, NewProfileBody, 70.0), 'classic card': (_oldBody, ProfileBody, 150.0)}.entries) {
      testWidgets('${entry.key}: the frame box starts the frame ${entry.value.$3.toInt()} above the sheet, is as tall as the reference, and the clip ends at the sheet bottom', (tester) async {
        await tester.runAsync(() => _cacheFrames([_ware(1040, _frameUrl, 'png')]));
        tester.view.physicalSize = const Size(375, 812);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_host(entry.value.$1(_user())));
        final frame = _frameImage(_frameUrl);
        final sheet = tester.getRect(find.byType(entry.value.$2));
        final clip = tester.getRect(find.ancestor(of: frame, matching: find.byType(ClipRect)).first);
        final box = tester.getRect(find.ancestor(of: frame, matching: find.byType(OverflowBox)).first);
        final image = tester.getRect(frame);
        final top = entry.value.$3;

        expect(find.ancestor(of: frame, matching: find.byType(ClipRect)), findsWidgets, reason: 'what is below the sheet is clipped');
        expect(clip.top, closeTo(sheet.top - top, 0.5), reason: 'the clip opens above the sheet by the ornament height');
        expect(clip.bottom, closeTo(sheet.bottom, 0.5), reason: 'and ends exactly at the sheet bottom');
        expect(box.top, closeTo(clip.top, 0.5));
        expect(image.top, closeTo(clip.top, 0.5), reason: 'the frame starts at the very top of its box (the ornament whole)');
        expect(image.height, closeTo(812 * 0.75 + top, 0.5), reason: 'the frame keeps its reference size, never squeezed to the sheet');
        expect(image.bottom, greaterThan(sheet.bottom), reason: 'the part below the sheet is there, and is cut by the clip');
      });
    }

    testWidgets('small screen and right-to-left: the sheet draws without overflowing', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final overflows = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) overflows.add(d.exceptionAsString().split('\n').first);
      };
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: _newBody(withAgency()))),
          ),
        ),
      ));
      await tester.pump();
      FlutterError.onError = previous;

      expect(overflows, isEmpty);
    });
  });
}