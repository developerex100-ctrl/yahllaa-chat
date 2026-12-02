import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart' show Either, Right;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/loop_clock.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/features/live/data/live_room_api.dart';
import 'package:general/src/features/live/engine/models/stream_model.dart';
import 'package:general/src/features/live/live_config.dart' show liveEnabled;
import 'package:general/src/features/live/api.dart' show LiveSlice;
import 'package:general/src/features/live/live_slice.dart' show liveSlicePlace, liveSliceEntry;
import 'package:general/src/core/index.dart' show di;
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/home_looks/mico/mico_country_page.dart';
import 'package:general/src/features/room/home_looks/mico/mico_explore_body.dart';
import 'package:general/src/features/room/home_looks/mico/mico_home_page.dart';
import 'package:general/src/features/room/home_looks/mico/mico_lives_body.dart';
import 'package:general/src/features/room/home_looks/mico/mico_related_body.dart';
import 'package:general/src/features/room/home_looks/mico/mico_trending_body.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/home_looks/mico/mico_palette.dart';
import 'package:general/src/features/room/room_params.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

// The mico Explore tab and the page of a country: the tiles come from the country place and are drawn in the design's geometry, a tap opens the
// country's page whose rooms are asked for with that country's id (the server filters), and the three states of the page (loading, rooms, none).

final List<Map<String, Object?>> _countries = [
  {'id': 101, 'name': 'مصر', 'nameEn': 'Egypt', 'iso': 'EG', 'photo': ''},
  {'id': 102, 'name': 'السعودية', 'nameEn': 'Saudi Arabia', 'iso': 'SA', 'photo': ''},
  {'id': 103, 'name': 'الإمارات العربية المتحدة', 'nameEn': 'United Arab Emirates', 'iso': 'AE', 'photo': ''},
  {'id': 104, 'name': 'الهند', 'nameEn': 'India', 'iso': 'IN', 'photo': ''},
];

class _Rooms implements FetchRoomsUC {
  _Rooms(this.rooms);

  final List<RoomModel> rooms;
  final List<RoomsParameterUC> asked = [];

  @override
  dynamic noSuchMethod(Invocation i) {
    asked.add(i.positionalArguments.first as RoomsParameterUC);
    return Future.value(
      Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(
        BaseResponse<List<RoomModel>>(success: true, message: '', data: rooms, paginates: const PaginatesModel(currentPage: 1, lastPage: 1)),
      ),
    );
  }
}

class _LiveApi extends Fake implements LiveRoomApi {
  final calls = <String>[];

  @override
  ResultFuture<BaseResponse<List<StreamModel>>> slice(LiveSlice slice, {int page = 1, int? countryId, int perPage = 30}) async {
    calls.add('${slice.name}:$page:$countryId');
    return Right(BaseResponse<List<StreamModel>>(success: true, message: '', data: [StreamModel.item({'stream_id': 7, 'owner_id': 1, 'title': 'Live one', 'viewers_total': 4})]));
  }
}

class _Slow implements FetchRoomsUC {
  final Completer<Either<NetworkExceptions, BaseResponse<List<RoomModel>>>> done = Completer<Either<NetworkExceptions, BaseResponse<List<RoomModel>>>>();

