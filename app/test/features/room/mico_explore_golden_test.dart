import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart' show Either, Right;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/loop_clock.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/features/live/api.dart' show LiveSlice;
import 'package:general/src/features/live/data/live_room_api.dart';
import 'package:general/src/features/live/engine/models/stream_model.dart';
import 'package:general/src/features/live/live_config.dart' show liveEnabled;
import 'package:general/src/features/live/live_slice.dart' show liveSlicePlace, liveSliceEntry;
import 'package:general/src/core/index.dart' show di;
import 'package:general/src/core/index.dart' show AppThemeMode, ColorManager, ThemeChoice;
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/home_looks/mico/mico_country_page.dart';
import 'package:general/src/features/room/home_looks/mico/mico_explore_body.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

// khaled's acceptance shots of the mico Explore tab and the country page, at 360, light and dark, left-to-right and right-to-left. The loop clock is held,
// so a picture is the same on every run. The flag is a plain stand-in box (the real one is a network picture).

final List<Map<String, Object?>> _countries = [
  for (final (i, n) in ['Egypt', 'Saudi Arabia', 'United Arab Emirates', 'India', 'Pakistan', 'Bangladesh', 'Philippines', 'Kuwait', 'Morocco'].indexed)
    {'id': 101 + i, 'name': n, 'nameEn': n, 'iso': 'XX', 'photo': ''},
];

class _Slow implements FetchRoomsUC {
  final Completer<Either<NetworkExceptions, BaseResponse<List<RoomModel>>>> done = Completer<Either<NetworkExceptions, BaseResponse<List<RoomModel>>>>();

  @override
  dynamic noSuchMethod(Invocation i) => done.future;
}

class _LiveApi extends Fake implements LiveRoomApi {
  _LiveApi(this.count);

  final int count;

  @override
  ResultFuture<BaseResponse<List<StreamModel>>> slice(LiveSlice slice, {int page = 1, int? countryId, int perPage = 30}) async => Right(BaseResponse<List<StreamModel>>(
        success: true,
        message: '',
        data: [for (var i = 1; i <= count; i++) StreamModel.item({'stream_id': i, 'owner_id': i, 'title': 'Live $i', 'owner_name': 'Host $i', 'viewers_total': i * 5})],
        paginates: const PaginatesModel(currentPage: 1, lastPage: 1),
      ));
}

