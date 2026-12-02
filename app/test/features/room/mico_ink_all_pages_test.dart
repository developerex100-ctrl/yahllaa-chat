// One ink rule for every page the mico look lays words on the header (found in the goldens of 2026-11-28: the country page and the home were white on white in the light
// look after the band became the app's ThemeHeader): MicoBand.ink follows the header the page really has, the same rule as the me page (inkOnHeader).
import 'dart:io';

import 'package:dartz/dartz.dart' show Right;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/loop_clock.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart' show homeTabs;
import 'package:general/src/core/base/theme_header_arts.dart';
import 'package:general/src/core/base/theme_images.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/core/ui/ink_on_header.dart';
import 'package:general/src/core/ui/theme_header.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/home_looks/mico/mico_band.dart';
import 'package:general/src/features/room/home_looks/mico/mico_country_page.dart';
import 'package:general/src/features/room/home_looks/mico/mico_header_bar.dart';
import 'package:general/src/features/room/home_looks/mico/mico_palette.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

import 'home_tabs_registration.dart';

class _Rooms implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => Future.value(
        const Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(
          BaseResponse<List<RoomModel>>(success: true, message: '', data: <RoomModel>[], paginates: PaginatesModel(currentPage: 1, lastPage: 1)),
        ),
      );
}

const _grey = Color(0xFF808080);
const _country = {'id': 103, 'name': 'الإمارات العربية المتحدة', 'nameEn': 'United Arab Emirates', 'iso': 'AE', 'photo': ''};

ThemeColors _wash(Color top, {List<Color>? band}) => ThemeColors(
      page: top, card: top, row: top, ink: top, inkMuted: top, headerTop: top, headerEnd: top, onHeader: top, onHeaderIdle: top, navBar: top, navOn: top, navOff: top,
      accent: top, onAccent: top, link: top, decor: top, headerBand: band);

