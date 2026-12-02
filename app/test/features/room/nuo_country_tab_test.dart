import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, ThemeChoice;
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/data/room_active_countries_remote.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_country_tab.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_home_page.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_tabs.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:hive/hive.dart';

import '../../support/golden_fonts.dart';
import '../../support/translation_files.dart';
import 'home_tabs_registration.dart';

// The Country tab of the Naddy Star home: the strip of the countries with an open room (the user's own first and chosen), the arrow that opens the three-column panel, the rooms of the chosen
// country as square cards, and the tab itself carried even with the Discover feature closed. Israel never reaches the strip.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  const egypt = ActiveCountry(id: 1, name: 'مصر', iso: 'EG', rooms: 9);
  const turkey = ActiveCountry(id: 2, name: 'تركيا', iso: 'TR', rooms: 5);
  const palestine = ActiveCountry(id: 3, name: 'الفلسطينيين', iso: 'PS', rooms: 2);

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_nuo_country');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  setUp(() {
    registerThemePalettes();
    registerUserCountryPlaces();
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'nuo'});
  });
  tearDown(() {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    Places.clearPlace('country.picker');
  });

  void mineIs(int id) {
    Places.clearPlace('country.picker');
    Places.register(
        'country.picker',
        PlaceEntry(id: 'country', feature: 'profile', data: {'mine': () => <String, Object?>{'id': id}}),
      );
  }

  List<RoomEntity> roomsOf(int country) => [for (var i = 1; i <= 4; i++) RoomEntity(id: country * 100 + i, roomId: 'r-$country-$i', name: 'غرفة $country-$i', visitorsCount: i, streamType: 'audio')];

  Future<List<int>> pump(WidgetTester tester, {required List<ActiveCountry> countries, Future<({List<RoomEntity> rooms, int lastPage})> Function(int, int)? rooms, TextDirection dir = TextDirection.rtl}) async {
    final asked = <int>[];
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Directionality(
          textDirection: dir,
          child: Scaffold(
            body: NuoCountryTab(
              countries: () async => countries,
              loadRooms: (id, page) {
                asked.add(id);
                return rooms != null ? rooms(id, page) : Future.value((rooms: roomsOf(id), lastPage: 1));
              },
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump();
    return asked;
  }

  group('the countries of the answer', () {
    test('Israel is left out by the code, by the 3 letter code, in any case; a row without a name or an id is left out', () {
      final list = ActiveCountry.listFrom([
        {'id': 1, 'country_id': 1, 'iso': 'EG', 'name': 'مصر', 'active_rooms': 9},
        {'id': 7, 'country_id': 7, 'iso': 'il', 'name': 'x', 'active_rooms': 4},
        {'id': 8, 'country_id': 8, 'iso': 'ISR', 'name': 'y', 'active_rooms': 4},
        {'id': 9, 'country_id': 9, 'iso': 'TR', 'name': '', 'active_rooms': 4},
        {'iso': 'FR', 'name': 'فرنسا'},
        {'id': 2, 'iso': 'TR', 'name': 'تركيا', 'rooms_count': 5},
      ]);
      expect([for (final c in list) c.id], [1, 2]);
      expect(list.last.rooms, 5, reason: 'the old count key is read when the new one is not there');
    });

    test('anything that is not a list is no countries', () => expect(ActiveCountry.listFrom({'data': 1}), isEmpty));
  });

  group('the strip and the rooms', () {
    testWidgets('the user country is first and chosen, the rooms asked are its own', (tester) async {
      mineIs(2);
      final asked = await pump(tester, countries: [egypt, turkey, palestine]);
      final chips = [for (final c in [egypt, turkey, palestine]) tester.getTopRight(find.byKey(ValueKey('nuo_country_chip_${c.id}'))).dx];
      expect(chips[1], greaterThan(chips[0]), reason: 'Turkey (the user\'s) is before Egypt in the right-to-left strip');
      expect(asked, [2]);
      expect(find.byKey(const ValueKey('nuo_country_room_201')), findsOneWidget);
    });

    testWidgets('without the user country in the list the first (biggest) is chosen', (tester) async {
      mineIs(99);
      final asked = await pump(tester, countries: [egypt, turkey]);
      expect(asked, [1]);
    });

    testWidgets('a tap on another chip asks that country and drops the rooms of the first', (tester) async {
      mineIs(1);
      final asked = await pump(tester, countries: [egypt, turkey]);
      await tester.tap(find.byKey(const ValueKey('nuo_country_chip_2')));
      await tester.pump();
      await tester.pump();
      expect(asked, [1, 2]);
      expect(find.byKey(const ValueKey('nuo_country_room_101')), findsNothing);
      expect(find.byKey(const ValueKey('nuo_country_room_201')), findsOneWidget);
    });

    testWidgets('a slow answer of the country left behind does not land in the chosen one', (tester) async {
      mineIs(1);
      final slow = Completer<({List<RoomEntity> rooms, int lastPage})>();
      await pump(tester, countries: [egypt, turkey], rooms: (id, page) => id == 1 ? slow.future : Future.value((rooms: roomsOf(id), lastPage: 1)));
      await tester.tap(find.byKey(const ValueKey('nuo_country_chip_2')));
      await tester.pump();
      await tester.pump();
      slow.complete((rooms: roomsOf(1), lastPage: 1));
      await tester.pump();
      expect(find.byKey(const ValueKey('nuo_country_room_101')), findsNothing);
      expect(find.byKey(const ValueKey('nuo_country_room_201')), findsOneWidget);
    });

    testWidgets('no countries with an open room: the empty text, no strip', (tester) async {
      await pump(tester, countries: const []);
      expect(find.byKey(const ValueKey('nuo_country_none')), findsOneWidget);
      expect(find.byKey(const ValueKey('nuo_country_strip')), findsNothing);
    });
  });

  group('the panel', () {
    testWidgets('the arrow opens it with every country, a pick chooses and closes it, the scrim closes it', (tester) async {
      mineIs(1);
      final asked = await pump(tester, countries: [egypt, turkey, palestine]);
      expect(find.byKey(const ValueKey('nuo_country_panel')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('nuo_country_arrow')));
      await tester.pump();
      expect(find.byKey(const ValueKey('nuo_country_panel')), findsOneWidget);
      // the panel carries a chip for each country besides the strip's own
      expect(find.byKey(const ValueKey('nuo_country_chip_3')), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('nuo_country_scrim')));
      await tester.pump();
      expect(find.byKey(const ValueKey('nuo_country_panel')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('nuo_country_arrow')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('nuo_country_chip_3')).last);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('nuo_country_panel')), findsNothing);
      expect(asked, [1, 3]);
    });
  });

  group('the tab in the home', () {
    test('the strip carries the Country tab last when the Discover feature is closed, with ownDiscover only', () {
      homeTabs.clear();
      registerAllHomeTabs();
      RoomConfig.audioRoomsEnabled = true;
      AppFeatures.reset();
      expect(const ThemedHomeLayout().ids, isNot(contains('discover')));
      expect(const ThemedHomeLayout(ownDiscover: true).ids.last, 'discover');
      expect(const ThemedHomeLayout(ownDiscover: true, hide: {'discover'}).ids, isNot(contains('discover')));
      final labels = NuoHomePage.tabLabels();
      expect(labels.last, 'Country tab');
      expect(labels.length, const ThemedHomeLayout(ownDiscover: true).count);
    });
  });

  // The two pictures set beside the reference: the strip closed and the panel open, in Arabic and right to left, on a 390 x 844 phone.
  final shots = Platform.environment['COUNTRY_SHOTS_DIR'];
  for (final open in [false, true]) {
    testWidgets('shot of the Country tab (${open ? 'open' : 'closed'})', (tester) async {
      await loadGoldenFonts();
      Localization.load(const Locale('ar'), translations: Translations(translationsOf('ar')));
      mineIs(1);
      final key = GlobalKey();
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      final names = ['مصر', 'فيتنام', 'تركيا', 'الفلبينيين', 'السعودية', 'المغرب', 'الجزائر', 'أمريكا', 'ماليزيا', 'الإمارات', 'العراق', 'إندونيسيا'];
      final all = [for (var i = 0; i < names.length; i++) ActiveCountry(id: i + 1, name: names[i], iso: 'EG', rooms: 20 - i)];
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: goldenTheme(ThemeData(fontFamily: 'AppFont')),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: NuoCountryTab(countries: () async => all, loadRooms: (id, page) async => (rooms: roomsOf(id), lastPage: 1)),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump();
      if (open) {
        await tester.tap(find.byKey(const ValueKey('nuo_country_arrow')));
        await tester.pump();
      }
      await tester.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$shots/country-${open ? 'open' : 'closed'}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }, skip: shots == null);
  }
}
