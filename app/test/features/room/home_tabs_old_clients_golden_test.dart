// The OTHER tabs of the home page (Live, Discover and the follow tab) as each client that wears an old look draws them today, recorded
// BEFORE the home moves into the rooms feature as a look. Taken on the parent: the move must leave every picture as it is, byte for byte.
//
// One picture per client x tab x light/dark x left-to-right/right-to-left, on a 390 x 844 phone at text scale 1.0, after the tab was tapped:
//   * `live`: four fixed broadcasts (a fake answer of the live list; no covers, nothing fetched);
//   * `discover`: the discover tab with nothing loaded (its banners and games come from the server);
//   * `follow`: the follow tab ('Me' on the default and sticky homes, 'Related' on asri and zujaji) with the same fixed rooms as the home goldens.
// The font is a real one (Noto Sans from the assets), the colours are the panel fixture of test/support. Whatever the page throws while it
// draws (an overflow, an asset it cannot find) is written beside the picture and compared with it, so a move neither hides nor adds one.
import 'package:visibility_detector/visibility_detector.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/countries_bloc.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/live/data/live_room_api.dart';
import 'package:general/src/features/live/engine/models/stream_model.dart';
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/live/presentation/home/live_stream_list.dart';
import 'package:general/src/features/ranking/domain/use_cases/fetch_top_user_image_rank_uc.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/entities/room_parts_entity.dart';
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/room/home_looks/home_looks.dart';
import 'package:general/src/features/banners/presentation/carousel/carousel_style.dart';
import 'package:general/src/features/room/home_looks/header_looks.dart';
import 'package:general/src/features/room/room_card_looks.dart';
import 'package:general/src/features/room/room_visitors_looks.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/room/presentation/home_rooms/rooms_home_tabs.dart' show roomsHomeCard;
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

import 'home_tabs_registration.dart';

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

/// Four broadcasts on air now (no cover, no picture): the answer of the live list.
class _FakeLiveApi implements LiveRoomApi {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;

  @override
  ResultFuture<BaseResponse<List<StreamModel>>> streams({int page = 1}) async => Right<NetworkExceptions, BaseResponse<List<StreamModel>>>(
        BaseResponse<List<StreamModel>>(
          success: true,
          message: '',
          data: [
            for (var i = 1; i <= 4; i++)
              StreamModel(
                streamId: i,
                ownerId: 100 + i,
                ownerName: 'Host $i',
                title: 'Stream $i',
                cover: '',
                ownerImage: '',
                isLive: true,
                isBroadcasting: true,
                viewersTotal: i * 11,
              ),
          ],
          paginates: const PaginatesModel(currentPage: 1, lastPage: 1),
        ),
      );
}

const _country = CountryRoomEntity(id: 64, name: 'Egypt', flag: '', phoneCode: '20', lang: 'ar', iso: 'EG');

/// A fixed set of rooms (no cover, no pictures): the same card facts every golden of the card draws.
final List<RoomModel> _rooms = [
  for (var i = 1; i <= 6; i++)
    RoomModel(
      id: i,
      roomId: 'r-$i',
      name: 'Room $i',
      visitorsCount: i * 7,
      cover: '',
      roomDescription: i.isEven ? 'come and talk' : '',
      country: i % 3 == 0 ? null : _country,
      agency: i % 2 == 0 ? const AgencyEntity(id: 3, name: 'Falcon') : null,
      passwordStatus: i == 2,
      isPK: i == 3,
      badges: i == 4 ? const {'lucky_box'} : const {},
      streamType: i.isEven ? 'live' : 'audio',
      ownerName: 'Host $i',
      ownerImage: '',
      roomLevelImage: '',
    ),
];

/// Every list gets the same rooms, page one of one.
class _Rooms implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => Future.value(
        Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(
          BaseResponse<List<RoomModel>>(success: true, message: '', data: _rooms, paginates: const PaginatesModel(currentPage: 1, lastPage: 1)),
        ),
      );
}

/// The look each client's home is chosen through now (`voice_rooms.home`); none is the classic page.
const Map<String, String?> _pages = {
  'default': null,
  'naqi': roomsHomeStickyTabs,
  'asri': roomsHomeHeaderTabs,
  'zujaji': roomsHomeChipFilters,
};

/// The card each client's lists draw (`voice_rooms.card`); none is the classic card.
const Map<String, String?> _cardLooks = {'asri': roomsCardFlat, 'zujaji': roomsCardGlass};

/// The header each client's home draws (`voice_rooms.header`); none is the classic header.
const Map<String, String?> _headerLooks = {'asri': roomsHeaderBarGames, 'zujaji': roomsHeaderSlim};

/// The banners strip naqi wore (`banners_splash.carousel`, the compact one, as the template of that client picks it).
const Map<String, String?> _carouselLooks = {'naqi': 'compact'};

/// The visitors counter naqi wore (`voice_rooms.visitors`, the pill, as the template of that client picks it).
const Map<String, String?> _visitorsLooks = {'naqi': 'pill'};