  @override
  dynamic noSuchMethod(Invocation i) => done.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late ValueNotifier<List<Map<String, Object?>>> items;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_mico_explore');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    LoopClock.freeze(0.3);
    items = ValueNotifier<List<Map<String, Object?>>>(_countries);
    Places.register(liveSlicePlace, liveSliceEntry());
    Places.register(
      'country.picker',
      PlaceEntry(id: 'test', feature: 'profile', data: {
        'items': items,
        'call': (Map<String, Object?> args) async => const <String, Object?>{'ok': true},
      }),
    );
    Places.register(
      'user.flag',
      PlaceEntry(id: 'test', feature: 'profile', data: {
        'builder': (BuildContext context, Map<String, Object?> args) => SizedBox(key: ValueKey('flag_${args['iso']}'), width: args['width'] as double?, height: args['height'] as double?),
      }),
    );
  });

  tearDown(() async {
    LoopClock.freeze(null);
    Places.clear();
    await GetIt.instance.reset();
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 780),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    ));
    await tester.pump();
  }

  testWidgets('the tiles: three columns, 12 at the sides and 8 between, 72 high, the flag over the name', (tester) async {
    await pump(tester, const MicoExploreBody());
    final first = tester.getRect(find.byKey(const ValueKey('mico_country_101')));
    final second = tester.getRect(find.byKey(const ValueKey('mico_country_102')));
    final third = tester.getRect(find.byKey(const ValueKey('mico_country_103')));
    final fourth = tester.getRect(find.byKey(const ValueKey('mico_country_104')));
    expect(first.left, closeTo(12, 0.5));
    expect(first.height, closeTo(72, 0.5));
    expect(first.width, closeTo((360 - 24 - 16) / 3, 0.5));
    expect(second.left - first.right, closeTo(8, 0.5));
    expect(third.right, closeTo(360 - 12, 0.5));
    expect(fourth.top - first.bottom, closeTo(8, 0.5));
    expect(fourth.left, closeTo(12, 0.5), reason: 'the fourth starts the second row');
    final flag = tester.getRect(find.byKey(const ValueKey('flag_EG')));
    final name = tester.getRect(find.descendant(of: find.byKey(const ValueKey('mico_country_101')), matching: find.byKey(const ValueKey('mico_country_name'))));
    expect(flag.width, closeTo(30, 0.5));
    expect(flag.height, closeTo(22, 0.5));
    expect(flag.top - first.top, closeTo(10 + 0.8, 0.5), reason: '10 under the 0.8 edge');
    expect(name.top, greaterThanOrEqualTo(flag.bottom + 5.5), reason: 'the name is under the flag');
  });

  testWidgets('a long name stays inside its tile (it shrinks, it does not spill)', (tester) async {
    await pump(tester, const MicoExploreBody());
    final tile = tester.getRect(find.byKey(const ValueKey('mico_country_103')));
    final name = tester.getRect(find.descendant(of: find.byKey(const ValueKey('mico_country_103')), matching: find.byKey(const ValueKey('mico_country_name'))));
    expect(name.left, greaterThanOrEqualTo(tile.left));
    expect(name.right, lessThanOrEqualTo(tile.right));
    expect(name.bottom, lessThanOrEqualTo(tile.bottom));
  });

  testWidgets('with no countries yet the tab shows 24 skeleton tiles, and after the patience a message with a retry', (tester) async {
    items.value = const [];
    await pump(tester, const MicoExploreBody());
    expect(find.byType(MicoCountryTile), findsNothing);
    expect(find.byKey(const ValueKey('mico_explore_empty')), findsNothing);
    await tester.pump(MicoExploreBody.patience + const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('mico_explore_empty')), findsOneWidget);
    items.value = _countries;
    await tester.pump();
    expect(find.byType(MicoCountryTile), findsWidgets, reason: 'the list arriving later fills the tab');
  });

  testWidgets('a tap opens the page of that country, and its rooms are asked for with its id', (tester) async {
    final rooms = [for (var i = 1; i <= 3; i++) RoomModel(id: i, roomId: 'r-$i', name: 'Room $i', visitorsCount: i, cover: '', streamType: 'audio', ownerName: 'Host $i', ownerImage: '')];
    final fetch = _Rooms(rooms);
    GetIt.instance.registerSingleton<FetchRoomsUC>(fetch);
    await pump(tester, const MicoExploreBody());
    await tester.tap(find.byKey(const ValueKey('mico_country_102')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.byType(MicoCountryPage), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('mico_country_title'))).data, 'Saudi Arabia');
    expect(fetch.asked.single.countryId, 102, reason: 'the server filters by country, the app does not');
    expect(fetch.asked.single.currentPage, 1);
    expect(find.byKey(const ValueKey('mico_country_room_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('mico_country_room_3')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('mico_country_back')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.byType(MicoCountryPage), findsNothing);
  });

  testWidgets('a country with no rooms says so; its header is drawn before the request answers', (tester) async {
    final slow = _Slow();
    GetIt.instance.registerSingleton<FetchRoomsUC>(slow);
    await pump(tester, MicoCountryPage(country: _countries.first));
    expect(find.byKey(const ValueKey('mico_country_title')), findsOneWidget, reason: 'the header comes from the tile');
    expect(find.byKey(const ValueKey('flag_EG')), findsOneWidget);
    expect(find.byKey(const ValueKey('mico_country_loading')), findsOneWidget);
    slow.done.complete(const Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(
      BaseResponse<List<RoomModel>>(success: true, message: '', data: <RoomModel>[], paginates: PaginatesModel(currentPage: 1, lastPage: 1)),
    ));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('mico_country_empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('mico_country_loading')), findsNothing);
  });

  testWidgets('with the live feature open the country page has a second row with two tabs, and the live tab asks for the country slice', (tester) async {
    GetIt.instance.registerSingleton<FetchRoomsUC>(_Rooms([]));
    final live = _LiveApi();
    di.registerSingleton<LiveRoomApi>(live);
    liveEnabled.value = true;
    addTearDown(() => liveEnabled.value = false);
    await pump(tester, MicoCountryPage(country: _countries[1]));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('mico_tab_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('mico_tab_1')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0'))).data, 'Voice rooms');
    expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_1'))).data, 'Live');
    await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(live.calls, ['country:1:102'], reason: 'the live feature filters by the country, the app does not');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('with the live feature closed the page is the rooms alone: no tab row', (tester) async {
    GetIt.instance.registerSingleton<FetchRoomsUC>(_Rooms([]));
    liveEnabled.value = false;
    await pump(tester, MicoCountryPage(country: _countries[1]));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('mico_tab_0')), findsNothing);
  });

  testWidgets('the Follow and Trend bodies are the live feature slices while it is open, and nothing (the audio fallback) while it is closed', (tester) async {
    di.registerSingleton<LiveRoomApi>(_LiveApi());
    liveEnabled.value = false;
    expect(MicoLivesBody.slice('follow'), isNull);
    expect(MicoLivesBody.slice('trend'), isNull);
    liveEnabled.value = true;
    addTearDown(() => liveEnabled.value = false);
    expect(MicoLivesBody.slice('follow'), isNotNull);
    expect(MicoLivesBody.slice('trend'), isNotNull);
    // the two pages do not mix (owner decision 11-27): the home's Follow is the streams of the followed, the Audio page's Follow is the followed rooms
    final bloc = HomeBloc(_Rooms([]));
    addTearDown(bloc.close);
    expect(MicoHomePage.buildFollow(bloc), isNot(isA<MicoRelatedBody>()), reason: 'live open: the home Follow is the live slice, no rooms');
    expect(MicoHomePage.buildFollow(bloc), isNot(isA<MicoTrendingBody>()));
  });

  testWidgets('with live closed neither Follow nor Trend of the home carries a room (the live empty state)', (tester) async {
    liveEnabled.value = false;
    final bloc = HomeBloc(_Rooms([]));
    addTearDown(bloc.close);
    expect(MicoHomePage.buildFollow(bloc), isNot(isA<MicoRelatedBody>()), reason: "the followed rooms are the Audio page's Follow tab, not the home's");
    expect(MicoHomePage.buildTrend(bloc), isNot(isA<MicoTrendingBody>()), reason: "the rooms are the Audio tab's, not the Trend tab's");
  });

  test('the mark is the mico purple on a light surface and its light form on a dark one', () {
    expect(MicoPalette.markOn(const Color(0xFFFFFFFF)), MicoPalette.mark);
    expect(MicoPalette.markOn(const Color(0xFF161D2E)), MicoPalette.markOnDark);
  });
}
