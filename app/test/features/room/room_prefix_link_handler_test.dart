import 'package:general/src/features/room/room_routes.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/deep_link_handler.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/room_prefix_link_handler.dart';

DeepLink _link(String payload) => DeepLink(uri: Uri.parse('https://x/deeplink?data=$payload'), payload: payload);

void main() {
  tearDown(Places.clear);

  test('only the room_ prefix is claimed', () {
    const h = RoomPrefixLinkHandler();
    final id = base64Url.encode(utf8.encode(jsonEncode('7')));
    expect(h.canHandle(_link('room_$id')), isTrue);
    expect(h.canHandle(_link('reel_$id')), isFalse);
    expect(h.canHandle(_link(id)), isFalse);
  });

  testWidgets('outside a room the link pushes the room handler with the id', (t) async {
    Object? pushedArgs;
    String? pushedName;
    await t.pumpWidget(MaterialApp(
      home: Builder(builder: (c) => TextButton(
            onPressed: () => const RoomPrefixLinkHandler().handle(c, _link('room_${base64Url.encode(utf8.encode(jsonEncode('42')))}')),
            child: const Text('go'),
          )),
      onGenerateRoute: (s) {
        pushedName = s.name;
        pushedArgs = s.arguments;
        return MaterialPageRoute(settings: s, builder: (_) => const SizedBox());
      },
    ));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(pushedName, RoomRoutes.roomHandlerScreen);
    expect(pushedArgs, '42');
  });
}
