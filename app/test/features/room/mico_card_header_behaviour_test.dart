import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart' show AppRole, BackgroundImgWidget, ColorManager;
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/home_looks/mico/mico_header_bar.dart';
import 'package:general/src/features/room/home_looks/mico/mico_band.dart';
import 'package:general/src/features/room/home_looks/mico/mico_palette.dart';
import 'package:general/src/features/room/home_looks/mico/mico_room_card.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_widgets.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:hive/hive.dart';

import 'home_tabs_registration.dart';

// What the mico card and header DECIDE, apart from where they put things (the two geometry tests): whether the owner avatar shows follows
// RoomCardRules, a tile that wears the podium frame lifts its bottom row from 8 to 26, and the header's ink is the ink the panel gives text over
// the header band (the light look's contrast ink over the band colour), not the page's text ink.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    registerUserCountryPlaces();
    tmp = await Directory.systemTemp.createTemp('appgo_mico_behaviour');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  tearDown(() {
    AppThemeMode.setForTest(null);
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
  });

  Future<Rect> pumpCard(WidgetTester tester, RoomEntity room, {bool framed = false}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      final text = d.exceptionAsString();
      if (text.contains('overflowed') || (framed && text.contains('svga'))) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 180, height: 200, child: MicoRoomCard(roomEntity: room, isShowSVGA: framed, rank: 1)),
          ),
        ),
      ),
    ));
    await tester.pump();
    return tester.getRect(find.byType(MicoRoomCard));
  }

  group('the owner avatar', () {
    testWidgets('shows when the owner has a name or a picture', (tester) async {
      await pumpCard(tester, const RoomEntity(id: 1, roomId: 'r-1', name: 'A', ownerName: 'Mona', ownerImage: ''));
      expect(find.byType(RoomOwnerAvatar), findsOneWidget);
    });

    testWidgets('is not drawn when the owner has neither', (tester) async {
      await pumpCard(tester, const RoomEntity(id: 1, roomId: 'r-1', name: 'A', ownerName: '', ownerImage: ''));
      expect(find.byType(RoomOwnerAvatar), findsNothing);
    });
  });

  testWidgets('a tile with the podium frame lifts its bottom row to 26, one without keeps it at 8', (tester) async {
    const room = RoomEntity(id: 1, roomId: 'r-1', name: 'A', ownerName: 'Mona', ownerImage: '', streamType: 'audio');
    var t = await pumpCard(tester, room);
    var pill = tester.getRect(find.byKey(const ValueKey('mico_bottom_start')));
    expect(t.bottom - pill.bottom, closeTo(8, 0.5));
    // the name shares the pill's row and is centred in it (a name never sits on the badges), so it is the lift that follows the pill, not the gap
    final nameGap = t.bottom - tester.getRect(find.byKey(const ValueKey('mico_name'))).bottom;
    await tester.pumpWidget(const SizedBox());
    t = await pumpCard(tester, room, framed: true);
    pill = tester.getRect(find.byKey(const ValueKey('mico_bottom_start')));
    expect(t.bottom - pill.bottom, closeTo(26, 0.5));
    final framedNameGap = t.bottom - tester.getRect(find.byKey(const ValueKey('mico_name'))).bottom;
    expect(framedNameGap - nameGap, closeTo(18, 0.5), reason: 'the name lifts with the pill');
  });

  group('the header ink', () {
    Future<void> pumpHeader(WidgetTester tester) async {
      homeTabs.clear();
      registerAllHomeTabs();
      RoomConfig.audioRoomsEnabled = true;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final controller = TabController(length: 4, vsync: tester);
      addTearDown(controller.dispose);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: SafeArea(child: MicoHeaderBar(controller: controller)))),
      ));
      await tester.pump();
    }

    Color wordInk(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0'))).style!.color!;
    Color searchInk(WidgetTester tester) => ((tester.widget<MicoArtwork>(find.descendant(of: find.byKey(const ValueKey('mico_search')), matching: find.byType(MicoArtwork)))).fallback as Icon).color!;

    for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
      testWidgets('${look.name} look on the named mico theme: the words and the search are white and clean, no shadow (owner 2026-11-24: like MICO exactly; the one header off the 4.5:1 rule)', (tester) async {
        AppThemeMode.setForTest(look);
        addTearDown(Look.reset);
        registerThemePalettes();
        Look.apply({themesPalettePoint: 'mico'});
        await pumpHeader(tester);
        expect(wordInk(tester), MicoBand.ink);
        expect(wordInk(tester), MicoPalette.onBand);
        expect(searchInk(tester), MicoBand.ink);
        expect(tester.widget<Text>(find.byKey(const ValueKey('mico_tab_0'))).style!.shadows, isNull, reason: 'the real MICO draws the white word with no shadow');
      });
    }

    MicoArtwork searchArt(WidgetTester tester) => tester.widget<MicoArtwork>(find.descendant(of: find.byKey(const ValueKey('mico_search')), matching: find.byType(MicoArtwork)));

    testWidgets('light, no theme named (a plain light header): the search picture is drawn in the header ink, 4.5:1 on the header (it was the white picture, about 1.8)', (tester) async {
      AppThemeMode.setForTest(ThemeChoice.light);
      addTearDown(Look.reset);
      await pumpHeader(tester);
      final ink = searchArt(tester).ink;
      expect(ink, isNotNull, reason: 'the picture is tinted');
      expect(ink, MicoBand.ink);
      expect(ColorManager.contrastRatio(ink!, (BackgroundImgWidget.bandGradient as LinearGradient).colors.first), greaterThanOrEqualTo(4.5));
      expect(find.descendant(of: find.byKey(const ValueKey('mico_search')), matching: find.byType(ColorFiltered)), findsOneWidget);
    });

    testWidgets('the named mico theme keeps the search picture as it is, in light and dark (the one header off the 4.5:1 rule)', (tester) async {
      for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
        AppThemeMode.setForTest(look);
        registerThemePalettes();
        Look.apply({themesPalettePoint: 'mico'});
        await pumpHeader(tester);
        expect(searchArt(tester).ink, isNull, reason: look.name);
        Look.reset();
      }
    });
  });
}
