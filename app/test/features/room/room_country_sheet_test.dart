import 'dart:async';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart' show StringTranslateExtension;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/excluded_regions.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/index.dart' show BaseResponse, ResultFuture, Right;
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/profile/personal_data/data/model/country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/countries_bloc.dart';
import 'package:general/src/features/ranking/domain/use_cases/fetch_top_user_image_rank_uc.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/home_looks/header_tabs/widgets/header_tabs_filter_row.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/rooms_home_tabs.dart' show roomsHomeTab;
import 'package:general/src/features/room/presentation/home_rooms/view/countries_body.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/room_country_sheet.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

import 'home_tabs_registration.dart';

/// The world list as the server sends it (245 countries, `GET /api/auth/all-countries`). The picker orders it by name, so the names are padded to keep
/// it in id order, and the excluded region is named to sort first: were it not filtered it would be the first row of the sheet.
const int _worldSize = 245;
const int _excludedId = 1;

/// The user's own country (the `mine` of the picker, read from the kept user): the country tab's country while nothing is picked.
const int _mineId = 5;
String _name(int id) => 'Country ${id.toString().padLeft(3, '0')}';
List<CountryModel> _world() => [
      CountryModel(id: _excludedId, name: 'A', nameEn: 'A', iso: kExcludedRegionIsos.first),
      for (var i = 2; i <= _worldSize; i++) CountryModel(id: i, name: _name(i), nameEn: _name(i), iso: 'EG'),
    ];

class _World implements FetchCountriesUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;

  @override
  ResultFuture<BaseResponse<List<CountryModel>>> call() async => Right(BaseResponse<List<CountryModel>>(success: true, message: '', data: _world()));
}

class _Never implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Mine implements FetchMyRoomDataUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Rank implements FetchTopUserImageRankUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Carousel implements GetCarouselUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Repo implements RoomsListRepository {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Dio implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _MyData implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _UserData implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Recording extends HomeBloc {
  _Recording(super.uc);
  final List<HomeEvent> seen = <HomeEvent>[];

  @override
  void onEvent(HomeEvent event) {
    seen.add(event);
    super.onEvent(event);
  }
}

/// XD's report on Snapy 1.0.55 (11-29): the second tap on the country tab of the rooms home ("Bangladesh ▼") darkened the screen and showed nothing,
/// the sheet was a place no feature fills since the profile dropped its country dialog. The rooms draw the sheet themselves from the world list.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late _Recording bloc;
  late CountriesBloc countries;
  void Function(FlutterErrorDetails)? kept;

