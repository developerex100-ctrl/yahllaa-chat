import '../../support/translation_files.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_chat_tabs.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/engine/room_wire_routes.dart';
import 'package:general/src/features/room/engine/shared_wire_routes.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/rtm_handler/room_wire_routes_impl.dart';

/// app#360-5e: the messages every room has, audio or live, are handled by
/// room_core, so the live stream has them without the audio room.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  RoomWireRouteHandler route(String id, {String user = '1'}) =>
      sharedRoomWireRoutes.firstWhere((r) => r.id == id).create(RoomWireContext(
            roomId: '40',
            userModelId: user,
            isHost: false,
            tickerProvider: const TestVSync(),
          ));

  CategorizedMessage msg(String type, Map<String, dynamic> content,
          {bool server = false}) =>
      CategorizedMessage(
        messageType: type,
        payload: {'messageContent': content},
        fromServer: server,
      );

  setUp(() {
    RoomChatTabs.enabled.value = RoomChatTabs.defaultEnabled;
    RoomSession.instance.reset();
  });
  tearDown(() {
    roomWireRoutes.clear();
    RoomSession.instance.reset();
  });

  test('the shared routes claim their types and no two routes share one', () {
    final all = [for (final r in sharedRoomWireRoutes) ...r.types];
    expect(all.toSet(), {
      'chatTabsEnabled', 'banRoom', 'deletedRoom',
      'userEntro', 'unableToEnterRoom', 'banDevice', 'kickVisitorOut',
      'banAdmin',
    });
    expect(all.length, all.toSet().length);
  });

  test('the audio room does not claim what the shared routes already own', () {
    final shared = {for (final r in sharedRoomWireRoutes) ...r.types};
    final room = {for (final r in roomWireRouteTable) ...r.types};
    expect(shared.intersection(room), isEmpty,
        reason: 'each type has exactly one handler');
  });

  test('the owner turning the chat filter row on and off reaches the viewer',
      () {
    final h = route('room_core.state');
    h.handle(msg('chatTabsEnabled', {'value': true}), null);
    expect(RoomChatTabs.enabled.value, isTrue);
    h.handle(msg('chatTabsEnabled', {'value': false}), null);
    expect(RoomChatTabs.enabled.value, isFalse);
  });

  test('a ban or deletion of ANOTHER room does not touch this one', () {
    final h = route('room_core.state');
    expect(
      () => h.handle(msg('banRoom', {'roomId': '999'}), null),
      returnsNormally,
    );
    expect(RoomSession.instance.isExitingRoom, isFalse);
  });

  test('a user event about someone else is ignored', () {
    MyDataModel.fromJson({'id': 5, 'name': 'me'});
    addTearDown(const MyDataModel().clearInstance);
    final h = route('room_core.user', user: '5');
    for (final m in [
      msg('unableToEnterRoom', {'user_id': 77}),
      msg('banDevice', {'userId': 77}),
      msg('kickVisitorOut', {'visitorId': 77, 'duration': 5}),
      msg('banAdmin', {'adminId': 77}),
    ]) {
      expect(() => h.handle(m, null), returnsNormally, reason: m.messageType);
    }
    expect(RoomSession.instance.isExitingRoom, isFalse);
  });

  test('through the real processor: a frame from the wire flips the filter row',
      () async {
    registerSharedRoomWireRoutes();
    final p = RoomMessageProcessor(
      roomId: '40',
      userModelId: '1',
      isHost: false,
      tickerProvider: const TestVSync(),
    )..roomOwnerId = () => 7;
    addTearDown(p.dispose);

    p.onDataMessage({
      'messageContent': {'message': 'chatTabsEnabled', 'value': true}
    }, senderIdentity: 'owner');
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(RoomChatTabs.enabled.value, isTrue);
  });

  test('a live-only build (shared routes, no audio room) still handles them',
      () async {
    roomWireRoutes.clear();
    registerSharedRoomWireRoutes();
    final p = RoomMessageProcessor(
      roomId: '40',
      userModelId: '1',
      isHost: false,
      tickerProvider: const TestVSync(),
    )..roomOwnerId = () => 7;
    addTearDown(p.dispose);

    p.onDataMessage({
      'messageContent': {'message': 'chatTabsEnabled', 'value': true}
    }, senderIdentity: 'owner');
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(RoomChatTabs.enabled.value, isTrue);
  });

  test('registering the shared routes again (a container rebuild) replaces, '
      'never doubles', () async {
    roomWireRoutes.clear();
    registerSharedRoomWireRoutes();
    registerSharedRoomWireRoutes();
    registerSharedRoomWireRoutes();

    expect(roomWireRoutes.all.map((r) => r.id).toList()..sort(), [
      'room_core.state',
      'room_core.user',
    ]);

    // and a frame is handled ONCE
    final p = RoomMessageProcessor(
      roomId: '40',
      userModelId: '1',
      isHost: false,
      tickerProvider: const TestVSync(),
    )..roomOwnerId = () => 7;
    addTearDown(p.dispose);
    var flips = 0;
    RoomChatTabs.enabled.addListener(() => flips++);
    p.onDataMessage({
      'messageContent': {'message': 'chatTabsEnabled', 'value': true}
    }, senderIdentity: 'owner');
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(flips, 1);
  });

  test('every text the shared handlers show exists in all six languages', () {
    final keys = [
      RoomStrings.roomDeleted,
      RoomStrings.bannedForHours,
      RoomStrings.kickedFromRoomForMinutes,
      RoomStrings.youAreRemovedFromRoomAdmins,
    ];
    // English is the key itself; the other five are the translation files.
    for (final lang in AppLanguage.builtIn.map((l) => l.code).where((c) => c != 'en')) {
      final map = translationsOf('$lang')
          as Map<String, dynamic>;
      for (final k in keys) {
        expect(map.containsKey(k), isTrue, reason: '$lang is missing "$k"');
      }
    }
  });
}