void _name(Color top, {List<Color>? band}) {
  lookRegistry.register(LookRegistration<ThemePalette>(point: themesPalettePoint, look: 'probe', value: ThemePalette(light: _wash(top, band: band), dark: _wash(top, band: band))));
  Look.apply({themesPalettePoint: 'probe'});
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_mico_ink_all');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    LoopClock.freeze(0.3);
    lookRegistry.clear();
    registerThemePalettes();
    Look.reset();
    ThemeImages.reset();
    ThemeHeaderArts.clear();
    Places.register(
      'user.flag',
      PlaceEntry(id: 'test', feature: 'profile', data: {
        'builder': (BuildContext context, Map<String, Object?> args) => SizedBox(width: args['width'] as double?, height: args['height'] as double?),
      }),
    );
    GetIt.instance.registerSingleton<FetchRoomsUC>(_Rooms());
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
    ThemeHeaderArts.clear();
    LoopClock.freeze(null);
    Places.clear();
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    await GetIt.instance.reset();
  });

  Future<void> pumpPage(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(designSize: const Size(390, 844), builder: (_, __) => MaterialApp(home: child)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Color headerTop(WidgetTester tester) {
    final box = tester.widget<Container>(find.byKey(const ValueKey('theme_header_gradient')).first).decoration! as BoxDecoration;
    return (box.gradient! as LinearGradient).colors.first;
  }

  Color titleInk(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('mico_country_title'))).style!.color!;
  Color tabInk(WidgetTester tester, int i) => tester.widget<Text>(find.byKey(ValueKey('mico_tab_$i'))).style!.color!;
  Color searchInk(WidgetTester tester) =>
      ((tester.widget<MicoArtwork>(find.descendant(of: find.byKey(const ValueKey('mico_search')), matching: find.byType(MicoArtwork)))).fallback as Icon).color!;

  group('MicoBand.ink', () {
    test('no theme named: dark on the light header, white on the dark one', () {
      AppThemeMode.setForTest(ThemeChoice.light);
      expect(ColorManager.contrastRatio(MicoBand.ink, (BackgroundImgWidget.bandGradient as LinearGradient).colors.first), greaterThanOrEqualTo(4.5));
      expect(MicoBand.ink.computeLuminance(), lessThan(0.2));
      expect(MicoBand.fadedInk, MicoBand.ink.withValues(alpha: 0.72));
      AppThemeMode.setForTest(ThemeChoice.dark);
      expect(MicoBand.ink, MicoPalette.onBand);
    });

    for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
      test('the real mico theme keeps the white, ${choice.name} (owner 2026-11-24)', () {
        AppThemeMode.setForTest(choice);
        Look.apply({themesPalettePoint: 'mico'});
        expect(MicoBand.ink, MicoPalette.onBand);
        expect(MicoBand.cameraInk, MicoPalette.onBand);
      });
    }

    test('a file header keeps the white, a plain mid grey wash goes dark, a strip of colours keeps the white', () {
      AppThemeMode.setForTest(ThemeChoice.light);
      ThemeHeaderArts.register('probe', const ThemeHeaderArt('assets/x.json'));
      _name(const Color(0xFFFFFFFF));
      expect(MicoBand.ink, MicoPalette.onBand);
      ThemeHeaderArts.clear();
      lookRegistry.clear();
      _name(_grey);
      expect(ColorManager.contrastRatio(MicoBand.ink, _grey), greaterThanOrEqualTo(4.5));
      lookRegistry.clear();
      _name(_grey, band: const [_grey, Color(0xFFFFFFFF)]);
      expect(MicoBand.ink, MicoPalette.onBand);
    });

    test('it is the same rule as the me page: MicoBand.ink == inkOnHeader(white) in every state', () {
      for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
        AppThemeMode.setForTest(choice);
        expect(MicoBand.ink, inkOnHeader(MicoPalette.onBand));
        Look.apply({themesPalettePoint: 'mico'});
        expect(MicoBand.ink, inkOnHeader(MicoPalette.onBand));
        Look.reset();
      }
    });
  });

  group('the country page', () {
    for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
      testWidgets('no theme named, ${choice.name}: the title and the arrow read 4.5:1 on the header', (tester) async {
        AppThemeMode.setForTest(choice);
        await pumpPage(tester, const MicoCountryPage(country: _country));
        final top = headerTop(tester);
        expect(ColorManager.contrastRatio(titleInk(tester), top), greaterThanOrEqualTo(4.5), reason: '${titleInk(tester)} on $top (${choice.name})');
        final arrow = tester.widget<Icon>(find.descendant(of: find.byKey(const ValueKey('mico_country_back')), matching: find.byType(Icon)));
        expect(ColorManager.contrastRatio(arrow.color!, top), greaterThanOrEqualTo(4.5));
        if (choice == ThemeChoice.light) expect(titleInk(tester).computeLuminance(), lessThan(0.2));
      });

      testWidgets('the named mico theme, ${choice.name}: the title and the arrow stay white', (tester) async {
        AppThemeMode.setForTest(choice);
        Look.apply({themesPalettePoint: 'mico'});
        await pumpPage(tester, const MicoCountryPage(country: _country));
        expect(titleInk(tester), MicoPalette.onBand);
        final arrow = tester.widget<Icon>(find.descendant(of: find.byKey(const ValueKey('mico_country_back')), matching: find.byType(Icon)));
        expect(arrow.color, MicoPalette.onBand);
      });
    }
  });

  group('the home header', () {
    Future<void> pumpHeader(WidgetTester tester) async {
      homeTabs.clear();
      registerAllHomeTabs();
      RoomConfig.audioRoomsEnabled = true;
      final controller = TabController(length: 4, vsync: tester);
      addTearDown(controller.dispose);
      await pumpPage(tester, Scaffold(body: Stack(children: [const ThemeHeader(), SafeArea(child: MicoHeaderBar(controller: controller))])));
    }

    for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
      testWidgets('no theme named, ${choice.name}: the tabs and the search icon read 4.5:1 on the header', (tester) async {
        AppThemeMode.setForTest(choice);
        await pumpHeader(tester);
        final top = headerTop(tester);
        expect(ColorManager.contrastRatio(tabInk(tester, 0), top), greaterThanOrEqualTo(4.5), reason: '${tabInk(tester, 0)} on $top');
        expect(ColorManager.contrastRatio(searchInk(tester), top), greaterThanOrEqualTo(4.5));
        if (choice == ThemeChoice.light) expect(tabInk(tester, 0).computeLuminance(), lessThan(0.2));
      });

      testWidgets('the named mico theme, ${choice.name}: the tabs and the search icon stay white', (tester) async {
        AppThemeMode.setForTest(choice);
        Look.apply({themesPalettePoint: 'mico'});
        await pumpHeader(tester);
        expect(tabInk(tester, 0), MicoPalette.onBand);
        expect(searchInk(tester), MicoPalette.onBand);
      });
    }
  });
}
