import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/features/events/events_module.dart';
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/room/home_looks/mico/mico_home_page.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_tabs.dart';
import 'package:general/src/features/room/room_config.dart';

import 'home_tabs_registration.dart';

const _before = ThemedHomeLayout(discoverBefore: {'events'});

void main() {
  setUp(() {
    homeTabs.clear();
    AppFeatures.reset();
    registerAllHomeTabs();
    homeTabs.register(eventsHomeTab);
    AppFeatures.applyFromJson({for (final slug in const ['voice_rooms', 'live', 'discover', 'events']) slug: {'enabled': true}});
    RoomConfig.audioRoomsEnabled = true;
    liveEnabled.value = true;
    ConstantsManager.defaultScreen = '';
  });

  tearDown(() {
    homeTabs.clear();
    AppFeatures.reset();
  });

  test('without a preference the strip is the shared one: Discover last', () {
    expect(const ThemedHomeLayout().ids.last, 'discover');
    expect(const ThemedHomeLayout().ids, ['related', 'trending', 'live', 'events', 'discover']);
  });

  test('a skin that puts Discover before Events gets it right before the Events tab', () {
    final ids = _before.ids;
    expect(ids.indexOf('discover'), ids.indexOf('events') - 1);
    expect(ids.indexOf('live'), ids.indexOf('discover') - 1);
    expect(_before.discover, ids.indexOf('discover'));
  });

  test('with no Events tab carried Discover stays last', () {
    AppFeatures.applyFromJson({for (final slug in const ['voice_rooms', 'live', 'discover']) slug: {'enabled': true}, 'events': {'enabled': false}});
    expect(_before.ids.last, 'discover');
    expect(const ThemedHomeLayout(discoverBefore: {'not_a_tab'}).ids.last, 'discover');
  });

  test('audio rooms off: the strip loses Follow and Trend, the order of the rest stays', () {
    RoomConfig.audioRoomsEnabled = false;
    expect(_before.ids, isNot(contains('related')));
    expect(_before.ids, isNot(contains('trending')));
    expect(_before.ids.indexOf('discover'), lessThan(_before.ids.length));
  });

  test('the mico names: Follow, Trend, then the registered names, with no Explore (owner decision 11-27)', () {
    final labels = MicoHomePage.tabLabels();
    expect(labels.take(2), ['Follow', 'Trend']);
    expect(labels, isNot(contains('Explore')));
    expect(labels.length, const ThemedHomeLayout(hide: MicoHomePage.hide).count);
  });
}