/// What the tab is called on the strip of each client (the translation key is the text under test).
const Map<String, List<String>> _labels = {
  'live': ['Live'],
  'discover': ['Discover'],
  'follow': ['Me', 'Related'],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  // the visitors flame asks the visibility detector; with no interval it leaves no timer open at the end of a test
  VisibilityDetectorController.instance.updateInterval = Duration.zero;

  setUpAll(() async {
    // No flag place on purpose: tearDown clears Places after every test, so a registration here showed the flag in the FIRST test the process ran and in no other
    // (a test run alone, or the first after a filter, failed the pixel compare while the whole file passed). The recorded pictures have no flag.
    tmp = await Directory.systemTemp.createTemp('appgo_home_golden');
    Hive.init(tmp.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  tearDown(() async {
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

  for (final client in _pages.keys) {
    for (final tab in ['live', 'discover', 'follow']) {
      // the sticky home (naqi) draws its follow lists with a scroll listener that never settles under the fake answer (the test hangs): its
      // follow tab is left to the move of that look, which has to record it with the data it needs
      if (client == 'naqi' && tab == 'follow') continue;
      for (final look in ['light', 'dark']) {
        for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
          final name = '${client}_${tab}_${look}_${dir == TextDirection.ltr ? 'ltr' : 'rtl'}';
          testWidgets('golden: the $name home tab', (tester) async {
            await tester.runAsync(() async {
              final font = FontLoader('AppFont')
                ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Regular.ttf'))
                ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'))
                ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Bold.ttf'));
              await font.load();
            });
            AppThemeMode.setForTest(look == 'dark' ? ThemeChoice.dark : ThemeChoice.light);
            homeTabs.clear();
            registerAllHomeTabs();
            Places.register('home.card', roomsHomeCard);
            lookRegistry.clear();
            registerRoomsHomeLooks();
            registerRoomCardLooks();
            registerRoomsHeaderLooks();
            registerRoomVisitorsLooks();
            lookRegistry.register(const LookRegistration<CarouselStyle>(point: CarouselStyle.point, look: 'compact', value: CarouselStyle.compact));
            Look.apply({
              if (_pages[client] != null) roomsHomePoint: _pages[client]!,
              if (_cardLooks[client] != null) roomsCardPoint: _cardLooks[client]!,
              if (_headerLooks[client] != null) roomsHeaderPoint: _headerLooks[client]!,
              if (_carouselLooks[client] != null) CarouselStyle.point: _carouselLooks[client]!,
              if (_visitorsLooks[client] != null) roomsVisitorsPoint: _visitorsLooks[client]!,
            });
            RoomConfig.audioRoomsEnabled = true;
            liveEnabled.value = true;
            ConstantsManager.defaultScreen = '';
            final di = GetIt.instance;
            di.registerSingleton<RoomsListRepository>(_NeverRepo());
            di.registerSingleton<HomeBloc>(HomeBloc(_Rooms()));
            di.registerSingleton<LiveStreamList>(LiveStreamList(_FakeLiveApi()));
            di.registerSingleton<FetchMyRoomDataBloc>(FetchMyRoomDataBloc(fetchMyRoomDataUc: _Never()));
            di.registerSingleton<FetchTopUserImageBloc>(FetchTopUserImageBloc(_NeverRank()));
            di.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: _NeverCarousel()));
            di.registerSingleton<DioFactory>(_NeverDio());
            di.registerSingleton<CountriesBloc>(CountriesBloc(_NeverCountries()));
            di.registerSingleton<FetchUserDataBloc>(FetchUserDataBloc(_NeverMyData(), _NeverUserData()));

            // What the page throws while it draws is part of what is recorded (first line of each), compared beside the picture.
            final thrown = <String>[];
            final previous = FlutterError.onError;
            FlutterError.onError = (details) => thrown.add(details.exceptionAsString().split('\n').first);

            tester.view.physicalSize = const Size(390, 844);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(ScreenUtilInit(
              designSize: const Size(390, 844),
              builder: (_, __) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: ThemeData(fontFamily: 'AppFont'),
                home: Directionality(
                  textDirection: dir,
                  child: RepaintBoundary(key: const ValueKey('golden'), child: const RoomsHomeLooked()),
                ),
              ),
            ));
            await tester.pump();
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
            await tester.pump();
            Finder? label;
            for (final text in _labels[tab]!) {
              final found = find.text(text);
              if (found.evaluate().isNotEmpty) {
                label = found.first;
                break;
              }
            }
            expect(label, isNotNull, reason: 'the $client home has no tab for $tab');
            // the sticky strip of naqi scrolls: its last tab sits under the search button until the strip is scrolled to it
            if (client == 'naqi' && tab == 'discover') {
              await tester.ensureVisible(label!);
              await tester.pump();
            }
            await tester.tap(label!);
            await tester.pump();
            for (var i = 0; i < 4; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
              await tester.pump(const Duration(milliseconds: 300));
            }
            // The recorder only listens while the page draws. A failing golden or expect below must reach the test runner: with the recorder still
            // installed the failure is swallowed into `thrown` and the runner answers 'A test overrode FlutterError.onError but either failed to return it to
            // its original state', hiding the real message (and the test then hangs until the timeout).
            FlutterError.onError = previous;
            await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/home_tab_$name.png'));

            final recorded = (thrown.toSet().toList()..sort()).join('\n');
            final file = File('test/features/room/goldens/home_tab_$name.thrown.txt');
            if (autoUpdateGoldenFiles) {
              file.writeAsStringSync(recorded);
            } else {
              expect(recorded, file.existsSync() ? file.readAsStringSync().replaceAll('\r\n', '\n') : '', reason: 'what the $name home tab throws changed');
            }
            // the tree goes away first, so no timer of the page outlives the test
            await tester.pumpWidget(const SizedBox());
            FlutterError.onError = previous;
          }, timeout: const Timeout(Duration(seconds: 150)));
        }
      }
    }
  }
}
