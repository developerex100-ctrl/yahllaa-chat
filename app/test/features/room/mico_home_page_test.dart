import 'package:general/src/features/event_weekly_cp/data/weekly_cp_top3.dart';
import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart' show Right;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:easy_localization/easy_localization.dart' show StringTranslateExtension;
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/ui/theme_header.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/broadcast_feed.dart';
import 'package:general/src/core/constants/enums.dart' show RequestState;
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, ColorManager, ResultFuture, ThemeChoice;
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/events/events_module.dart';
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/live/live_module.dart' show liveHomeTab;
import 'package:general/src/features/live/live_strings.dart';
import 'package:general/src/features/room/presentation/home_rooms/rooms_home_tabs.dart' show roomsHomeTab;
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/countries_bloc.dart';
import 'package:general/src/features/ranking/domain/use_cases/fetch_top_user_image_rank_uc.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/room_params.dart' show RoomsParameterUC, TypeGetRooms;
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/home_looks/header_looks.dart';
import 'package:general/src/features/room/home_looks/mico/mico_trending_body.dart' show MicoTrendingBody;
import 'package:general/src/features/room/home_looks/home_looks.dart';
import 'package:general/src/features/room/home_looks/mico/mico_backdrop.dart';
import 'package:general/src/core/base/loop_clock.dart';
import 'package:general/src/features/room/home_looks/mico/mico_band.dart';
import 'package:general/src/features/room/home_looks/mico/mico_palette.dart';
import 'package:general/src/features/room/home_looks/mico/mico_grid.dart';
import 'package:general/src/features/room/home_looks/mico/mico_header_bar.dart';
import 'package:general/src/features/room/home_looks/mico/mico_home_page.dart';
import 'package:general/src/features/room/home_looks/mico/mico_audio_page.dart';
import 'package:general/src/features/room/home_looks/mico/mico_new_rooms_body.dart';
import 'package:general/src/features/room/home_looks/home_looks_names.dart';
import 'package:general/src/features/room/home_looks/mico/mico_related_body.dart';
import 'package:general/src/features/room/home_looks/mico/mico_room_row.dart';
import 'package:general/src/features/room/home_looks/mico/mico_top_banner.dart';
import 'package:general/src/features/room/home_looks/mico/mico_trending_body.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_page.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_tabs.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_home_page.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_rank_cards.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_home_page.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/room_card_looks.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

import 'package:general/src/features/room/home_looks/nuo/nuo_animated_frame.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'home_tabs_registration.dart';

// The mico home against its original in the tego tree (its mico home page / backdrop / grid / top banner): the band is one gradient ACROSS the
// top (stops 0, .34, .68, 1, ending in the page colour) 260 high with a 60 high fade into the page, the scaffold paints nothing over it, the grid is
// two columns with 10 on each side and 8 between them, the banner sits under the strip in the Most Watched tab, and the first two tabs are called
// Following and Most Watched (Trend in English). Geometry and order only: every colour is a panel role and is compared with the role.
class _Never implements FetchMyRoomDataUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverRank implements FetchTopUserImageRankUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverCarousel implements GetCarouselUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverCountries implements FetchCountriesUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverMyData implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverUserData implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverRepo implements RoomsListRepository {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _NeverDio implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

bool _noRooms = false;

final List<RoomModel> _rooms = [
  for (var i = 1; i <= 6; i++) RoomModel(id: i, roomId: 'r-$i', name: 'Room $i', visitorsCount: i * 7, cover: '', streamType: 'audio', ownerName: 'Host $i', ownerImage: ''),
];

/// The new rooms (the server's last-week list): other ids and names than the popular rooms, so a tab that draws the wrong list is seen.
final List<RoomModel> _newRooms = [
  for (var i = 1; i <= 6; i++) RoomModel(id: 100 + i, roomId: 'n-$i', name: 'Fresh $i', visitorsCount: i, cover: '', streamType: 'audio', ownerName: 'New host $i', ownerImage: ''),
];

/// The list types the home asked the server for, in order.
final List<TypeGetRooms> _asked = [];

class _Couples implements WeeklyCpTop3Port {
  @override
  ResultFuture<List<WeeklyCpTopCouple>> fetch() async => Right([
        for (var i = 1; i <= 2; i++)
          WeeklyCpTopCouple(rank: i, cpId: i, total: 10 - i, userOne: WeeklyCpPerson(id: i, name: 'a$i', avatar: 'a$i'), userTwo: WeeklyCpPerson(id: i + 10, name: 'b$i', avatar: 'b$i')),
      ]);
}

class _Rooms implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) {
    final first = i.positionalArguments.isEmpty ? null : i.positionalArguments.first;
    if (first is RoomsParameterUC && first.type != null) _asked.add(first.type!);
    return Future.value(
        Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(
          BaseResponse<List<RoomModel>>(success: true, message: '', data: _noRooms ? <RoomModel>[] : (first is RoomsParameterUC && first.type == TypeGetRooms.lastCreate ? _newRooms : _rooms), paginates: const PaginatesModel(currentPage: 1, lastPage: 1)),
        ),
      );
  }
}

