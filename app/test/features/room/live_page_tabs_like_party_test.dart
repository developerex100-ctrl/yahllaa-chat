import 'dart:io';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, ThemeChoice, di;
import 'package:general/src/features/live/data/live_country_count.dart';
import 'package:general/src/features/live/data/live_room_api.dart';
import 'package:general/src/features/live/engine/models/stream_model.dart';
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/live/live_slice.dart' show LiveSlice;
import 'package:general/src/features/live/live_start_home_action.dart';
import 'package:general/src/features/live/presentation/home/live_country_list.dart' show LiveCountryList;
import 'package:general/src/features/live/presentation/home/live_page.dart';
import 'package:general/src/features/live/presentation/widgets/start_live_icon.dart';
import 'package:general/src/features/room/home_looks/header_looks.dart';
import 'package:general/src/features/room/home_looks/mico/mico_header_bar.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_header_bar.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_page.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_header_bar.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:hive/hive.dart';

import '../../support/translation_files.dart';

class _Api extends Fake implements LiveRoomApi {
  @override
  ResultFuture<BaseResponse<List<LiveCountryCount>>> countries() async => Right(BaseResponse<List<LiveCountryCount>>(success: true, message: '', data: const []));

  @override
  ResultFuture<BaseResponse<List<StreamModel>>> slice(LiveSlice slice, {int page = 1, int? countryId, int perPage = 30}) async =>
      Right(BaseResponse<List<StreamModel>>(success: true, message: '', data: const []));
}

