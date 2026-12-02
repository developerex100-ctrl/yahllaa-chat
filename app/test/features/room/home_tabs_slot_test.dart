import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/room/room_config.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/components/discover/discover_module.dart';
import 'package:general/src/features/room/home_looks/shared/home_tabs.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/features/room/presentation/home/view/widgets/home_empty_state.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_tabs.dart';
import 'package:general/src/features/live/live_module.dart' show liveHomeTab;
import 'package:general/src/features/room/presentation/home_rooms/rooms_home_tabs.dart' show roomsHomeTab;
import 'home_tabs_registration.dart';

void main() {
  setUp(() {
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = true;
    liveEnabled.value = true;
    ConstantsManager.defaultScreen = '';
  });

  tearDown(() {
    homeTabs.clear();
    AppFeatures.reset();
  });

  test('nothing registered: no tab at all, whatever the panel flags say', () {
    expect(homeTabShown('rooms'), isFalse);
    expect(homeTabShown('live'), isFalse);
    expect(homeTabShown('discover'), isFalse);
    expect(HomeTabs.none, isTrue);
    expect(ThemedHomeTab.count, 0);
    expect(ThemedHomeTab.initial, 0);
  });

  test('each tab comes from its own entry', () {
    registerAllHomeTabs();
    expect(HomeTabs.none, isFalse);
    expect(ThemedHomeTab.count, 4);
    expect(ThemedHomeTab.related, 0);
    expect(ThemedHomeTab.trending, 1);
    expect(ThemedHomeTab.indexOf('live'), 2);
    expect(ThemedHomeTab.discover, 3);
  });

  test('the home registers only Discover: rooms and live come from their modules', () {
    DiscoverModule().registerDependencies(GetIt.instance);
    expect(homeTabs.all.map((e) => e.id), ['discover']);
  });

  test('two features registering one id trips the registry assert', () {
    homeTabs.register(roomsHomeTab);
    expect(
      () => homeTabs.register(HomeTabEntry(
        id: 'rooms',
        order: 10,
        feature: 'live',
        available: () => true,
      )),
      throwsAssertionError,
    );
    // the same entry twice (a module registered twice) is fine
    homeTabs.register(roomsHomeTab);
    expect(homeTabs.all.length, 1);
  });

  test('rooms and live tabs are owned by their feature slugs', () {
    expect(roomsHomeTab.feature, 'voice_rooms');
    expect(liveHomeTab.feature, 'live');
  });

  test('closing a feature on the server removes only its tabs', () {
    registerAllHomeTabs();
    homeFeatureRows(closed: {'voice_rooms'});
    expect(homeTabShown('rooms'), isFalse);
    expect(homeTabShown('live'), isTrue);
    expect(homeTabShown('discover'), isTrue);
    expect(ThemedHomeTab.count, 2);
    expect(ThemedHomeTab.indexOf('live'), 0);
    expect(ThemedHomeTab.discover, 1);

    homeFeatureRows(closed: {'discover', 'live'});
    expect(homeTabShown('live'), isFalse);
    expect(homeTabShown('discover'), isFalse);
    expect(homeTabShown('rooms'), isTrue);
    expect(ThemedHomeTab.count, 2);
    expect(ThemedHomeTab.discover, -1);
    expect(ThemedHomeTab.indexOf('live'), -1);
  });

  test('a server that sends no row for a feature leaves its tab closed (empty base)', () {
    registerAllHomeTabs();
    AppFeatures.reset();
    expect(homeTabShown('rooms'), isFalse);
    expect(homeTabShown('live'), isFalse);
    expect(homeTabShown('discover'), isFalse);
    expect(HomeTabs.none, isTrue);
    // an empty table, as a base server with no feature installed sends it
    AppFeatures.applyFromJson(<String, dynamic>{});
    expect(HomeTabs.none, isTrue);
  });

  test('only the features the server installed get a tab', () {
    registerAllHomeTabs();
    homeFeatureRows(missing: {'live', 'discover'});
    expect(homeTabShown('rooms'), isTrue);
    expect(homeTabShown('live'), isFalse);
    expect(homeTabShown('discover'), isFalse);
    // other slots stay fail-open: no row = open, unchanged
    expect(AppFeatures.isEnabled('live'), isTrue);
    expect(AppFeatures.isInstalledAndOpen('live'), isFalse);
  });

  test('a minimum app version closes the tab on older builds', () {
    registerAllHomeTabs();
    AppFeatures.applyFromJson({
      'voice_rooms': {'enabled': true, 'min_app_version': 500},
    });
    expect(homeTabShown('rooms', appBuild: 100), isFalse);
    expect(homeTabShown('rooms', appBuild: 500), isTrue);
  });

  test('a panel switch can still hide the tab of an open feature', () {
    registerAllHomeTabs();
    liveEnabled.value = false;
    expect(homeTabShown('live'), isFalse);
    RoomConfig.audioRoomsEnabled = false;
    expect(homeTabShown('rooms'), isFalse);
    expect(ThemedHomeTab.count, 1);
    expect(ThemedHomeTab.discover, 0);
  });

  test('the default screen opens Live only when the live tab is there', () {
    registerAllHomeTabs();
    ConstantsManager.defaultScreen = 'live';
    expect(ThemedHomeTab.initial, ThemedHomeTab.indexOf('live'));
    homeFeatureRows(closed: {'live'});
    expect(ThemedHomeTab.initial, ThemedHomeTab.trending);
  });

  testWidgets('empty home keeps the search entry and says what is going on',
      (tester) async {
    var searchOpened = false;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        onGenerateRoute: (settings) {
          if (settings.name == '/search_screen' ||
              settings.name?.contains('search') == true) {
            searchOpened = true;
          }
          return MaterialPageRoute(builder: (_) => const SizedBox());
        },
        home: const Scaffold(body: HomeEmptyState()),
      ),
    ));
    expect(find.byKey(const ValueKey('home_empty_search')), findsOneWidget);
    expect(find.text('Nothing here yet'.tr()), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home_empty_search')));
    await tester.pump();
    expect(searchOpened, isTrue);
  });

  testWidgets('a skin that already has the search button hides ours',
      (tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => const MaterialApp(
        home: Scaffold(body: HomeEmptyState(showSearch: false)),
      ),
    ));
    expect(find.byKey(const ValueKey('home_empty_search')), findsNothing);
  });
}
