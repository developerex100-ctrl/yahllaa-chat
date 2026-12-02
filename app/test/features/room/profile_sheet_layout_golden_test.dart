// The small profile sheet, full (couple card and medals) and with little to show, with and without a worn frame, left to right and right to left,
// on a normal and a small screen: the sheet is as tall as its data, the ID is under the name, the frame's top stays whole.
import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart' show Right;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/catalog_lookup.dart';
import 'package:general/src/components/utd_stream/user_in_room_model.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/widgets/identity/identity_slots.dart';
import 'package:general/src/features/badges/bloc/get_user_badges_bloc.dart';
import 'package:general/src/features/badges/data/user_badges_model.dart';
import 'package:general/src/features/badges/domain/badges_use_cases.dart';
import 'package:general/src/features/mall/look_caches.dart';
import 'package:general/src/features/mall/look_catalogs.dart';
import 'package:general/src/features/room/data/model/extra_profile_data_model.dart';
import 'package:general/src/features/room/domain/use_case/extra_profile_data_uc.dart';
import 'package:general/src/features/room/presentation/component/profile/bloc/extra_data_profile_bloc.dart';
import 'package:general/src/features/room/presentation/component/profile/new_profile_body.dart';
import 'package:general/src/features/room/presentation/component/profile/profile_body.dart';
import 'package:general/src/features/room/presentation/component/profile/profile_frame_catalog.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:hive/hive.dart';

import '../../support/golden_fonts.dart';

class _Full implements ExtraProfileDataUc {
  @override
  ResultFuture<BaseResponse<ExtraProfileDataModel>> call(String params) async => const Right(
        BaseResponse(success: true, message: '', data: ExtraProfileDataModel(achievementImages: ['m1', 'm2', 'm3'], cp: {'x': 1})),
      );
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Few implements ExtraProfileDataUc {
  @override
  ResultFuture<BaseResponse<ExtraProfileDataModel>> call(String params) async =>
      const Right(BaseResponse(success: true, message: '', data: ExtraProfileDataModel()));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Badges implements UserBadgeUc {
  @override
  ResultFuture<BaseResponse<UserBadgesModel>> call(int params) => Completer<Either<NetworkExceptions, BaseResponse<UserBadgesModel>>>().future;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _FullBloc extends FetchExtraDataBloc {
  _FullBloc() : super(_Full());
}

class _FewBloc extends FetchExtraDataBloc {
  _FewBloc() : super(_Few());
}

class _BadgesBloc extends GetUserBadgesBloc {
  _BadgesBloc() : super(userBadgeUc: _Badges());
}

const _frameUrl = 'https://c/frames/1040.png';

UserInRoomModel _user({required bool frame, bool agency = false}) => UserInRoomModel(
      id: 7,
      name: 'Ahmed Samir',
      image: '',
      uid: '9000101',
      publicId: '222',
      profileFrameId: frame ? '1040' : '0',
      gender: 2,
      age: 27,
      countryIso: 'EG',
      senderLevel: 14,
      myAgency: agency ? const {'id': 5, 'name': 'Falcon', 'image': ''} : null,
    );

void _fill() {
  Places.register(
    'user.flag',
    PlaceEntry(id: 'test_flag', data: {
      'builder': (BuildContext c, Map<String, Object?> a) => Container(width: a['width'] as double, height: a['height'] as double, color: const Color(0xFFCE1126)),
    }),
  );
  identityStrip.register(IdentityStripEntry(
    id: 'medals',
    order: 10,
    builder: (context, subject) {
      final items = subject.extras.raw('achievement_images');
      return items is List && items.isNotEmpty ? [for (final _ in items) Container(width: 32, height: 32, decoration: const BoxDecoration(color: Color(0xFFE0A100), shape: BoxShape.circle))] : null;
    },
  ));
  identityCards.register(IdentityCardEntry(
    id: 'cp',
    order: 10,
    builder: (context, subject, size) => subject.extras.object('cp') == null
        ? null
        : Container(height: size.height, margin: const EdgeInsets.only(top: 16, left: 16, right: 16), decoration: BoxDecoration(color: const Color(0xFF8B5CF6), borderRadius: BorderRadius.circular(16))),
  ));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadGoldenFonts();
    Hive.init(Directory.systemTemp.createTempSync('psl').path);
  });

  Future<void> shot(WidgetTester tester, String name, {required bool full, required bool frame, required Size screen, TextDirection dir = TextDirection.ltr, bool classic = false}) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    _fill();
    EndPoints.setStorageBaseUrl('https://c/');
    LookCatalogs.register();
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerFactory<FetchExtraDataBloc>(() => full ? _FullBloc() : _FewBloc());
    di.registerFactory<GetUserBadgesBloc>(() => _BadgesBloc());
    await tester.runAsync(() => HiveManager().saveData(LookCaches.framesBox, LookCaches.vipFramesKey, '[{"id":1040,"img2":"$_frameUrl","level":0,"image_type":"png","half_image_profile":false}]'));
    ProfileFrameCatalog.fetchFresh = () async => [CatalogItem(id: 1040, image: _frameUrl, imageType: 'png')];
    final overflows = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) overflows.add(d.exceptionAsString());
    };
    addTearDown(() => FlutterError.onError = previous);
    final key = GlobalKey();
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: goldenTheme(ThemeData(fontFamily: 'AppFont')),
        home: Directionality(
          textDirection: dir,
          child: Scaffold(
            backgroundColor: const Color(0xFF30343F),
            body: Align(
              alignment: Alignment.bottomCenter,
              child: RepaintBoundary(
                key: key,
                child: classic
                    ? ProfileBody(roomData: EnterRoomModel(), userData: _user(frame: frame, agency: full), isMyProfile: false, userId: '7')
                    : NewProfileBody(roomData: EnterRoomModel(), userData: _user(frame: frame, agency: full), isMyProfile: false, userId: '7'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    FlutterError.onError = previous;
    expect(overflows, isEmpty);
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/profile_sheet/$name.png'));
  }

  const normal = Size(375, 812);
  const small = Size(320, 568);
  testWidgets('full, no frame', (t) => shot(t, 'full_plain', full: true, frame: false, screen: normal));
  testWidgets('few, no frame', (t) => shot(t, 'few_plain', full: false, frame: false, screen: normal));
  testWidgets('full, frame', (t) => shot(t, 'full_frame', full: true, frame: true, screen: normal));
  testWidgets('few, frame', (t) => shot(t, 'few_frame', full: false, frame: true, screen: normal));
  testWidgets('few, no frame, right to left', (t) => shot(t, 'few_plain_rtl', full: false, frame: false, screen: normal, dir: TextDirection.rtl));
  testWidgets('full, frame, small screen', (t) => shot(t, 'full_frame_small', full: true, frame: true, screen: small));
  testWidgets('classic body, few, no frame', (t) => shot(t, 'classic_few_plain', full: false, frame: false, screen: normal, classic: true));
  testWidgets('classic body, full, frame', (t) => shot(t, 'classic_full_frame', full: true, frame: true, screen: normal, classic: true));
}