// Owner 11-29 (items 160 and 167): the broadcast page has no title ("Live" is the bar's icon), its tabs are the party page's tabs of the same theme (the same size, weight, ink and place), the
// coloured camera is beside them (and not on the party page), and "Global" is a button at the end that opens the countries.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_live_page_tabs');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() async {
    registerThemePalettes();
    AppThemeMode.setForTest(ThemeChoice.light);
    registerRoomsHeaderLooks();
    Places.register(roomsPageTabsPlace, roomsPageTabsEntry());
    di.registerSingleton<LiveRoomApi>(_Api());
    liveEnabled.value = true;
    homeActions.register(liveStartHomeAction);
  });

  tearDown(() async {
    liveEnabled.value = false;
    AppThemeMode.setForTest(null);
    homeActions.clear();
    Places.clear();
    lookRegistry.clear();
    AppFeatures.reset();
    Look.reset();
    await di.reset();
  });

  final looks = <String, Widget Function(TabController)>{
    'mico': (c) => MicoHeaderBar(controller: c),
    'snapy': (c) => SnapyHeaderBar(controller: c),
    'nuo': (c) => NuoHeaderBar(controller: c),
  };

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
  }

  Widget app(Widget home) => ScreenUtilInit(designSize: const Size(390, 844), builder: (_, __) => MaterialApp(home: home));

  for (final entry in looks.entries) {
    final name = entry.key;
    group(name, () {
      setUp(() => Look.apply({themesPalettePoint: name, roomsHeaderPoint: name}));

      Future<void> pumpLive(WidgetTester t) async {
        phone(t);
        await t.pumpWidget(app(const LivePage()));
        await t.pump();
        await t.pump();
      }

      Future<void> pumpParty(WidgetTester t) async {
        phone(t);
        final controller = TabController(length: 2, vsync: t);
        addTearDown(controller.dispose);
        await t.pumpWidget(app(HomeTabLabels(labels: const ['Follow', 'Trend'], child: Scaffold(body: SafeArea(child: entry.value(controller))))));
        await t.pump();
      }

      testWidgets('no title: the word Live is not on the page, and the bar has no title', (t) async {
        await pumpLive(t);
        expect(find.text('Live'), findsNothing);
        expect(t.widget<AppBar>(find.byType(AppBar)).title, isNull);
      });

      testWidgets("Follow and Trend are the party page's tab strip: the same size, weight, ink, place and bar under the active one", (t) async {
        await pumpParty(t);
        final party = [for (final i in [0, 1]) t.widget<Text>(find.byKey(ValueKey('mico_tab_$i'))).style!];
        final partyAt = [for (final i in [0, 1]) t.getTopLeft(find.byKey(ValueKey('mico_tab_$i')))];
        final partyBar = t.getRect(find.byKey(const ValueKey('mico_bar_0')));
        await pumpLive(t);
        expect(find.byKey(const ValueKey('mico_tab_2')), findsNothing, reason: 'two tabs: Global is a button, not a tab');
        for (final i in [0, 1]) {
          final style = t.widget<Text>(find.byKey(ValueKey('mico_tab_$i'))).style!;
          expect(style.fontSize, party[i].fontSize, reason: 'tab $i: the size');
          expect(style.fontWeight, party[i].fontWeight, reason: 'tab $i: the weight');
          expect(style.color, party[i].color, reason: 'tab $i: the ink');
          expect(t.getTopLeft(find.byKey(ValueKey('mico_tab_$i'))).dy, closeTo(partyAt[i].dy, 0.5), reason: 'tab $i: the height on the page');
        }
        expect(t.getRect(find.byKey(const ValueKey('mico_bar_0'))).size, partyBar.size, reason: 'the bar under the active tab');
        expect(find.text('Follow'), findsOneWidget);
        expect(find.text('Trend'), findsOneWidget);
      });

      testWidgets('the coloured camera is beside the tabs on the broadcast page and is not on the party page', (t) async {
        await pumpParty(t);
        expect(find.byType(StartLiveIcon), findsNothing, reason: 'the party header never draws the camera');
        expect(find.byIcon(Icons.videocam_rounded), findsNothing);
        await pumpLive(t);
        final camera = find.byType(StartLiveIcon);
        expect(camera, findsOneWidget);
        expect(t.widget<StartLiveIcon>(camera).alwaysColored, isTrue);
        final strip = t.getRect(find.byKey(const ValueKey('mico_tab_0')));
        expect(t.getCenter(camera).dy, closeTo(strip.center.dy, 24), reason: 'on the same row as the tabs');
        expect(t.getCenter(camera).dx, greaterThan(strip.right), reason: 'beside the tabs, after them');
      });

      testWidgets('Arabic, right to left: the server texts Follow, Trend and Global, the tabs on the right, the camera and Global towards the left edge', (t) async {
        final repo = Platform.environment['I18N_SERVER_REPO'] ?? 'E:/New projects/MeowLive_new/_wt/medhat-srv';
        Localization.load(const Locale('ar'), translations: Translations(translationsOf('ar', serverRepo: repo)));
        addTearDown(() => Localization.load(const Locale('en'), translations: Translations(const <String, dynamic>{})));
        phone(t);
        await t.pumpWidget(ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!), home: const LivePage()),
        ));
        await t.pump();
        await t.pump();
        expect(find.text('متابعة'), findsOneWidget, reason: 'Follow in Arabic');
        expect(find.text('الرائج'), findsOneWidget, reason: 'Trend in Arabic');
        expect(find.text('عالمي'), findsOneWidget, reason: 'Global in Arabic');
        expect(find.text('Follow'), findsNothing);
        final follow = t.getCenter(find.byKey(const ValueKey('mico_tab_0'))).dx;
        final trend = t.getCenter(find.byKey(const ValueKey('mico_tab_1'))).dx;
        final camera = t.getCenter(find.byType(StartLiveIcon)).dx;
        final global = t.getCenter(find.byKey(const ValueKey('live_global'))).dx;
        expect(follow, greaterThan(trend), reason: 'the first tab is on the right');
        expect(camera, lessThan(trend), reason: 'the camera is after the tabs, towards the left');
        expect(global, lessThan(camera), reason: 'Global is at the left end');
        expect(t.getRect(find.byKey(const ValueKey('live_global'))).left, lessThan(80), reason: 'Global is at the left edge');
      });

      testWidgets('Global is at the end of the row, after the camera, and opens the countries', (t) async {
        await pumpLive(t);
        final global = find.byKey(const ValueKey('live_global'));
        expect(global, findsOneWidget);
        expect(t.getCenter(global).dx, greaterThan(t.getCenter(find.byType(StartLiveIcon)).dx));
        await t.tap(global);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byType(LiveCountryList), findsOneWidget, reason: 'the list of countries is open');
      });
    });
  }

  testWidgets('with no theme row (the default look) the page still has no title, two tabs, the camera and Global', (t) async {
    phone(t);
    await t.pumpWidget(app(const LivePage()));
    await t.pump();
    await t.pump();
    expect(find.text('Live'), findsNothing);
    expect(find.text('Follow'), findsOneWidget);
    expect(find.text('Trend'), findsOneWidget);
    expect(find.byType(StartLiveIcon), findsOneWidget);
    expect(find.byKey(const ValueKey('live_global')), findsOneWidget);
  });

  test('the place name is the same text on both sides', () {
    expect(roomsPageTabsPlace, livePageTabsPlace);
  });
}