class _Rooms implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => Future.value(
        Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(
          BaseResponse<List<RoomModel>>(
            success: true,
            message: '',
            data: [for (var n = 1; n <= 5; n++) RoomModel(id: n, roomId: 'r-$n', name: 'Room $n', visitorsCount: n * 11, cover: '', streamType: 'audio', ownerName: 'Host $n', ownerImage: '')],
            paginates: const PaginatesModel(currentPage: 1, lastPage: 1),
          ),
        ),
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    final font = FontLoader('AppFont')
      ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Bold.ttf'));
    await font.load();
    tmp = await Directory.systemTemp.createTemp('appgo_mico_explore_golden');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    LoopClock.freeze(0.3);
    Places.register(liveSlicePlace, liveSliceEntry());
    Places.register(
      'country.picker',
      PlaceEntry(id: 'test', feature: 'profile', data: {
        'items': ValueNotifier<List<Map<String, Object?>>>(_countries),
        'call': (Map<String, Object?> args) async => const <String, Object?>{'ok': true},
      }),
    );
    Places.register(
      'user.flag',
      PlaceEntry(id: 'test', feature: 'profile', data: {
        // like the real flag: a box of the asked size, with `padEnd` of air after it
        'builder': (BuildContext context, Map<String, Object?> args) => Padding(
              padding: EdgeInsetsDirectional.only(end: (args['padEnd'] as double?) ?? 0),
              child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xFF3B7DDD), borderRadius: BorderRadius.circular((args['radius'] as double?) ?? 3)),
                child: SizedBox(width: args['width'] as double?, height: args['height'] as double?),
              ),
            ),
      }),
    );
  });

  tearDown(() async {
    LoopClock.freeze(null);
    liveEnabled.value = false;
    AppThemeMode.setForTest(null);
    Places.clear();
    await GetIt.instance.reset();
  });

  Future<void> shoot(WidgetTester tester, Widget page, ThemeChoice look, TextDirection dir, String file, {double scale = 1.0, String? font, Future<void> Function(WidgetTester)? afterPump}) async {
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 780),
      builder: (_, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: font ?? 'AppFont'),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        // the page the way the home gives it: the page colour of the look under a scaffold that paints nothing
        home: Directionality(textDirection: dir, child: RepaintBoundary(key: key, child: ColoredBox(color: ColorManager.background, child: page))),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    if (afterPump != null) await afterPump(tester);
    await expectLater(find.byKey(key), matchesGoldenFile('goldens/$file.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  }

  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
      final tag = '${look.name}_${dir.name}';
      testWidgets('golden: the Explore tab, $tag', (tester) async {
        await shoot(tester, const Scaffold(backgroundColor: Colors.transparent, body: MicoExploreBody()), look, dir, 'mico_explore_$tag');
      });
    }
  }

  testWidgets('golden: the country page with its rooms, light', (tester) async {
    GetIt.instance.registerSingleton<FetchRoomsUC>(_Rooms());
    await shoot(tester, MicoCountryPage(country: _countries[2]), ThemeChoice.light, TextDirection.ltr, 'mico_country_rooms_light_ltr');
  });

  testWidgets('golden: the country page while its rooms load, dark, right to left', (tester) async {
    GetIt.instance.registerSingleton<FetchRoomsUC>(_Slow());
    await shoot(tester, MicoCountryPage(country: _countries[2]), ThemeChoice.dark, TextDirection.rtl, 'mico_country_loading_dark_rtl');
  });

  // the Arabic names khaled asked for (the two that broke the real MICO's shape), on a system font that carries Arabic: these shots are for review on this machine
  final arial = File('C:/Windows/Fonts/arial.ttf');
  final names = [
    for (final (i, n) in ['مصر', 'المملكة العربية السعودية', 'الإمارات العربية المتحدة', 'الهند', 'باكستان', 'بنغلاديش', 'الفلبين', 'الكويت', 'المغرب'].indexed)
      {'id': 201 + i, 'name': n, 'nameEn': '', 'iso': 'XX', 'photo': ''},
  ];

  Future<void> arabicFont() async {
    final loader = FontLoader('ArabicShot')..addFont(Future.value(ByteData.sublistView(arial.readAsBytesSync())));
    await loader.load();
  }

  testWidgets('golden: the Explore tab with Arabic names, light', (tester) async {
    await arabicFont();
    (Places.entries('country.picker').single.data['items'] as ValueNotifier<List<Map<String, Object?>>>).value = names;
    await shoot(tester, const Scaffold(backgroundColor: Colors.transparent, body: MicoExploreBody()), ThemeChoice.light, TextDirection.rtl, 'mico_explore_ar_light_rtl', font: 'ArabicShot');
  }, skip: !arial.existsSync());

  testWidgets('golden: the country page header with a long Arabic name, light', (tester) async {
    await arabicFont();
    GetIt.instance.registerSingleton<FetchRoomsUC>(_Rooms());
    await shoot(tester, MicoCountryPage(country: names[2]), ThemeChoice.light, TextDirection.rtl, 'mico_country_ar_light_rtl', font: 'ArabicShot');
  }, skip: !arial.existsSync());

  testWidgets('golden: the Explore tab at the font scale 1.3, light', (tester) async {
    await shoot(tester, const Scaffold(backgroundColor: Colors.transparent, body: MicoExploreBody()), ThemeChoice.light, TextDirection.ltr, 'mico_explore_scale13_light_ltr', scale: 1.3);
  });

  // the band at the two phases khaled measures the white ink on (sky, apricot): the country page header, light
  for (final (name, phase) in [('sky', 0.0), ('apricot', 2 / 3)]) {
    testWidgets('golden: the country page header on the band at $name, light', (tester) async {
      LoopClock.freeze(phase);
      GetIt.instance.registerSingleton<FetchRoomsUC>(_Rooms());
      await shoot(tester, MicoCountryPage(country: _countries[2]), ThemeChoice.light, TextDirection.ltr, 'mico_country_band_${name}_light_ltr');
    });
  }

  // the country page with the live feature open: the header is two rows (the voice rooms tab, the live tab)
  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('golden: the country page with its two tabs, rooms tab, ${look.name}', (tester) async {
      GetIt.instance.registerSingleton<FetchRoomsUC>(_Rooms());
      di.registerSingleton<LiveRoomApi>(_LiveApi(0));
      liveEnabled.value = true;
      await shoot(tester, MicoCountryPage(country: _countries[2]), look, TextDirection.ltr, 'mico_country_tabs_rooms_${look.name}_ltr');
    });

    testWidgets('golden: the country page with its two tabs, live tab, ${look.name}', (tester) async {
      GetIt.instance.registerSingleton<FetchRoomsUC>(_Rooms());
      di.registerSingleton<LiveRoomApi>(_LiveApi(4));
      liveEnabled.value = true;
      await tester.runAsync(() async {});
      await shoot(tester, MicoCountryPage(country: _countries[2]), look, TextDirection.ltr, 'mico_country_tabs_live_${look.name}_ltr', afterPump: (t) async {
        await t.tap(find.byKey(const ValueKey('mico_tab_1')));
        await t.pumpAndSettle(const Duration(milliseconds: 100));
      });
    });
  }

  testWidgets('golden: the country page with its live tab empty, light', (tester) async {
    GetIt.instance.registerSingleton<FetchRoomsUC>(_Rooms());
    di.registerSingleton<LiveRoomApi>(_LiveApi(0));
    liveEnabled.value = true;
    await shoot(tester, MicoCountryPage(country: _countries[2]), ThemeChoice.light, TextDirection.ltr, 'mico_country_tabs_live_empty_light_ltr', afterPump: (t) async {
      await t.tap(find.byKey(const ValueKey('mico_tab_1')));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
    });
  });
}
