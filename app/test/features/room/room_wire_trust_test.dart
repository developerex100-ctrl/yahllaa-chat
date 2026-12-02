import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/charizma/presentation/charisma_places.dart' show charismaWireRoute;
import 'package:general/src/features/music/music_media_sync.dart' show musicWireHandlers;
import 'package:general/src/features/room/engine/room_frame_trust.dart';
import 'package:general/src/features/room/engine/shared_wire_routes.dart' show sharedRoomWireRoutes;
import 'package:general/src/features/room/room_scene.dart' show FrameSource;
import 'package:general/src/features/room_cinema/room_cinema_places.dart' show roomCinemaWireRoute;
import 'package:general/src/features/room_pk/room_pk_places.dart' show roomPkWireRoute;
import 'package:general/src/features/special_message/presentation/special_message_wire.dart' show specialMessageWireRoute;

/// Review (11-27): every member of a room can publish data frames, and the kit takes some of them from anybody. The frames of the room's own wire that remove a person
/// (banDevice logs him out and deletes his token, kickVisitorOut, banAdmin, banRoom, deletedRoom), that start or stop a PK, the charisma round, a video or the music, or
/// show a special message, were obeyed whoever published them. Each route now says who may publish each type; the room drops the frame of anybody else before its handler.
void main() {
  const owner = '10';
  bool isAdmin(String id) => id == '20';

  bool allowed(FrameSource? source, {bool fromServer = false, String? sender}) =>
      roomFrameAllowed(source, fromServer: fromServer, senderId: sender, ownerId: owner, isAdmin: isAdmin);

  group('who a source lets through', () {
    test('server: the backend only (the owner and an admin are not it)', () {
      expect(allowed(FrameSource.server, fromServer: true), isTrue);
      for (final who in ['10', '20', '30', null]) {
        expect(allowed(FrameSource.server, sender: who), isFalse, reason: '$who');
      }
    });

    test('owner: the backend or the owner', () {
      expect(allowed(FrameSource.owner, fromServer: true), isTrue);
      expect(allowed(FrameSource.owner, sender: '10'), isTrue);
      expect(allowed(FrameSource.owner, sender: '20'), isFalse);
      expect(allowed(FrameSource.owner, sender: '30'), isFalse);
    });

    test('moderator: the backend, the owner or an admin the server named', () {
      expect(allowed(FrameSource.moderator, fromServer: true), isTrue);
      expect(allowed(FrameSource.moderator, sender: '10'), isTrue);
      expect(allowed(FrameSource.moderator, sender: '20'), isTrue);
      expect(allowed(FrameSource.moderator, sender: '30'), isFalse);
      expect(allowed(FrameSource.moderator), isFalse);
    });

    test('no policy: anyone (a member\'s own cosmetic frame)', () {
      expect(allowed(null, sender: '30'), isTrue);
    });
  });

  group('the shared routes of the room', () {
    final state = sharedRoomWireRoutes.firstWhere((r) => r.id == 'room_core.state').sources;
    final user = sharedRoomWireRoutes.firstWhere((r) => r.id == 'room_core.user').sources;

    test('banRoom and deletedRoom are the backend\'s, and the chat filter row is the owner\'s', () {
      expect(state['banRoom'], FrameSource.server);
      expect(state['deletedRoom'], FrameSource.server);
      expect(state['chatTabsEnabled'], FrameSource.owner);
    });

    test('banDevice, kickVisitorOut and banAdmin are the backend\'s', () {
      expect(user['banDevice'], FrameSource.server);
      expect(user['kickVisitorOut'], FrameSource.server);
      expect(user['banAdmin'], FrameSource.server);
    });

    test('a member\'s banDevice for a victim, or deletedRoom, is dropped; the same frame from the backend passes', () {
      for (final type in ['banDevice', 'deletedRoom', 'kickVisitorOut', 'banAdmin', 'banRoom']) {
        final source = state[type] ?? user[type];
        expect(allowed(source, sender: '30'), isFalse, reason: '$type from a member');
        expect(allowed(source, sender: '20'), isFalse, reason: '$type from an admin');
        expect(allowed(source, fromServer: true), isTrue, reason: '$type from the backend');
      }
    });

    test('unableToEnterRoom: a message from an ordinary member is dropped; the backend, the owner and an admin the server named pass', () {
      final source = user['unableToEnterRoom'];
      expect(source, FrameSource.moderator);
      expect(allowed(source, sender: '30'), isFalse);
      expect(allowed(source, sender: '40'), isFalse);
      expect(allowed(source, sender: '10'), isTrue);
      expect(allowed(source, sender: '20'), isTrue);
      expect(allowed(source, fromServer: true), isTrue);
    });

    test('an entrance is the backend\'s or the entering person\'s own, and a deleted room must be this room', () {
      final src = File('lib/src/features/room/engine/shared_wire_routes.dart').readAsStringSync();
      expect(src, contains("msg.senderIdentity != (result[messageContent]?['userId']?.toString() ?? '')"));
      expect(src, contains("result[messageContent]?['roomId']?.toString() != roomId"));
    });
  });

  group('the routes of the features', () {
    test('the charisma round is the backend\'s', () {
      expect(charismaWireRoute.sources.keys.toSet(), charismaWireRoute.types);
      expect(charismaWireRoute.sources.values.toSet(), {FrameSource.server});
    });

    test('the PK is the backend\'s', () {
      expect(roomPkWireRoute.sources.keys.toSet(), roomPkWireRoute.types);
      expect(roomPkWireRoute.sources.values.toSet(), {FrameSource.server});
    });

    test('a special message is the backend\'s', () {
      expect(specialMessageWireRoute.sources.keys.toSet(), specialMessageWireRoute.types);
      expect(specialMessageWireRoute.sources.values.toSet(), {FrameSource.server});
    });

    test('the cinema is the owner\'s or an admin the server named', () {
      expect(roomCinemaWireRoute.sources.keys.toSet(), roomCinemaWireRoute.types);
      expect(roomCinemaWireRoute.sources.values.toSet(), {FrameSource.moderator});
    });

    test('the shared music is the owner\'s or an admin the server named', () {
      expect(musicWireHandlers.map((h) => h.id).toSet(), {'musicSync', 'playMusicForOneUser', 'destroyMusic'});
      expect(musicWireHandlers.map((h) => h.source).toSet(), {FrameSource.moderator});
    });
  });

  test('the processor drops a frame whose publisher the route does not allow, before its handler (routes and wire handlers)', () {
    final src = File('lib/src/features/room/engine/room_message_processor.dart').readAsStringSync();
    expect(src, contains("if (!roomFrameAllowed(_sources['\$msg'], fromServer: raw.fromServer, senderId: raw.senderIdentity)) continue;"));
    expect(src, contains('if (wire != null && !roomFrameAllowed(wire.source, fromServer: raw.fromServer, senderId: raw.senderIdentity)) continue;'));
    expect(src, contains('_sources.addAll(route.sources);'));
  });
}
