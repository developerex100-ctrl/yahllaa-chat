import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_header_arts.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, ThemeChoice;
import 'package:general/src/core/ui/theme_header.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/countries_bloc.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_page.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_backdrop.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_colors.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_global_sheet.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_header_bar.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_room_card.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/themes/palettes/snapy_palette.dart';
import 'package:general/src/features/themes/themes_header_art.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

import 'home_tabs_registration.dart';

class _NeverCountries implements FetchCountriesUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

// The Snapy home (DESIGN.md 2.2): the wash and the header are the colours of the Snapy palette in both looks, the header carries the tab words, the region ("Global" until a country is
// picked) and the search capsule, a tap on a word moves the tab; the card is the cover with the kind of the room, its name and its viewers.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    registerUserCountryPlaces();
    tmp = await Directory.systemTemp.createTemp('appgo_snapy_home');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  setUp(registerThemePalettes);
  tearDown(() {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    ThemeHeaderArts.clear();
  });

  Future<TabController> pumpHeader(WidgetTester tester) async {
    homeTabs.clear();
    registerAllHomeTabs();
    RoomConfig.audioRoomsEnabled = true;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = TabController(length: 3, vsync: tester);
    addTearDown(controller.dispose);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: HomeTabLabels(
          labels: const ['One', 'Two', 'Six'],
          child: Scaffold(body: SnapyBackdrop(child: SafeArea(child: SnapyHeaderBar(controller: controller)))),
        ),
      ),
    ));
    await tester.pump();
    return controller;
  }

  for (final (mode, c) in [(ThemeChoice.light, snapyPalette.light), (ThemeChoice.dark, snapyPalette.dark)]) {
    group('snapy ${mode.name}', () {
      setUp(() {
        AppThemeMode.setForTest(mode);
        Look.apply({themesPalettePoint: 'snapy'});
      });

      testWidgets('the header is the ONE ThemeHeader of the app (no wash of its own): held to the end of the search capsule, melting into the page after it; the words wear the tab ink, the active one bigger', (tester) async {
        await pumpHeader(tester);
        final header = tester.widget<ThemeHeader>(find.descendant(of: find.byKey(const ValueKey('snapy_wash')), matching: find.byType(ThemeHeader)));
        expect(header.fadeTo, c.page, reason: 'it melts into the page of the palette');
        expect(header.solidUntil, SnapyBackdrop.headerContent, reason: 'whole down to the end of the capsule (no inset in this test)');
        expect(header.height, greaterThan(header.solidUntil), reason: 'the melt comes after it');
        final active = tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0')));
        final idle = tester.widget<Text>(find.byKey(const ValueKey('mico_tab_1')));
        expect(active.style!.color, c.onHeader, reason: 'no header picture is registered here: the ink of the palette');
        expect(idle.style!.color, c.onHeaderIdle);
        expect(active.style!.shadows, isNull);
        expect(active.style!.fontSize!, greaterThan(idle.style!.fontSize!));
      });

      testWidgets('with the theme header registrations run, V-One still wears the palette ink (brown-gold on beige), never white: it brings no picture', (tester) async {
        registerThemeHeaderArt();
        await pumpHeader(tester);
        expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0'))).style!.color, c.onHeader);
        expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_1'))).style!.color, c.onHeaderIdle);
        final capsule = tester.widget<Container>(find.descendant(of: find.byKey(const ValueKey('snapy_search')), matching: find.byType(Container)).first);
        expect((capsule.decoration! as BoxDecoration).color, c.onHeader.withValues(alpha: SnapySearchOnHeader.fill));
        expect(((capsule.decoration! as BoxDecoration).border! as Border).top.color, c.onHeader.withValues(alpha: SnapySearchOnHeader.border));
        final hint = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('snapy_search')), matching: find.byType(Text)).first);
        expect(hint.style!.color, c.onHeader.withValues(alpha: SnapySearchOnHeader.text));
      });

      testWidgets('the region says Global, and the search capsule is a TRANSPARENT capsule (the ink of the header at 15%) as wide as the page under the words', (tester) async {
        await pumpHeader(tester);
        expect(find.descendant(of: find.byKey(const ValueKey('snapy_region')), matching: find.text('Global')), findsOneWidget);
        final search = tester.getRect(find.byKey(const ValueKey('snapy_search')));
        expect(search.top, greaterThan(tester.getRect(find.byKey(const ValueKey('mico_tab_0'))).bottom));
        expect(search.height, closeTo(36, 0.5));
        final region = tester.getRect(find.byKey(const ValueKey('snapy_region')));
        expect(region.bottom, lessThanOrEqualTo(search.top), reason: 'the region is in the row of the tabs (the owner reference), not beside the search');
        expect(region.center.dy, closeTo(tester.getRect(find.byKey(const ValueKey('mico_tab_0'))).center.dy, 14));
        expect(search.width, greaterThan(330), reason: 'the capsule has the whole row now');
        final capsule = tester.widget<Container>(find.descendant(of: find.byKey(const ValueKey('snapy_search')), matching: find.byType(Container)).first);
        expect((capsule.decoration! as BoxDecoration).color, c.onHeader.withValues(alpha: SnapySearchOnHeader.fill));
        expect((capsule.decoration! as BoxDecoration).color!.a, lessThan(0.3), reason: 'a little transparent: the picture shows through');
      });

      testWidgets('a tap on "Global" opens the sheet of countries from the top, not a page', (tester) async {
        GetIt.instance.registerSingleton<CountriesBloc>(CountriesBloc(_NeverCountries()));
        addTearDown(GetIt.instance.reset);
        await pumpHeader(tester);
        await tester.tap(find.byKey(const ValueKey('snapy_region')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(SnapyGlobalSheet), findsOneWidget);
        expect(find.byType(Scaffold), findsOneWidget, reason: 'a sheet over the page, not a second page');
      });

      testWidgets('a tap on a word moves the tab', (tester) async {
        final controller = await pumpHeader(tester);
        await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
        await tester.pumpAndSettle();
        expect(controller.index, 1);
      });
    });
  }

  testWidgets('the card: the name, the viewers and the kind capsule; the name over a scrim at the bottom, the kind at the top', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    const room = RoomEntity(id: 1, roomId: 'r-1', name: 'Sunset Lounge', visitorsCount: 284, streamType: 'audio');
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 180, height: 180, child: SnapyRoomCard(roomEntity: room))))),
    ));
    await tester.pump();
    final tile = tester.getRect(find.byType(SnapyRoomCard));
    expect(tester.widget<Text>(find.byKey(const ValueKey('snapy_name'))).data, 'Sunset Lounge');
    expect(tester.widget<Text>(find.byKey(const ValueKey('snapy_viewers'))).data, '284');
    expect(find.byKey(const ValueKey('snapy_kind')), findsOneWidget);
    final name = tester.getRect(find.byKey(const ValueKey('snapy_name')));
    expect(name.bottom, lessThanOrEqualTo(tile.bottom));
    expect(name.top, greaterThan(tile.center.dy), reason: 'the name is in the lower half, over the scrim');
    expect(tester.getRect(find.byKey(const ValueKey('snapy_kind'))).top, lessThan(tile.center.dy));
    expect(SnapyGrid.delegate.crossAxisCount, 2);
  });
}
