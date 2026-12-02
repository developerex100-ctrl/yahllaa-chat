import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/room/home_looks/chip_filters/chip_filters_home_page.dart';
import 'package:general/src/features/room/home_looks/header_tabs/header_tabs_home_page.dart';
import 'package:general/src/features/room/home_looks/home_looks.dart';
import 'package:general/src/features/room/home_looks/mico/mico_home_page.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_home_page.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_home_page.dart';
import 'package:general/src/features/room/presentation/home/room_home_nav_tab.dart';
import 'package:general/src/features/room/presentation/home/view/home_page.dart';

// The rooms register the looks of `voice_rooms.home` under the exact text the server declares (Modules/VoiceRooms/feature.json); the
// pictures of each look are the goldens of home_old_clients_golden_test and its two siblings, drawn through this registry.
void main() {
  setUp(() {
    Look.reset();
    lookRegistry.clear();
    registerRoomsHomeLooks();
  });
  tearDown(() {
    Look.reset();
    lookRegistry.clear();
  });

  Widget? pageOf(String? look) {
    Look.apply({if (look != null) 'voice_rooms.home': look});
    return Look.of<RoomsHomeLook>('voice_rooms.home')?.call();
  }

  test('the point and the ids are the text the server declares', () {
    expect(roomsHomePoint, 'voice_rooms.home');
    expect([roomsHomeStickyTabs, roomsHomeHeaderTabs, roomsHomeChipFilters, roomsHomeMico, roomsHomeSnapy, roomsHomeNuo], ['sticky_tabs', 'header_tabs', 'chip_filters', 'mico', 'snapy', 'nuo']);
  });

  test('each declared look draws its own page; classic, none and an unknown look answer nothing (the rooms draw their default)', () {
    expect(pageOf('sticky_tabs'), isA<HomePage>().having((p) => p.sticky, 'sticky', isTrue));
    expect(pageOf('header_tabs'), isA<HeaderTabsHomePage>());
    expect(pageOf('chip_filters'), isA<ChipFiltersHomePage>());
    expect(pageOf('mico'), isA<MicoHomePage>());
    expect(pageOf('snapy'), isA<SnapyHomePage>());
    expect(pageOf('nuo'), isA<NuoHomePage>());
    expect(pageOf('classic'), isNull);
    expect(pageOf(null), isNull);
    expect(pageOf('zz_unknown'), isNull);
  });

  test('exactly the six looks are registered for the point', () {
    expect(lookRegistry.all.where((e) => e.point == 'voice_rooms.home').map((e) => e.look).toSet(), {'sticky_tabs', 'header_tabs', 'chip_filters', 'mico', 'snapy', 'nuo'});
  });

  test('no screen picks the home through the old path: no body style token, no home.layout place, the themed shell builds no home', () {
    for (final f in Directory('lib/src').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      expect(src.contains('HomeBodyStyle'), isFalse, reason: f.path);
      expect(src.contains("'home.layout'"), isFalse, reason: f.path);
      expect(src.contains('buildHome'), isFalse, reason: f.path);
    }
  });

  test('the rooms tab of the bar draws the page through the look', () {
    expect(roomHomeNavTab.pageBuilder(_FakeContext()), isA<RoomsHomeLooked>());
  });
}

class _FakeContext implements BuildContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
