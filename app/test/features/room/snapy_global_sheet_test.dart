import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, BaseResponse, Either, NetworkExceptions, PaginatesModel, ResultFuture, Right, ThemeChoice;
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/profile/personal_data/data/model/country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/countries_bloc.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_page.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_backdrop.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_global_sheet.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_header_bar.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/room_params.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

const _egypt = CountryModel(id: 101, name: 'Egypt', nameEn: 'Egypt', iso: 'EG');
const _india = CountryModel(id: 102, name: 'India', nameEn: 'India', iso: 'IN');

class _World implements FetchCountriesUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;

  @override
  ResultFuture<BaseResponse<List<CountryModel>>> call() async => const Right(BaseResponse<List<CountryModel>>(success: true, message: '', data: [_egypt, _india]));
}

/// Every room list the home asks for: remembers which country the server was asked for.
class _Rooms implements FetchRoomsUC {
  final List<int?> asked = [];

  @override
  dynamic noSuchMethod(Invocation i) {
    final params = i.positionalArguments.first as RoomsParameterUC;
    asked.add(params.countryId);
    return Future.value(
      Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(BaseResponse<List<RoomModel>>(success: true, message: '', data: const [], paginates: const PaginatesModel(currentPage: 1, lastPage: 1))),
    );
  }
}

// The owner's reference (2026-11-27): "Global" opens a sheet from the top with the countries; picking one changes the page that is open (its rooms are that country's: the server's own filter),
// "Global" clears it. No second page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late _Rooms rooms;
  late HomeBloc home;
  late CountriesBloc countries;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_snapy_global');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    registerThemePalettes();
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'snapy'});
    countries = CountriesBloc(_World());
    GetIt.instance.registerSingleton<CountriesBloc>(countries);
    registerUserCountryPlaces();
    rooms = _Rooms();
    home = HomeBloc(rooms);
  });
  tearDown(() async {
    PlaceActions.fire('country.picker', {'op': 'clear'});
    await pumpEventQueue();
    AppThemeMode.setForTest(null);
    Look.reset();
    AppFeatures.reset();
    await GetIt.instance.reset();
  });

  Future<void> pumpHeader(WidgetTester tester, {double width = 390}) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = TabController(length: 3, vsync: tester);
    addTearDown(controller.dispose);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: HomeTabLabels(
          labels: const ['One', 'Two', 'Six'],
          child: Scaffold(body: SnapyBackdrop(child: SafeArea(child: SnapyHeaderBar(controller: controller, bloc: home)))),
        ),
      ),
    ));
    await tester.pump();
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('snapy_region')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }

  testWidgets('a tap on Global opens the sheet, with every country of the list and the Global entry selected', (tester) async {
    await pumpHeader(tester);
    expect(find.byType(SnapyGlobalSheet), findsNothing);
    await openSheet(tester);
    expect(find.byType(SnapyGlobalSheet), findsOneWidget);
    expect(find.byKey(const ValueKey('snapy_global_country_101')), findsOneWidget);
    expect(find.byKey(const ValueKey('snapy_global_country_102')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('snapy_global_country_102')), matching: find.text('India')), findsOneWidget);
    final top = tester.getRect(find.byKey(const ValueKey('snapy_global_sheet'))).top;
    expect(top, lessThan(120), reason: 'it comes down from the top of the screen');
  });

  testWidgets('a country picked filters the SAME page: the home asks the server for that country, the sheet closes and the region names it; Global clears it', (tester) async {
    await pumpHeader(tester);
    await openSheet(tester);
    await tester.tap(find.byKey(const ValueKey('snapy_global_country_102')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();

    expect(find.byType(SnapyGlobalSheet), findsNothing, reason: 'the sheet closed: the page behind it is the page');
    expect(find.byType(Scaffold), findsOneWidget, reason: 'no second page was pushed');
    expect(countries.state.countryEntity?.id, 102);
    expect(home.state.filterCountryId, 102);
    expect(rooms.asked, contains(102), reason: 'the server is asked for the rooms of India (country_id), nothing is filtered in the app');
    expect(find.descendant(of: find.byKey(const ValueKey('snapy_region')), matching: find.text('India')), findsOneWidget);

    await openSheet(tester);
    await tester.tap(find.byKey(const ValueKey('snapy_global_all')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(countries.state.countryEntity, isNull);
    expect(find.descendant(of: find.byKey(const ValueKey('snapy_region')), matching: find.text('Global')), findsOneWidget);
  });

  for (final width in [360.0, 390.0]) {
    testWidgets('Global sits in the row of the tabs on ${width.toInt()}dp, whole, with the search capsule under it', (tester) async {
      await pumpHeader(tester, width: width);
      final region = tester.getRect(find.byKey(const ValueKey('snapy_region')));
      final tab = tester.getRect(find.byKey(const ValueKey('mico_tab_0')));
      final search = tester.getRect(find.byKey(const ValueKey('snapy_search')));
      expect(region.center.dy, closeTo(tab.center.dy, 16));
      expect(region.bottom, lessThanOrEqualTo(search.top));
      expect(region.left, greaterThanOrEqualTo(0));
      expect(region.right, lessThanOrEqualTo(width));
      expect(tester.takeException(), isNull);
    });
  }
}
