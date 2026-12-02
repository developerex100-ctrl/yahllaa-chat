import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_images.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, ThemeChoice;
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_backdrop.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_header_bar.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_home_page.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_room_row.dart';
import 'package:general/src/features/room/home_looks/shared/theme_image_layer.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_page.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/themes/palettes/nuo_palette.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:hive/hive.dart';

import 'home_tabs_registration.dart';

// The Nuo home (Naddy Star): the purple header with their picture in the light look (the wash only in the dark), the tab words in the palette ink, the search glass, the tabs named My rooms, Party and
// Country, and the room as a row of the palette tile colour with an 80 dp picture, the name, the owner and the viewers.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    registerUserCountryPlaces();
    tmp = await Directory.systemTemp.createTemp('appgo_nuo_home');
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
    ThemeImages.reset();
    lookRegistry.clear();
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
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
          child: Scaffold(body: NuoBackdrop(child: SafeArea(child: NuoHeaderBar(controller: controller)))),
        ),
      ),
    ));
    await tester.pump();
    return controller;
  }

  for (final (mode, c) in [(ThemeChoice.light, nuoPalette.light), (ThemeChoice.dark, nuoPalette.dark)]) {
    group('nuo ${mode.name}', () {
      setUp(() {
        AppThemeMode.setForTest(mode);
        Look.apply({themesPalettePoint: 'nuo'});
      });

      testWidgets('the words wear the tab ink of the palette, the active one bigger and without a halo; the search glass is there', (tester) async {
        await pumpHeader(tester);
        final active = tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0')));
        final idle = tester.widget<Text>(find.byKey(const ValueKey('mico_tab_1')));
        expect(active.style!.color, c.onHeader);
        expect(idle.style!.color, c.onHeaderIdle);
        expect(active.style!.shadows, isNull);
        expect(active.style!.fontSize!, greaterThan(idle.style!.fontSize!));
        expect(find.byKey(const ValueKey('nuo_search')), findsOneWidget);
      });

      testWidgets('the header: the picture of Naddy Star in the light look only; the wash runs into the page in both', (tester) async {
        await pumpHeader(tester);
        expect(find.byKey(const ValueKey('nuo_header_image')), mode == ThemeChoice.light ? findsOneWidget : findsNothing);
        final wash = (tester.widget<DecoratedBox>(find.byKey(const ValueKey('nuo_wash'))).decoration as BoxDecoration).gradient! as LinearGradient;
        expect(wash.colors.last, c.page, reason: 'it ends in the page');
        expect(tester.getRect(find.byKey(const ValueKey('nuo_header'))).top, 0);
      });
    });
  }

  test('the tabs are named My rooms, Party and Country, with the registered ones between Party and Country', () {
    homeTabs.clear();
    registerAllHomeTabs();
    RoomConfig.audioRoomsEnabled = true;
    final labels = NuoHomePage.tabLabels();
    expect(labels.first, 'My rooms');
    expect(labels[1], 'Party');
    expect(labels.last, 'Country tab');
  });

  testWidgets('the row: the tile colour of the palette, an 80 dp picture, the name, the owner and the viewers', (tester) async {
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'nuo'});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    const room = RoomEntity(id: 1, roomId: 'r-1', name: 'Sunset Lounge', ownerName: 'Host Sara', visitorsCount: 284, streamType: 'audio');
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: NuoRoomRow(roomEntity: room))),
    ));
    await tester.pump();
    final row = tester.widget<Container>(find.byKey(const ValueKey('nuo_row')));
    expect((row.decoration! as BoxDecoration).color, nuoPalette.light.row);
    expect(tester.widget<Text>(find.byKey(const ValueKey('nuo_name'))).data, 'Sunset Lounge');
    expect(tester.widget<Text>(find.byKey(const ValueKey('nuo_owner'))).data, 'Host Sara');
    expect(find.text('284'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('nuo_name'))).style!.color, nuoPalette.light.ink);
    final picture = tester.getRect(find.descendant(of: find.byKey(const ValueKey('nuo_row')), matching: find.byType(SizedBox)).first);
    expect(picture.width, closeTo(80, 0.5));
    expect(picture.width, closeTo(picture.height, 0.5), reason: 'square');
  });

  testWidgets('the crop of Naddy Star shows only while the theme has no picture of its own: an uploaded header picture takes its place and they are never drawn together', (tester) async {
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'nuo', roomsHeaderImagePoint: roomsHeaderImageHeader});
    await pumpHeader(tester);
    expect(find.byKey(const ValueKey('nuo_header_image')), findsOneWidget, reason: 'no uploaded picture: the stand-in');

    ThemeImages.apply({roomsHeaderImageSlot: {'light': 'https://x/l.png'}});
    await tester.pump();
    expect(find.byKey(const ValueKey('nuo_header_image')), findsNothing, reason: 'the theme brings its own: the crop goes');

    ThemeImages.apply({roomsHeaderImageSlot: {'dark': 'https://x/d.png'}});
    await tester.pump();
    expect(find.byKey(const ValueKey('nuo_header_image')), findsOneWidget, reason: 'a picture for the dark look only: the light look keeps the crop');

    ThemeImages.apply({roomsHeaderImageSlot: {'light': 'https://x/l.png'}});
    Look.apply({themesPalettePoint: 'nuo', roomsHeaderImagePoint: 'classic'});
    await tester.pump();
    expect(find.byKey(const ValueKey('nuo_header_image')), findsOneWidget, reason: 'the look says no picture: the crop stays');
  });
}
