import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/room/home_looks/mico/mico_band.dart';
import 'package:general/src/features/room/home_looks/mico/mico_header_bar.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_page.dart';
import 'package:general/src/features/room/room_config.dart';

import 'home_tabs_registration.dart';

// The mico header against its original in the tego tree (its mico header bar): the tab words on the leading side in one scrollable strip
// 48 high, the active word 21 sp heavy and the others 18 sp, a 3 high bar under each word that is 18 wide under the active one and 0 under
// the others, the search button and the registered actions on the trailing side, 4/8 padding from the edges. Geometry only: the colours are
// panel roles and are not compared with the tego palette.
void main() {
  setUp(() {
    homeTabs.clear();
    registerAllHomeTabs();
    RoomConfig.audioRoomsEnabled = true;
  });
  tearDown(() {
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
  });

  Future<TabController> pump(WidgetTester tester, TextDirection dir, {double scale = 1.0}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = TabController(length: 4, vsync: tester);
    addTearDown(controller.dispose);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: Directionality(textDirection: dir, child: Scaffold(body: SafeArea(child: MicoHeaderBar(controller: controller)))),
      ),
    ));
    await tester.pump();
    return controller;
  }

  TextStyle styleOf(WidgetTester tester, int i) => tester.widget<Text>(find.byKey(ValueKey('mico_tab_$i'))).style!;

  testWidgets('ltr: the words on the leading side, search on the trailing side, the strip 48 high', (tester) async {
    await pump(tester, TextDirection.ltr);
    final first = tester.getRect(find.byKey(const ValueKey('mico_tab_0')));
    final search = tester.getRect(find.descendant(of: find.byKey(const ValueKey('mico_search')), matching: find.byType(MicoArtwork)));
    expect(first.left, lessThan(search.left));
    expect(first.left, closeTo(4 + 12, 1.0), reason: '4 padding + 12 strip padding from the leading edge');
    expect(search.right, lessThan(390 - 8 + 1), reason: '8 from the trailing edge, at most');
    final strip = tester.getSize(find.byType(SingleChildScrollView));
    expect(strip.height, 48);
  });

  testWidgets('rtl mirrors it: the words start on the right, search is on the left', (tester) async {
    await pump(tester, TextDirection.rtl);
    final first = tester.getRect(find.byKey(const ValueKey('mico_tab_0')));
    final search = tester.getRect(find.descendant(of: find.byKey(const ValueKey('mico_search')), matching: find.byType(MicoArtwork)));
    expect(first.right, greaterThan(search.right));
    expect(first.right, closeTo(390 - 16, 1.0));
  });

  testWidgets('the active word is 21 sp and heavy, the others 18 sp; its bar is 18 wide, the others 0; the words keep their order', (tester) async {
    await pump(tester, TextDirection.ltr);
    expect(styleOf(tester, 0).fontSize, 21);
    expect(styleOf(tester, 0).fontWeight, FontWeight.w800);
    for (final i in [1, 2]) {
      expect(styleOf(tester, i).fontSize, 18, reason: 'word $i: 18 sp, the least a word on the band may be (MicoBand.minTextSize)');
      expect(styleOf(tester, i).fontWeight, FontWeight.w700, reason: 'word $i: bold; with 18 sp bold and the halo the idle words keep their ink on the band (WCAG large text is about 18.7 px bold; this header is the owner-approved exception)');
    }
    expect(tester.getSize(find.byKey(const ValueKey('mico_bar_0'))), const Size(18, 3));
    for (final i in [1, 2]) {
      expect(tester.getSize(find.byKey(ValueKey('mico_bar_$i'))).width, 0, reason: 'bar $i');
    }
    final lefts = [for (final i in [0, 1, 2]) tester.getRect(find.byKey(ValueKey('mico_tab_$i'))).left];
    expect(lefts, [...lefts]..sort(), reason: 'ordered along the strip');
  });

  testWidgets('a tap on a word makes it the active one: its bar opens and the other closes', (tester) async {
    final controller = await pump(tester, TextDirection.ltr);
    await tester.tap(find.byKey(const ValueKey('mico_tab_1')));
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    expect(styleOf(tester, 1).fontSize, 21);
    expect(styleOf(tester, 0).fontSize, 18);
    expect(tester.getSize(find.byKey(const ValueKey('mico_bar_1'))).width, 18);
    expect(tester.getSize(find.byKey(const ValueKey('mico_bar_0'))).width, 0);
  });

  testWidgets('the ink is a panel role: the active word and its bar share one colour, the others its weaker form (MicoBand.fadedInk)', (tester) async {
    await pump(tester, TextDirection.ltr);
    final active = styleOf(tester, 0).color!;
    final other = styleOf(tester, 1).color!;
    expect(active, MicoBand.ink);
    expect(other, MicoBand.fadedInk);
    expect(other.toARGB32() & 0x00FFFFFF, active.toARGB32() & 0x00FFFFFF, reason: 'the same ink, only weaker');
    expect(other.a, lessThan(active.a));
    final bar = tester.widget<AnimatedContainer>(find.byKey(const ValueKey('mico_bar_0'))).decoration as BoxDecoration;
    expect(bar.color, active);
  });

  group('the strip when the words do not fit', () {
    Future<TabController> pumpNarrow(WidgetTester tester, TextDirection dir) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final controller = TabController(length: 4, vsync: tester);
      addTearDown(controller.dispose);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Directionality(
            textDirection: dir,
            child: Scaffold(
              body: SafeArea(
                child: HomeTabLabels(
                  labels: const ['Following', 'Most Watched', 'Live broadcasts', 'Discover'],
                  child: Align(alignment: Alignment.topLeft, child: SizedBox(width: 260, child: MicoHeaderBar(controller: controller))),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      return controller;
    }

    Finder mask() => find.byType(ShaderMask);

    Finder fade(String which) => find.byKey(ValueKey('mico_fade_$which'));
    ScrollPosition position(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable).first).position;

    test('the fade is one directional gradient: opaque inside, transparent only at an edge that has more beyond it, 24 wide', () {
      for (final (start, end) in [(false, true), (true, false), (true, true)]) {
        final g = MicoTabFade.gradient(start: start, end: end, width: 240);
        expect(g.begin, AlignmentDirectional.centerStart);
        expect(g.end, AlignmentDirectional.centerEnd);
        expect(g.stops, [0, 24 / 240, 1 - 24 / 240, 1]);
        expect(g.colors.first.a, start ? 0 : 1, reason: 'start $start');
        expect(g.colors[1].a, 1);
        expect(g.colors[2].a, 1);
        expect(g.colors.last.a, end ? 0 : 1, reason: 'end $end');
      }
    });

    testWidgets('at the start only the end edge fades; in the middle both; at the end only the first edge (the first word is not cut hard)', (tester) async {
      await pumpNarrow(tester, TextDirection.ltr);
      expect(tester.widget<ShaderMask>(find.byType(ShaderMask)).blendMode, BlendMode.dstIn);
      expect(fade('_end'), findsOneWidget, reason: 'at the start');
      position(tester).jumpTo(position(tester).maxScrollExtent / 2);
      await tester.pumpAndSettle();
      expect(fade('start_end'), findsOneWidget, reason: 'in the middle');
      position(tester).jumpTo(position(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      expect(fade('start_'), findsOneWidget, reason: 'at the end');
      expect(find.byType(ShaderMask), findsOneWidget);
    });

    testWidgets('rtl: the same, the edges follow the reading direction', (tester) async {
      await pumpNarrow(tester, TextDirection.rtl);
      expect(fade('_end'), findsOneWidget);
      position(tester).jumpTo(position(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      expect(fade('start_'), findsOneWidget);
    });

    testWidgets('a strip that fits has no fade', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final controller = TabController(length: 2, vsync: tester);
      addTearDown(controller.dispose);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: SafeArea(child: HomeTabLabels(labels: const ['A', 'B'], child: MicoHeaderBar(controller: controller))))),
      ));
      await tester.pumpAndSettle();
      expect(mask(), findsNothing);
    });

    testWidgets('the active tab is scrolled into view when the tab changes (ltr and rtl)', (tester) async {
      for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
        final controller = await pumpNarrow(tester, dir);
        final view = tester.getRect(find.byType(MicoHeaderBar));
        controller.animateTo(3);
        await tester.pumpAndSettle();
        final last = tester.getRect(find.byKey(const ValueKey('mico_tab_3')));
        expect(last.left, greaterThanOrEqualTo(view.left - 0.5), reason: '$dir: the last word is inside the strip');
        expect(last.right, lessThanOrEqualTo(view.right + 0.5), reason: '$dir');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('the actions are evenly spaced', () {
    Future<void> pumpActions(WidgetTester tester, {required int extra}) async {
      homeTabs.clear();
      registerAllHomeTabs();
      RoomConfig.audioRoomsEnabled = true;
      for (var i = 0; i < extra; i++) {
        homeActions.register(HomeAction(
          id: 'extra_$i',
          order: 20 + i,
          feature: 'voice_rooms',
          builder: (context) => MicoActionCell(key: ValueKey('mico_extra_$i'), child: Icon(Icons.emoji_events, size: 24.h)),
        ));
      }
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

    tearDown(homeActions.clear);

    /// The box of an action (the cell without its 6 of air each side).
    Rect boxOf(WidgetTester tester, String key) => tester.getRect(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(SizedBox)).first);

    testWidgets('each action is a 36 wide and 44 high box with the picture in its middle, and the centres of neighbouring actions are 48 apart; the last is 8 from the edge', (tester) async {
      await pumpActions(tester, extra: 3);
      final centers = [for (final k in ['mico_search', 'mico_extra_0', 'mico_extra_1', 'mico_extra_2']) boxOf(tester, k).center.dx];
      for (var i = 1; i < centers.length; i++) {
        expect(centers[i] - centers[i - 1], closeTo(48, 0.01), reason: 'between action ${i - 1} and $i');
      }
      expect(centers, orderedEquals([...centers]..sort()), reason: 'search, then the features own actions in their own order');
      expect(centers.last, closeTo(390 - 8 - 24, 0.01), reason: 'the last action ends 8 + 6 from the edge');
      for (final key in ['mico_search', 'mico_extra_2', 'mico_extra_0']) {
        final box = boxOf(tester, key);
        expect(box.size, Size(36, MicoActionCell.touchHeight), reason: '$key: 36 wide, and 44 high so the finger has a target (spec: at least 44)');
      }
      // the live camera is not here: it is the broadcast page's (owner 11-29)
      expect(find.byKey(const ValueKey('mico_start_live')), findsNothing);
      expect(tester.getRect(find.descendant(of: find.byKey(const ValueKey('mico_search')), matching: find.byType(MicoArtwork))).center.dx, closeTo(centers[0], 0.5));
    });

    testWidgets('the REAL ranking action draws the trophy at the same 30 as the camera and the magnifier (the owner: "the trophy is very small"), 48 from its neighbours', (tester) async {
      homeTabs.clear();
      registerAllHomeTabs();
      RoomConfig.audioRoomsEnabled = true;
      homeActions.register(rankingHomeAction);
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
      Rect picture(String key) => tester.getRect(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Image)).last);
      final trophy = picture('mico_ranking');
      final search = tester.getRect(find.descendant(of: find.byKey(const ValueKey('mico_search')), matching: find.byType(Image)).last);
      expect(trophy.size, const Size(30, 30), reason: 'the trophy is as big as the magnifier');
      expect(search.size, const Size(30, 30));
      expect(trophy.center.dx - search.center.dx, closeTo(48, 0.5));
    });

    testWidgets('the tab strip ends before the first action and never touches it, however many actions there are', (tester) async {
      await pumpActions(tester, extra: 3);
      final strip = tester.getRect(find.byType(SingleChildScrollView));
      final search = boxOf(tester, 'mico_search');
      expect(search.left - strip.right, greaterThanOrEqualTo(12 - 0.01), reason: 'at least the 12 of gap');
    });
  });
}
