// The tap on a broadcast card asks the live feature (through the `live.route` place) to start its stream token, with the card's data. With
// the live feature not installed it is a no-op, and a live feature that throws never stops the room from opening.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/room_routes.dart';

void main() {
  tearDown(() => Places.clearPlace('live.route'));

  Map<String, Object?> card() => <String, Object?>{'id': 7, 'name': 'Live', 'cover': 'c.png', 'ownerName': 'O', 'ownerImage': 'o.png'};

  test('live available: the card goes to its early_start, once', () {
    final got = <Map<String, Object?>>[];
    Places.register(
      'live.route',
      PlaceEntry(id: 'route', feature: 'live', data: {'early_start': (Map<String, Object?> c) => got.add(c)}),
    );
    RoomRoutes.startEarlyStream(card());
    expect(got, hasLength(1));
    expect(got.single['id'], 7);
    expect(got.single['name'], 'Live');
  });

  test('live not installed: nothing happens, nothing throws', () {
    expect(() => RoomRoutes.startEarlyStream(card()), returnsNormally);
  });

  test('live installed without early_start (an older entry): nothing happens', () {
    Places.register('live.route', const PlaceEntry(id: 'route', feature: 'live', data: {'stream': '/s', 'page': '/p'}));
    expect(() => RoomRoutes.startEarlyStream(card()), returnsNormally);
  });

  test('the room source calls it only for a live room, inside its own try', () {
    final src = RegExp(r'\} else \{\s*try \{\s*RoomRoutes\.startEarlyStream\(')
        .hasMatch(_manager().replaceAll('\r\n', '\n'));
    expect(src, isTrue);
  });

  navigateWithoutContextDiscardsTest();
}

String _manager() => _read('lib/src/features/room/room_state_manager.dart');

String _read(String path) => File(path).readAsStringSync();

void navigateWithoutContextDiscardsTest() {
  test('no navigator context: the token started at the tap is discarded before the return', () {
    final src = _manager().replaceAll('\r\n', '\n');
    final body = src.substring(src.indexOf('void _navigateToRoomScreen'));
    final guard = body.substring(0, body.indexOf('Navigator.pushNamed'));
    expect(guard, contains("EarlyStreamToken.discard('\${request.roomData.id}')"));
    expect(guard.indexOf('discard'), lessThan(guard.indexOf('return;')));
  });
}