/// The podium frames are looping clips, so the page never goes quiet: pump a fixed span instead of waiting for it to settle.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  VisibilityDetectorController.instance.updateInterval = Duration.zero;
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    // No flag place here: Places are cleared around every test, so a registration in setUpAll only lived in the first test the process ran.
    tmp = await Directory.systemTemp.createTemp('appgo_mico_home');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  // the loop clock is held, so a settle does not wait for a band that never stops and a picture is the same on every run
  setUp(() {
    _asked.clear();
    LoopClock.freeze(0.3);
  });

  tearDown(() async {
    LoopClock.freeze(null);
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
    homeTabs.clear();
    Places.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = false;
    await GetIt.instance.reset();
  });

  group('the backdrop', () {
    Future<void> pumpBackdrop(WidgetTester tester, {TextDirection dir = TextDirection.ltr}) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Directionality(textDirection: dir, child: const MicoBackdrop(child: SizedBox.expand()))),
      ));
      await tester.pump();
    }

    testWidgets('the backdrop is the app\'s ThemeHeader, 0.45 of the width high (the real MICO Live: 185 dp on 411), on a page of the page role', (tester) async {
      await pumpBackdrop(tester);
      expect(find.byType(ThemeHeader), findsOneWidget);
      expect(tester.getRect(find.byType(ThemeHeader)), Rect.fromLTWH(0, 0, 390, (390 * ThemeHeader.heightOfWidth).roundToDouble()), reason: 'whole device pixels (dpr 1): the header rounds its height');
      expect(tester.widget<ColoredBox>(find.byKey(const ValueKey('mico_page'))).color, ColorManager.background);
    });

    testWidgets('a page with a taller header gives the header that height plus the fade, and the file whole down to it', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => const MaterialApp(home: MicoBackdrop(solidUntil: 120, child: SizedBox.expand())),
      ));
      await tester.pump();
      final header = tester.widget<ThemeHeader>(find.byType(ThemeHeader));
      expect(header.solidUntil, 120);
      expect(header.height, 120 + 390 * MicoBand.pageFadeInWidths);
    });

    testWidgets('the mico folder keeps no band of its own: the header is the ThemeHeader in both text directions, and nothing runs on a ticker of this folder', (tester) async {
      for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
        await pumpBackdrop(tester, dir: dir);
        expect(find.byType(ThemeHeader), findsOneWidget);
        expect(find.byKey(const ValueKey('mico_band')), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the mico.band place of the "me" page draws the same ThemeHeader at the height asked, melting into the page it is given', (tester) async {
      registerMicoBandPlace();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: PlaceView(micoBandPlace, args: const {'height': 200.0, 'page': Color(0xFF112233)}))),
      ));
      await tester.pump();
      final header = tester.widget<ThemeHeader>(find.byType(ThemeHeader));
      expect(header.height, 200);
      expect(header.fadeTo, const Color(0xFF112233));
    });
  });

  group('the grid', () {
    Future<void> pumpGrid(WidgetTester tester, TextDirection dir) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Directionality(
            textDirection: dir,
            child: Scaffold(
              body: GridView.builder(
                padding: MicoGrid.sidePadding,
                gridDelegate: MicoGrid.delegate,
                itemCount: 4,
                itemBuilder: (_, i) => SizedBox(key: ValueKey('tile_$i')),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
    }

    Rect tile(WidgetTester tester, int i) => tester.getRect(find.byKey(ValueKey('tile_$i')));

    testWidgets('two columns, 4 on each side and 4 between them, square', (tester) async {
      await pumpGrid(tester, TextDirection.ltr);
      const width = (390 - 2 * 4 - 4) / 2;
      expect(tile(tester, 0).left, closeTo(4, 0.01));
      expect(tile(tester, 0).width, closeTo(width, 0.01));
      expect(tile(tester, 1).left, closeTo(4 + width + 4, 0.01));
      expect(390 - tile(tester, 1).right, closeTo(4, 0.01));
      expect(tile(tester, 2).top - tile(tester, 0).bottom, closeTo(4, 0.01));
      expect(tile(tester, 0).width / tile(tester, 0).height, closeTo(1.0, 0.001));
      expect(tile(tester, 2).left, closeTo(4, 0.01));
    });

    testWidgets('rtl: the first tile is on the right', (tester) async {
      await pumpGrid(tester, TextDirection.rtl);
      expect(tile(tester, 0).left, greaterThan(tile(tester, 1).left));
      expect(390 - tile(tester, 0).right, closeTo(4, 0.01));
    });

    test('the cover decodes at the width of this tile: the card reads the same 4 and 4', () {
      expect(MicoGrid.side, 4);
      expect(MicoGrid.gap, 4);
      expect(File('lib/src/features/room/home_looks/mico/mico_room_card.dart').readAsStringSync().contains('(2 * MicoGrid.side + MicoGrid.gap).w'), isTrue);
    });

    test('the podium: the first three tiles wear the frame, no other', () {
      expect([for (var i = 0; i < 5; i++) MicoGrid.showsFrame(i)], [true, true, true, false, false]);
    });
  });

  group('the tab names', () {
    setUp(() {
      homeTabs.clear();
      registerAllHomeTabs();
      RoomConfig.audioRoomsEnabled = true;
    });

    test('the strip reads Follow / Trend then the registered tabs, with no Live and no Explore tab (owner decision 11-27)', () {
      final labels = MicoHomePage.tabLabels();
      expect(labels.take(2), ['Follow', 'Trend']);
      expect(labels, isNot(contains('Explore')));
      expect(labels, isNot(contains(LiveStrings.live)));
      expect(labels.length, const ThemedHomeLayout(hide: MicoHomePage.hide).count);
    });

    testWidgets('a header below a page that names its tabs shows those names; with no page above it, the shared names', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final controller = TabController(length: 4, vsync: tester);
      addTearDown(controller.dispose);
      Widget host(Widget child) => ScreenUtilInit(designSize: const Size(390, 844), builder: (_, __) => MaterialApp(home: Scaffold(body: SafeArea(child: child))));

      await tester.pumpWidget(host(HomeTabLabels(labels: const ['Aa', 'Bb', 'Cc', 'Dd'], child: MicoHeaderBar(controller: controller))));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0'))).data, 'Aa');
      expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_1'))).data, 'Bb');

      await tester.pumpWidget(host(MicoHeaderBar(controller: controller)));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0'))).data, ThemedHomePage.tabLabels[0]);
    });
  });

  group('the page', () {
    Future<void> pumpHome(WidgetTester tester, {TextDirection dir = TextDirection.ltr, bool withEvents = false, Map<String, String>? looks, bool live = false, bool liveMarker = false, bool liveSliver = false, ValueNotifier<BroadcastFeedState>? feed}) async {
      homeTabs.clear();
      registerAllHomeTabs();
      if (withEvents) {
        // the tab's name key is a server translation the test does not load: the entry is the real one with its name written out
        homeTabs.register(HomeTabEntry(id: eventsHomeTab.id, order: eventsHomeTab.order, feature: eventsHomeTab.feature, titleKey: 'Events', body: eventsHomeTab.body));
        AppFeatures.applyFromJson({for (final slug in const ['voice_rooms', 'discover', 'events']) slug: {'enabled': true}, 'live': {'enabled': false}});
      }
      if (liveMarker) {
        // the live tab as the live module registers it (its id, order, switch and label), its body a marker: the page is what is under test, not the streams' list
        homeTabs.clear();
        homeTabs.register(roomsHomeTab);
        homeTabs.register(HomeTabEntry(
          id: liveHomeTab.id,
          order: liveHomeTab.order,
          feature: liveHomeTab.feature,
          available: liveHomeTab.available,
          titleKey: liveHomeTab.titleKey,
          body: (context, args) => const Text('LIVE_TAB_BODY', key: ValueKey('live_tab_body')),
        ));
        homeFeatureRows();
      }
      lookRegistry.clear();
      registerRoomsHomeLooks();
      registerRoomCardLooks();
      registerRoomsHeaderLooks();
      registerThemePalettes();
      Look.apply(looks ?? {roomsHomePoint: roomsHomeMico, roomsCardPoint: roomsCardMico, roomsHeaderPoint: roomsHeaderMico});
      RoomConfig.audioRoomsEnabled = true;
      liveEnabled.value = live;
      // the live feature open: its slice place is there and says open, and what it draws is a marker the tests look for
      if (live) {
        Places.register('live.slice', PlaceEntry(id: 'live', feature: 'live', data: {
          'open': () => true,
          'builder': (BuildContext context, Map<String, Object?> args) => Text('LIVE_SLICE_${args['slice']}', key: const ValueKey('live_slice_marker')),
          if (liveSliver)
            'list': (Map<String, Object?> args) => <String, Object?>{
                  'state': feed ?? ValueNotifier<BroadcastFeedState>(BroadcastFeedState(items: [for (var i = 1; i <= 3; i++) <String, Object?>{'id': 900 + i, 'name': 'stream $i'}], request: RequestState.loaded)),
                  'refresh': () async {},
                  'loadMore': () async {},
                  'dispose': () {},
                },
        }));
      }
      ConstantsManager.defaultScreen = '';
      final di = GetIt.instance;
      di.registerSingleton<RoomsListRepository>(_NeverRepo());
      di.registerSingleton<HomeBloc>(HomeBloc(_Rooms()));
      di.registerSingleton<FetchMyRoomDataBloc>(FetchMyRoomDataBloc(fetchMyRoomDataUc: _Never()));
      di.registerSingleton<FetchTopUserImageBloc>(FetchTopUserImageBloc(_NeverRank()));
      di.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: _NeverCarousel()));
      di.registerSingleton<DioFactory>(_NeverDio());
      di.registerSingleton<CountriesBloc>(CountriesBloc(_NeverCountries()));
      di.registerSingleton<FetchUserDataBloc>(FetchUserDataBloc(_NeverMyData(), _NeverUserData()));
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) return;
        prev?.call(d);
      };
      addTearDown(() => FlutterError.onError = prev);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(fontFamily: 'AppFont'), home: Directionality(textDirection: dir, child: const RoomsHomeLooked())),
      ));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('the home look mico draws the mico page: the backdrop under a scaffold that paints nothing, the header strip in the header look', (tester) async {
      await pumpHome(tester);
      expect(find.byType(MicoHomePage), findsOneWidget);
      expect(find.byType(MicoBackdrop), findsOneWidget);
      expect(tester.widget<Scaffold>(find.descendant(of: find.byType(MicoBackdrop), matching: find.byType(Scaffold))).backgroundColor, ColorManager.transparent);
      expect(find.byType(MicoHeaderBar), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0'))).data, 'Follow');
      expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_1'))).data, 'Trend');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the Trend tab with live closed: no room card at all, the live empty state is what it says (owner decision 11-27)', (tester) async {
      await pumpHome(tester);
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('mico_room_1'), skipOffstage: false), findsNothing, reason: "the rooms are the Audio tab's, not the Trend tab's");
      expect(find.byType(MicoTrendingBody, skipOffstage: false), findsNothing);
      expect(find.text(LiveStrings.noLiveBroadcastsTitle.tr()), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the Trend tab with live open while the streams are still asked for: a spinner, not "no live broadcast"; the empty state only once the answer is empty', (tester) async {
      final feed = ValueNotifier<BroadcastFeedState>(const BroadcastFeedState(request: RequestState.loading));
      await pumpHome(tester, live: true, liveSliver: true, feed: feed);
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('mico_trend_live_loading'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('mico_trend_no_live'), skipOffstage: false), findsNothing);
      feed.value = const BroadcastFeedState(request: RequestState.empty);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('mico_trend_no_live'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('mico_trend_live_loading'), skipOffstage: false), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    for (final entry in {'idle': (RequestState.idle, true), 'error': (RequestState.error, false), 'offline': (RequestState.offline, false)}.entries) {
      testWidgets('the Trend tab with live open and no streams, request ${entry.key}: ${entry.value.$2 ? 'a spinner (nothing asked yet)' : 'the empty state, never a spinner that never ends'}', (tester) async {
        final feed = ValueNotifier<BroadcastFeedState>(BroadcastFeedState(request: entry.value.$1));
        await pumpHome(tester, live: true, liveSliver: true, feed: feed);
        await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const ValueKey('mico_trend_live_loading'), skipOffstage: false), entry.value.$2 ? findsOneWidget : findsNothing);
        expect(find.byKey(const ValueKey('mico_trend_no_live'), skipOffstage: false), entry.value.$2 ? findsNothing : findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('the Trend tab with live open: the streams are the tiles of the grid, and no audio room is drawn with them', (tester) async {
      await pumpHome(tester, live: true, liveSliver: true);
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('mico_room_1'), skipOffstage: false), findsNothing, reason: 'no room tiles');
      expect(find.byKey(const ValueKey('mico_live_901'), skipOffstage: false), findsOneWidget, reason: 'the streams are drawn');
      final live1 = tester.getRect(find.byKey(const ValueKey('mico_live_901'), skipOffstage: false));
      final live2 = tester.getRect(find.byKey(const ValueKey('mico_live_902'), skipOffstage: false));
      expect(live2.top, closeTo(live1.top, 0.5), reason: 'two columns');
      await tester.pumpWidget(const SizedBox());
    });

    /// The snapy home opens on its For You tab (the strip's second): the header's Global capsule (the countries page since the V-One header, 11-27) sits where that tab's label is
    /// in the 390 dp test screen, so the tab is not tapped, the page is checked to be on it.
    Future<void> openedOnForYou(WidgetTester tester) async {
      await _settle(tester);
      expect((tester.widget(find.byKey(const ValueKey('mico_tab_1'))) as Text).data, 'For You');
      expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_1'))).style!.fontSize, greaterThan(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0'))).style!.fontSize!), reason: 'the second tab is the active one (bigger than the others, whatever the header sizes are)');
    }

    void soldBanner(double height) => Places.register(
          'banners.strip',
          PlaceEntry(id: 'test', feature: 'voice_rooms', data: {
            'builder': (BuildContext context, Map<String, Object?> args) => SizedBox(height: height),
          }),
        );

    testWidgets('the snapy Trend tab: the banner comes once, after the second row of the grid (four rooms), and not at the top', (tester) async {
      soldBanner(90);
      await pumpHome(tester, looks: {roomsHomePoint: roomsHomeSnapy, roomsCardPoint: roomsCardSnapy, roomsHeaderPoint: roomsHeaderSnapy, themesPalettePoint: 'snapy'});
      expect(SnapyHomePage.roomsBeforeBanner, 4);
      await openedOnForYou(tester);
            await _settle(tester);
      expect(find.byKey(const ValueKey('snapy_banner'), skipOffstage: false), findsOneWidget, reason: 'one banner, not repeated');
      expect(find.byType(MicoTopBanner, skipOffstage: false), findsNothing, reason: 'nothing at the top of the list');
      Rect room(int i) => tester.getRect(find.byKey(ValueKey('mico_room_$i'), skipOffstage: false));
      final banner = tester.getRect(find.byKey(const ValueKey('snapy_banner'), skipOffstage: false));
      expect(banner.height, closeTo(90, 0.5));
      expect(room(3).top, greaterThan(room(1).top), reason: 'the second row');
      expect(banner.top, greaterThanOrEqualTo(room(3).bottom), reason: 'after the second row');
      expect(banner.top, lessThan(room(3).bottom + 20), reason: 'right after it, not later');
      expect(room(5).top, greaterThanOrEqualTo(banner.bottom), reason: 'the fifth room is under the banner');
      expect(room(1).left, closeTo(8, 0.5), reason: 'the snapy grid is 8 from the edge');
      await tester.pumpWidget(const SizedBox());
    });

    const nuoLooks = {roomsHomePoint: roomsHomeNuo, roomsHeaderPoint: roomsHeaderNuo, themesPalettePoint: 'nuo'};
    const snapyLooks = {roomsHomePoint: roomsHomeSnapy, roomsCardPoint: roomsCardSnapy, roomsHeaderPoint: roomsHeaderSnapy, themesPalettePoint: 'snapy'};

    for (final live in [true, false]) {
      final state = live ? 'open' : 'closed';
      testWidgets('the nuo Party tab with live $state: the rooms, and the live slice never in their place', (tester) async {
        await pumpHome(tester, looks: nuoLooks, live: live);
        await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
        await _settle(tester);
        expect(find.byKey(const ValueKey('nuo_place_1')), findsOneWidget, reason: 'the audio rooms are the Party tab (the first three side by side)');
        expect(find.byKey(const ValueKey('live_slice_marker')), findsNothing, reason: 'the live streams have a tab of their own, never this one');
        await tester.pumpWidget(const SizedBox());
      });
      if (!live) testWidgets('snapy at 390dp: from another tab (Explore), a tap on the "For You" word (mico_tab_1) opens For You', (tester) async {
      await pumpHome(tester, looks: snapyLooks, live: live);
      await tester.ensureVisible(find.byKey(const ValueKey('mico_tab_2')));
      await tester.tap(find.byKey(const ValueKey('mico_tab_2')));
      await _settle(tester);
      expect(tester.getSize(find.byKey(const ValueKey('mico_bar_2'))).width, greaterThan(0), reason: 'Explore is the open tab');
      final strip = tester.getRect(find.byType(MicoTabStrip));
      expect(strip.contains(tester.getCenter(find.byKey(const ValueKey('mico_tab_1')))), isTrue, reason: 'the word is inside the strip, where a finger can reach it');
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('mico_room_1')), findsOneWidget, reason: 'the rooms are on the page');
      expect(tester.getSize(find.byKey(const ValueKey('mico_bar_1'))).width, greaterThan(0), reason: 'the page is For You: its bar is the drawn one');
      expect(tester.getSize(find.byKey(const ValueKey('mico_bar_0'))).width, 0, reason: 'and Following is not');
      await tester.pumpWidget(const SizedBox());
    });


      testWidgets('the snapy For You tab with live $state: the rooms grid, and the live slice never in its place', (tester) async {
        await pumpHome(tester, looks: snapyLooks, live: live);
        await openedOnForYou(tester);
        expect(find.byKey(const ValueKey('mico_room_1')), findsOneWidget, reason: 'the audio rooms are the For You tab');
        expect(find.byKey(const ValueKey('live_slice_marker')), findsNothing, reason: 'the live streams have a tab of their own, never this one');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('the nuo Mine tab with live $state: the followed rooms, and the live slice never in their place', (tester) async {
        await pumpHome(tester, looks: nuoLooks, live: live);
        await tester.tap(find.byKey(const ValueKey('mico_tab_0')));
        await _settle(tester);
        expect(find.byType(MicoRelatedBody), findsOneWidget, reason: 'the followed rooms are the Mine tab');
        expect(find.byKey(const ValueKey('live_slice_marker')), findsNothing, reason: 'the live streams have a tab of their own, never this one');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('the snapy Following tab with live $state: the followed rooms, and the live slice never in their place', (tester) async {
        await pumpHome(tester, looks: snapyLooks, live: live);
        await _settle(tester);
        // "Global" shares the row of the tabs now (the owner reference): the test font's wide words push the first one under the strip's edge, so the finger scrolls it in first
        await tester.ensureVisible(find.byKey(const ValueKey('mico_tab_0')));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey('mico_tab_0')));
        await _settle(tester);
        expect(find.byType(MicoRelatedBody), findsOneWidget, reason: 'the followed rooms are the Following tab');
        expect(find.byKey(const ValueKey('live_slice_marker')), findsNothing, reason: 'the live streams have a tab of their own, never this one');
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('the mico home with live open has no Live tab (the streams are the Trend tab)', (tester) async {
      await pumpHome(tester, looks: {roomsHomePoint: roomsHomeMico, roomsCardPoint: roomsCardMico, roomsHeaderPoint: roomsHeaderMico}, live: true, liveMarker: true);
      expect(find.text(LiveStrings.live), findsNothing);
      expect(find.byKey(const ValueKey('live_tab_body'), skipOffstage: false), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    // The live tab is the live streams' place in every look (but the mico home's): present and drawing its body while the live feature is open, gone while it is closed.
    for (final entry in <String, Map<String, String>>{
      'nuo': nuoLooks,
      'snapy': snapyLooks,
    }.entries) {
      testWidgets('the ${entry.key} home with live open: ${entry.key == 'snapy' ? 'there is no Live tab (V-One: Following, Party, Explore; the streams are the bottom bar)' : 'the Live tab is there and draws the live body'}', (tester) async {
        await pumpHome(tester, looks: entry.value, live: true, liveMarker: true);
        if (entry.key == 'snapy') {
          expect(find.text(LiveStrings.live), findsNothing, reason: 'no Live word on the strip');
          expect(find.byKey(const ValueKey('live_tab_body')), findsNothing);
          expect(tester.widget<TabBarView>(find.byType(TabBarView)).controller!.length, 2, reason: 'Following and Party only here: this page registers no Explore tab, and Live is not one');
          await tester.pumpWidget(const SizedBox());
          return;
        }
        expect(find.text(LiveStrings.live), findsOneWidget, reason: 'the tab word');
        // the word can sit under another widget of the header at the test's width: the pages are moved to the tab the word names
        var at = -1;
        for (var i = 0; i < 8; i++) {
          final word = find.byKey(ValueKey('mico_tab_$i'));
          if (word.evaluate().isNotEmpty && tester.widget<Text>(word).data == LiveStrings.live) at = i;
        }
        expect(at, isNonNegative, reason: 'the header names the Live tab');
        tester.widget<TabBarView>(find.byType(TabBarView)).controller!.animateTo(at);
        await _settle(tester);
        expect(find.byKey(const ValueKey('live_tab_body')), findsOneWidget, reason: 'the live streams are the body of the Live tab');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('the ${entry.key} home with live closed: no Live tab and no live body', (tester) async {
        await pumpHome(tester, looks: entry.value, live: false, liveMarker: true);
        expect(find.text(LiveStrings.live), findsNothing);
        expect(find.byKey(const ValueKey('live_tab_body')), findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    }

    void rankingPlaces(List<Object?> opened, {Map<String, List<String>>? faces, bool couples = false}) {
      Places.register('ranking.open', PlaceEntry(id: 'screen', feature: 'ranking', data: {'call': (Map<String, Object?> args) async {
        opened.add(args['tab']);
        return <String, Object?>{'ok': true};
      }}));
      if (faces != null) {
        Places.register('ranking.top', PlaceEntry(id: 'top', feature: 'ranking', data: {'top': () async => faces}));
      }
      if (couples) {
        GetIt.I.registerSingleton<WeeklyCpTop3Port>(_Couples());
      }
    }

    testWidgets('the nuo Party tab: three squares side by side (wealth, CP, games), each opens its own ranking; the CP square is there but empty while the CP board is not installed', (tester) async {
      final opened = <Object?>[];
      rankingPlaces(opened);
      await pumpHome(tester, looks: {roomsHomePoint: roomsHomeNuo, roomsHeaderPoint: roomsHeaderNuo, themesPalettePoint: 'nuo'});
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await _settle(tester);

      expect(find.byKey(const ValueKey('nuo_card_cp')), findsOneWidget, reason: 'the three squares are the design: the CP one waits empty');
      expect(find.byKey(const ValueKey('nuo_card_cp_place_0')), findsNothing, reason: 'no couples, no faces');
      expect(find.byKey(const ValueKey('nuo_card_family')), findsNothing, reason: 'families are not a square any more');
      await tester.tap(find.byKey(const ValueKey('nuo_card_wealth')));
      await tester.tap(find.byKey(const ValueKey('nuo_card_games')));
      expect(opened, [1, 3], reason: 'wealth opens the wealth board, games the games board');
      final wealth = tester.getRect(find.byKey(const ValueKey('nuo_card_wealth')));
      final games = tester.getRect(find.byKey(const ValueKey('nuo_card_games')));
      expect(wealth.top, games.top, reason: 'one row');
      expect(wealth.width, closeTo(games.width, 0.5), reason: 'equal squares');
      expect(wealth.width / wealth.height, closeTo(291 / 285, 0.02), reason: 'the picture keeps its own ratio: it is not stretched');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('with the CP port there are three squares in one row, in the order wealth, CP, games', (tester) async {
      final opened = <Object?>[];
      rankingPlaces(opened, couples: true);
      await pumpHome(tester, looks: {roomsHomePoint: roomsHomeNuo, roomsHeaderPoint: roomsHeaderNuo, themesPalettePoint: 'nuo'});
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      final w = tester.getRect(find.byKey(const ValueKey('nuo_card_wealth')));
      final c = tester.getRect(find.byKey(const ValueKey('nuo_card_cp')));
      final g = tester.getRect(find.byKey(const ValueKey('nuo_card_games')));
      expect(w.top, c.top);
      expect(c.top, g.top);
      expect(w.left, lessThan(c.left));
      expect(c.left, lessThan(g.left));
      expect(find.byKey(const ValueKey('nuo_card_cp_place_0')), findsOneWidget, reason: 'the first couple stands on the first step');
      expect(find.byKey(const ValueKey('nuo_card_cp_place_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('nuo_card_cp_place_2')), findsNothing, reason: 'the port gave two couples');
      await tester.tap(find.byKey(const ValueKey('nuo_card_cp')));
      expect(opened, isEmpty, reason: 'the CP board has no screen to open from here');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a ranking that never answers does not hold the CP square: each square loads by itself', (tester) async {
      final opened = <Object?>[];
      rankingPlaces(opened, couples: true);
      Places.register('ranking.top', PlaceEntry(id: 'top', feature: 'ranking', data: {'top': () => Completer<Map<String, List<String>>>().future}));
      await pumpHome(tester, looks: {roomsHomePoint: roomsHomeNuo, roomsHeaderPoint: roomsHeaderNuo, themesPalettePoint: 'nuo'});
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('nuo_card_wealth')), findsOneWidget, reason: 'the wealth square stays, empty');
      expect(find.byKey(const ValueKey('nuo_card_wealth_place_0')), findsNothing);
      expect(find.byKey(const ValueKey('nuo_card_cp_place_0')), findsOneWidget, reason: 'the couples still arrived');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the nuo Party tab: the chips and the rooms (first three side by side in frames, the others as rows)', (tester) async {
      final opened = <Object?>[];
      rankingPlaces(opened);
      await pumpHome(tester, looks: {roomsHomePoint: roomsHomeNuo, roomsHeaderPoint: roomsHeaderNuo, themesPalettePoint: 'nuo'});
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await _settle(tester);

      // the first three rooms: one row of three cards side by side, number 1 first, each in its frame; the others are rows under them
      final p1 = tester.getRect(find.byKey(const ValueKey('nuo_place_1')));
      final p2 = tester.getRect(find.byKey(const ValueKey('nuo_place_2')));
      final p3 = tester.getRect(find.byKey(const ValueKey('nuo_place_3')));
      expect(p1.top, p2.top, reason: 'side by side: the same row');
      expect(p2.top, p3.top, reason: 'side by side: the same row');
      expect(p1.left, lessThan(p2.left), reason: 'the first at the start');
      expect(p2.left, lessThan(p3.left));
      expect(find.byKey(const ValueKey('nuo_room_1')), findsNothing, reason: 'the first three are not rows too');
      expect(find.byKey(const ValueKey('nuo_room_4')), findsOneWidget, reason: 'the rooms after them are rows');
      expect(find.byKey(const ValueKey('nuo_place_viewers_1')), findsOneWidget, reason: 'the people in the room');
      expect(find.byKey(const ValueKey('nuo_place_name_1')), findsOneWidget, reason: 'the name under the card');
      final popularFirst = p1.top;
      String frame(int rank) => tester.widget<NuoAnimatedFrame>(find.byKey(ValueKey('nuo_place_frame_$rank'))).still;
      expect(frame(1), endsWith('naddy_frame_1.webp'), reason: 'gold for the first');
      expect(frame(2), endsWith('naddy_frame_2.webp'), reason: 'blue for the second');
      expect(frame(3), endsWith('naddy_frame_3.webp'), reason: 'bronze for the third');
      String clip(int rank) => tester.widget<NuoAnimatedFrame>(find.byKey(ValueKey('nuo_place_frame_$rank'))).svga;
      for (final rank in [1, 2, 3]) {
        expect(clip(rank), endsWith('/naddy_top$rank.svga'), reason: 'place $rank draws its own clip');
      }
      expect(find.byKey(const ValueKey('nuo_place_frame_4')), findsNothing);
      expect(tester.getRect(find.byKey(const ValueKey('nuo_chip_popular'))).bottom, lessThanOrEqualTo(popularFirst), reason: 'the chips are above the rooms');

      expect(_asked, isNot(contains(TypeGetRooms.lastCreate)), reason: 'the new rooms are not asked for until the chip is chosen');
      await tester.tap(find.byKey(const ValueKey('nuo_chip_fresh')));
      await _settle(tester);
      expect(_asked, contains(TypeGetRooms.lastCreate), reason: 'new rooms: the server list of the last week, not a re-sort of the popular rooms');
      expect(find.text('New rooms'), findsOneWidget, reason: 'the chip says New rooms');
      expect(find.byKey(const ValueKey('nuo_place_1')), findsOneWidget, reason: 'the rooms of that list are drawn');
      expect(find.descendant(of: find.byKey(const ValueKey('nuo_room_podium')), matching: find.text('Fresh 1')), findsOneWidget, reason: 'the podium draws the new rooms (lastCreate), not the popular ones');
      expect(find.text('Room 1'), findsNothing, reason: 'no popular room on the new-rooms tab');
      expect(find.byKey(const ValueKey('nuo_room_104')), findsOneWidget, reason: 'the rows after the podium are the new rooms too');
      expect(find.byKey(const ValueKey('nuo_room_4')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('nuo_chip_popular')));
      await _settle(tester);
      expect(find.text('Room 1'), findsWidgets, reason: 'back to the popular rooms');
      expect(find.text('Fresh 1'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a square wears the first three of its ranking on the steps: the first raised in the middle', (tester) async {
      final opened = <Object?>[];
      rankingPlaces(opened, faces: {'wealth': ['1', '2', '3', '4'], 'games': ['5']});
      await pumpHome(tester, looks: {roomsHomePoint: roomsHomeNuo, roomsHeaderPoint: roomsHeaderNuo, themesPalettePoint: 'nuo'});
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const ValueKey('nuo_card_wealth_place_3')), findsNothing, reason: 'three only');
      final first = tester.getRect(find.byKey(const ValueKey('nuo_card_wealth_place_0')));
      final second = tester.getRect(find.byKey(const ValueKey('nuo_card_wealth_place_1')));
      final third = tester.getRect(find.byKey(const ValueKey('nuo_card_wealth_place_2')));
      expect(first.center.dx, greaterThan(second.center.dx));
      expect(first.center.dx, lessThan(third.center.dx), reason: 'the second on the start side, the first in the middle, the third on the end side');
      expect(first.bottom, lessThan(second.bottom), reason: 'the first is raised');
      expect(first.width, greaterThan(second.width));
      final card = tester.getRect(find.byKey(const ValueKey('nuo_card_wealth')));
      expect(card.contains(third.bottomRight), isTrue, reason: 'the podium is on the square');
      expect(find.byKey(const ValueKey('nuo_card_games_place_0')), findsOneWidget, reason: 'games has one face so far');
      expect(find.byKey(const ValueKey('nuo_card_games_place_1')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the squares are drawn without the ranking place, empty and not opening anything', (tester) async {
      await pumpHome(tester, looks: {roomsHomePoint: roomsHomeNuo, roomsHeaderPoint: roomsHeaderNuo, themesPalettePoint: 'nuo'});
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('nuo_card_wealth')), findsOneWidget);
      expect(find.byKey(const ValueKey('nuo_card_games')), findsOneWidget);
      expect(find.byKey(const ValueKey('nuo_card_cp')), findsOneWidget);
      expect(find.byKey(const ValueKey('nuo_card_wealth_place_0')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the nuo Party tab with no rankings at all draws three empty squares and keeps its chips', (tester) async {
      await pumpHome(tester, looks: {roomsHomePoint: roomsHomeNuo, roomsHeaderPoint: roomsHeaderNuo, themesPalettePoint: 'nuo'});
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('nuo_card_cp')), findsOneWidget);
      expect(find.byKey(const ValueKey('nuo_card_cp_place_0')), findsNothing, reason: 'no faces without data');
      expect(find.byKey(const ValueKey('nuo_chip_fresh')), findsOneWidget, reason: 'the chips stay');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the Audio page has Follow / Trend / New where its title was, no title, and Trend is the tab that opens', (tester) async {
      await pumpHome(tester);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => const MaterialApp(home: MicoAudioPage()),
      ));
      await _settle(tester);

      expect(find.byType(MicoTabStrip), findsOneWidget, reason: 'the tab strip is on the page');
      expect(find.byKey(const ValueKey('mico_audio_title')), findsNothing, reason: 'the strip took the title place');
      for (final word in [HomeLooksStrings.micoFollow, HomeLooksStrings.trend, HomeLooksStrings.nuoNew]) {
        expect(find.text(word), findsOneWidget, reason: 'the tab word $word');
      }
      expect(find.byKey(const ValueKey('mico_room_1')), findsOneWidget, reason: 'Trend (the popular rooms) is the tab that opens');
      await tester.tap(find.text(HomeLooksStrings.nuoNew));
      await _settle(tester);
      expect(find.byType(MicoNewRoomsBody), findsOneWidget, reason: 'New is the third tab');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the mico voice list draws the mico voice rows when no look gives a row builder (the Nuo rows are of the Nuo look only)', (tester) async {
      await pumpHome(tester);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: MicoTrendingBody(bloc: GetIt.instance<HomeBloc>()))),
      ));
      await _settle(tester);
      expect(find.byType(MicoRoomRow), findsWidgets);
      expect(find.byKey(const ValueKey('nuo_row')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the mico Trend tab is the live streams only (owner 11-27): no room tile, no banner of the rooms, no snapy banner', (tester) async {
      soldBanner(100);
      await pumpHome(tester);
      await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('snapy_banner'), skipOffstage: false), findsNothing);
      expect(find.byKey(const ValueKey('mico_top_banner'), skipOffstage: false), findsNothing, reason: 'the rooms banner belongs to the Audio page now');
      expect(find.byKey(const ValueKey('mico_room_1'), skipOffstage: false), findsNothing, reason: 'no room tile on the Trend tab');
      await tester.pumpWidget(const SizedBox());
    });

  });

  group('the banner and the gap under it', () {
    Future<Size> pumpBanner(WidgetTester tester, {required double? stripHeight}) async {
      Places.register(
        'banners.strip',
        PlaceEntry(id: 'test', feature: 'voice_rooms', data: {
          'builder': (BuildContext context, Map<String, Object?> args) => stripHeight == null ? const SizedBox.shrink() : SizedBox(height: stripHeight),
        }),
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => const MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 390, child: MicoTopBanner())))),
      ));
      await tester.pump();
      return tester.getSize(find.byType(MicoTopBanner));
    }

    testWidgets('a banner that is sold: 4 on each side, and 14 of gap under it', (tester) async {
      final size = await pumpBanner(tester, stripHeight: 100);
      expect(size.height, 114);
      expect(tester.getRect(find.byKey(const ValueKey('mico_top_banner'))), const Rect.fromLTWH(4, 0, 382, 100));
    });

    testWidgets('the strip is asked for the design height (132, a fifth above the shared 110) on the rooms-list place', (tester) async {
      Map<String, Object?>? asked;
      Places.register(
        'banners.strip',
        PlaceEntry(id: 'test', feature: 'voice_rooms', data: {
          'builder': (BuildContext context, Map<String, Object?> args) {
            asked = args;
            return const SizedBox(height: 132);
          },
        }),
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => const MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 390, child: MicoTopBanner())))),
      ));
      await tester.pump();
      expect(asked!['place'], 'rooms_list');
      expect(asked!['height'], 132);
      expect(MicoTopBanner.height, 132);
    });

    testWidgets('no banner sold: no height at all, the gap goes with it', (tester) async {
      final size = await pumpBanner(tester, stripHeight: null);
      expect(size.height, 0);
    });
  });
}
