import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/room/home_looks/header_looks.dart';
import 'package:general/src/features/room/home_looks/shared/header_look.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_home_page.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_home_page.dart';

// The rooms register the looks of `voice_rooms.header` under the exact text the server declares (Modules/VoiceRooms/feature.json); the
// pictures of each look are the goldens of the three home goldens, drawn through this registry.
void main() {
  setUp(() {
    Look.reset();
    lookRegistry.clear();
    registerRoomsHeaderLooks();
  });
  tearDown(() {
    Look.reset();
    lookRegistry.clear();
  });

  RoomsHeaderLook? headerOf(String? look) {
    Look.apply({if (look != null) 'voice_rooms.header': look});
    return Look.of<RoomsHeaderLook>('voice_rooms.header');
  }

  test('the point and the ids are the text the server declares', () {
    expect(roomsHeaderPoint, 'voice_rooms.header');
    expect([roomsHeaderBarGames, roomsHeaderSlim, roomsHeaderMico, roomsHeaderSnapy, roomsHeaderNuo], ['bar_games', 'slim', 'mico', 'snapy', 'nuo']);
  });

  test('bar_games is the asri header and slim the zujaji one; classic, none and an unknown look answer nothing', () {
    expect(headerOf('bar_games'), same(barGamesHeader));
    expect(headerOf('slim'), same(slimHeader));
    expect(headerOf('mico'), same(micoHeader));
    expect(headerOf('snapy'), same(snapyHeader));
    expect(headerOf('nuo'), same(nuoHeader));
    expect(barGamesHeader, isNot(same(slimHeader)));
    expect(headerOf('classic'), isNull);
    expect(headerOf(null), isNull);
    expect(headerOf('zz_unknown'), isNull);
    expect(lookRegistry.all.where((e) => e.point == 'voice_rooms.header').map((e) => e.look).toSet(), {'bar_games', 'slim', 'mico', 'snapy', 'nuo'});
  });
}
