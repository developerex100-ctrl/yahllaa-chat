// #252 — "can't enter the live from a WhatsApp share".
//
// `shareRoomLink` built `<domain>/deeplink?data=<base64url(JSON envelope)>`
// with `path: "room"`. `DynamicLinkHandler` opens rooms only for the
// `room_<...>` form, and no feature handler claimed `path == "room"`, so the
// app came to the front and nothing happened. Reproduced on the demo phone
// (build 60): `am start -d <that link>` delivered the intent to app_links and
// no room opened.
//
// Pinned both ways: new shares use the `room_` form, and links already sent
// with the old envelope are claimed by the room feature.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/deep_link_handler.dart';
import 'package:general/src/features/room/engine/room_share_dialog.dart';
import 'package:general/src/features/room/room_deep_link_handler.dart';
import 'package:general/src/features/room/room_module.dart';

/// The bytes the old `shareRoomLink` put on the wire (same keys, same order).
String _legacyEnvelopePayload(String roomId) => base64UrlEncode(utf8.encode(
      jsonEncode({
        'type': 'room',
        'id': roomId,
        'description': 'my live',
        'url': 'rooms/cover.webp',
        'path': 'room',
        'user': {'id': 7, 'name': 'host', 'profileUrl': ''},
      }),
    ));

/// The envelope link as `DynamicLinkHandler` dispatches it on its second pass.
DeepLink _envelopeLink(String payload) => DeepLink(
      uri: Uri.parse('https://brand-a.example/deeplink?data=$payload'),
      payload: payload,
      envelope: jsonDecode(utf8.decode(base64Url.decode(payload)))
          as Map<String, dynamic>,
    );

void main() {
  group('a new room share link', () {
    test('uses the room_ form DynamicLinkHandler opens directly', () async {
      final uri = Uri.parse(await roomShareLink('40'));
      final payload = uri.queryParameters['data']!;

      expect(uri.path, '/deeplink');
      expect(payload, startsWith('room_'));
      // The exact decode DynamicLinkHandler._handleLinkData runs for room_.
      final decoded = jsonDecode(utf8.decode(base64Url.decode(payload.substring(5))));
      expect(decoded, '40');
    });
  });

  group('links already shared with the old envelope', () {
    test('are claimed by the room handler, which reads the room id', () {
      final link = _envelopeLink(_legacyEnvelopePayload('40'));

      expect(const RoomDeepLinkHandler().canHandle(link), isTrue);
      expect(RoomDeepLinkHandler.roomIdOf(link), '40');
    });

    test('the prefix pass (no envelope yet) does not claim them', () {
      final payload = _legacyEnvelopePayload('40');
      final link = DeepLink(
        uri: Uri.parse('https://brand-a.example/deeplink?data=$payload'),
        payload: payload,
      );

      expect(const RoomDeepLinkHandler().canHandle(link), isFalse);
    });

    test('moment envelopes and junk ids are left alone', () {
      final moment = DeepLink(
        uri: Uri.parse('https://x.test/deeplink'),
        payload: 'x',
        envelope: const {'path': 'moment', 'id': '40'},
      );
      final junk = DeepLink(
        uri: Uri.parse('https://x.test/deeplink'),
        payload: 'x',
        envelope: const {'path': 'room', 'id': 'abc'},
      );

      expect(const RoomDeepLinkHandler().canHandle(moment), isFalse);
      expect(const RoomDeepLinkHandler().canHandle(junk), isFalse);
    });

    test('the room module publishes the handler', () {
      expect(
        RoomModule().deepLinkHandlers.whereType<RoomDeepLinkHandler>(),
        hasLength(1),
      );
    });
  });
}
