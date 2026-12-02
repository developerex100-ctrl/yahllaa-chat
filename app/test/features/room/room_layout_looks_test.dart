import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/room/app_room_spec.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_room_spec.dart';
import 'package:general/src/features/room/room_layout_looks.dart';

// The layout and the seat size of the room page are the values of the look chosen for voice_rooms.room_layout: classic (the base values) or
// mico (visitors on chairs, the name under the avatar, seats at 0.75, name step 1). The old carrier (AppTheme.looks['room']) is gone.
void main() {
  setUp(() {
    Look.reset();
    lookRegistry.clear();
    registerRoomLayoutLooks();
  });
  tearDown(() {
    Look.reset();
    lookRegistry.clear();
  });

  AppRoomSpec specOf(String? look) {
    Look.apply({if (look != null) 'voice_rooms.room_layout': look});
    return roomLayoutSpec();
  }

  test('the point and the id are the text the server declares', () {
    expect(roomsLayoutPoint, 'voice_rooms.room_layout');
    expect(roomsLayoutMico, 'mico');
  });

  test('mico carries its four values; classic, none and an unknown look are the base ones', () {
    final mico = specOf('mico');
    expect(mico.visitorsOnChairs, isTrue);
    expect(mico.seatNameThenCharisma, isTrue);
    expect(mico.seatScale, 0.75);
    expect(mico.seatNameFontStep, 1);
    expect(mico.seatRoles, isFalse, reason: 'the mico seat is not changed');
    for (final other in ['classic', null, 'zz_unknown']) {
      final base = specOf(other);
      expect(base.visitorsOnChairs, isFalse, reason: '$other');
      // no look (or classic) is the party seat now: name, then charisma, with the owner's and admin's marks; the other values are the base's
      expect(base.seatNameThenCharisma, isTrue, reason: '$other');
      expect(base.seatRoles, isTrue, reason: '$other');
      expect(base.seatScale, 1.0, reason: '$other');
      expect(base.seatNameFontStep, const AppRoomSpec().seatNameFontStep, reason: '$other');
    }
    expect(lookRegistry.all.where((e) => e.point == 'voice_rooms.room_layout').map((e) => e.look).toSet(), {'mico'});
  });

  test('the seat reads the chosen layout (outside the art modes): mico gives the mico values, none the base ones', () {
    Look.apply({'voice_rooms.room_layout': 'mico'});
    expect(seatRoomSpec().seatScale, 0.75);
    expect(seatRoomSpec().seatNameThenCharisma, isTrue);
    Look.apply({});
    expect(seatRoomSpec().seatScale, 1.0);
  });

  test('the readers ask the look, not the theme: no file reads the old carrier', () {
    for (final f in Directory('lib/src').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      expect(src.contains('roomLookKey'), isFalse, reason: f.path);
      expect(src.contains('currentTheme.room'), isFalse, reason: f.path);
    }
  });
}