  // The country names are read in the user's language, which is kept in Hive.
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_room_country_sheet');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    homeTabs.clear();
    homeTabs.register(roomsHomeTab);
    homeFeatureRows(closed: {'live', 'discover'});
    ConstantsManager.defaultScreen = '';
    RoomConfig.audioRoomsEnabled = true;
    bloc = _Recording(_Never());
    countries = CountriesBloc(_World());
    final di = GetIt.instance;
    di.registerSingleton<CountriesBloc>(countries);
    registerUserCountryPlaces();
    MyDataModel.updateExtras({'country': {'id': _mineId, 'name': _name(_mineId), 'e_name': _name(_mineId), 'iso': 'EG'}});
    di.registerSingleton<RoomsListRepository>(_Repo());
    di.registerSingleton<HomeBloc>(bloc);
    di.registerSingleton<FetchMyRoomDataBloc>(FetchMyRoomDataBloc(fetchMyRoomDataUc: _Mine()));
    di.registerSingleton<FetchTopUserImageBloc>(FetchTopUserImageBloc(_Rank()));
    di.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: _Carousel()));
    di.registerSingleton<DioFactory>(_Dio());
    di.registerSingleton<FetchUserDataBloc>(FetchUserDataBloc(_MyData(), _UserData()));
  });

  tearDown(() async {
    PlaceActions.fire('country.picker', {'op': 'clear'});
    await pumpEventQueue();
    MyDataModel.updateExtras({'country': <String, Object?>{}});
    homeTabs.clear();
    AppFeatures.reset();
    ConstantsManager.defaultScreen = '';
    RoomConfig.audioRoomsEnabled = false;
    await GetIt.instance.reset();
  });

  /// [quiet]: the home's other pages ask for images and lists that never answer here; only a failed expectation is this test's. Handed back by [restore]
  /// inside the test body (the binding checks it before any tear-down runs).
  Future<void> host(WidgetTester tester, Widget child, {bool quiet = false}) async {
    if (quiet) {
      final prev = kept = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exception is TestFailure) prev?.call(d);
      };
    }
    await tester.pumpWidget(ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => MaterialApp(home: Scaffold(body: child))));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  void restore() {
    if (kept != null) FlutterError.onError = kept;
    kept = null;
  }

  /// The rows of the open sheet that carry the check mark, and whether the one of [key] is among them.
  Finder checks() => find.descendant(of: find.byKey(const ValueKey('room_country_sheet')), matching: find.byIcon(Icons.check));
  void onlyMarked(String key, String why) {
    expect(checks(), findsOneWidget, reason: '$why: one row is marked');
    expect(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byIcon(Icons.check)), findsOneWidget, reason: '$why: the marked row is $key');
  }

  ListView sheetList(WidgetTester tester) => tester.widget<ListView>(find.byKey(const ValueKey('room_country_sheet')));

  testWidgets('the country tab tapped again opens the countries of the world list, without the excluded region, and a pick asks for its rooms', (tester) async {
    await host(tester, RoomsStickyHome(bloc: bloc), quiet: true);
    final tab = find.text(RoomStrings.countryLabel.tr());
    expect(tab, findsOneWidget);

    await tester.tap(tab);
    await settle(tester);
    expect(find.byType(RoomCountrySheet), findsNothing, reason: 'the first tap only lands on the tab');

    await tester.tap(tab);
    await settle(tester);
    expect(find.byType(RoomCountrySheet), findsOneWidget, reason: 'the second tap opens the sheet');
    expect(sheetList(tester).semanticChildCount, _worldSize - 1, reason: 'every country of the 245 but the excluded one');
    expect(find.byKey(const ValueKey('room_country_$_excludedId')), findsNothing, reason: 'the excluded region is never a row');
    expect(find.byKey(const ValueKey('room_country_2')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('room_country_3')), matching: find.text(_name(3))), findsOneWidget);
    expect(find.byKey(const ValueKey('room_country_global')), findsNothing, reason: 'the tab is a country tab: no Global row');

    onlyMarked('room_country_$_mineId', "nothing picked yet: the tab is the user's own country");

    bloc.seen.clear();
    await tester.tap(find.byKey(const ValueKey('room_country_3')));
    await settle(tester);

    expect(find.byType(RoomCountrySheet), findsNothing, reason: 'a pick closes the sheet');
    expect(countries.state.countryEntity?.id, 3, reason: 'the pick is the selection of the world list');
    final asked = bloc.seen.whereType<FilterPopularRoomsEvent>().toList();
    expect(asked, hasLength(1));
    expect(asked.single.countryId, 3);
    expect(asked.single.isFirstPage, isTrue);

    // The sheet closed hands the tab back to its first-tap state: a tap, then the tap that opens it.
    await tester.tap(tab);
    await settle(tester);
    await tester.tap(tab);
    await settle(tester);
    expect(find.byType(RoomCountrySheet), findsOneWidget);
    onlyMarked('room_country_3', 'opened again after the pick');
    restore();
  });

  testWidgets('the globe of the header-tabs look opens the same sheet led by Global; a pick asks for its rooms, Global clears it', (tester) async {
    await host(tester, HeaderTabsFilterRow(bloc: bloc));
    await tester.tap(find.byIcon(Icons.public));
    await settle(tester);

    expect(find.byType(RoomCountrySheet), findsOneWidget);
    expect(sheetList(tester).semanticChildCount, _worldSize, reason: 'Global and every country but the excluded one');
    expect(find.byKey(const ValueKey('room_country_global')), findsOneWidget);
    onlyMarked('room_country_global', 'nothing picked yet: the look lists every room');
    expect(find.byKey(const ValueKey('room_country_$_excludedId')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('room_country_2')));
    await settle(tester);
    expect(find.byType(RoomCountrySheet), findsNothing);
    expect(countries.state.countryEntity?.id, 2);
    expect(bloc.seen.whereType<FilterPopularRoomsEvent>().map((e) => e.countryId), [2]);
    expect(find.text(_name(2)), findsOneWidget, reason: 'the globe names the picked country');

    await tester.tap(find.byIcon(Icons.public).first);
    await settle(tester);
    onlyMarked('room_country_2', 'opened again after the pick');
    Navigator.of(tester.element(find.byType(RoomCountrySheet))).pop();
    await settle(tester);

    await tester.tap(find.byIcon(Icons.public).first);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('room_country_global')));
    await settle(tester);
    expect(countries.state.countryEntity, isNull, reason: 'Global clears the pick: the look lists every room');
    expect(bloc.seen.whereType<FilterPopularRoomsEvent>(), hasLength(1), reason: 'and asks for no country');
  });

  // The strip of the most active countries is a place the profile feature no longer fills (its source left with the country categories). Until it does
  // the strip takes no room: it was a blank band under the podium of the rooms home.
  group('the countries strip', () {
    tearDown(() => Places.clearPlace(CountriesBody.place));

    testWidgets('takes no room while no feature fills its place', (tester) async {
      await host(tester, const Column(children: [CountriesBody(), SizedBox(key: ValueKey('under'), height: 10)]));
      expect(tester.getSize(find.byType(CountriesBody)).height, 0);
      expect(find.byType(PlaceView), findsNothing);
      expect(tester.getRect(find.byKey(const ValueKey('under'))).top, 0, reason: 'what follows the strip starts where it would');
    });

    testWidgets('is drawn, at its height, when a feature fills it with its countries', (tester) async {
      Places.register(
        CountriesBody.place,
        PlaceEntry(id: 'country', feature: 'profile', data: {
          'builder': ((BuildContext context, Map<String, Object?> args) => const Text('Country 002', key: ValueKey('strip_country'))) as PlaceWidgetBuilder,
        }),
      );
      await host(tester, const Column(children: [CountriesBody()]));
      expect(find.byKey(const ValueKey('strip_country')), findsOneWidget);
      expect(tester.getSize(find.byType(CountriesBody)).height, closeTo(35.h, 0.01));
    });
  });
}
