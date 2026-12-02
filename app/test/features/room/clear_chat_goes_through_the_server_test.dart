import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_wire_routes.dart';
import 'package:general/src/features/room/presentation/rtm_handler/handlers/room_state_message_handler.dart';

/// Review of room-moderator-tools: the tool asked the server about «cleat_chat» (a typo the server did not know, so an admin with the chat power was refused) and cleared
/// every room's chat by publishing a `removeChat` frame itself, which every client obeyed whoever sent it. Now the tool asks about «clear_chat», the server clears (POST
/// rooms/clear-chat, power manage_chat) and sends the frame, and a client obeys only the server's frame. (An old app still publishes the frame itself: a new client
/// ignores that one until the old app is updated.)
void main() {
  test('a removeChat frame is obeyed only when the server sent it', () {
    const fromMember = CategorizedMessage(messageType: 'removeChat', payload: {}, senderIdentity: '42');
    const fromServer = CategorizedMessage(messageType: 'removeChat', payload: {}, fromServer: true);
    expect(acceptsRemoveChat(fromMember), isFalse);
    expect(acceptsRemoveChat(fromServer), isTrue);
  });

  test('the tool asks about clear_chat and no longer publishes the frame itself', () {
    final src = File('lib/src/features/room/presentation/component/buttons/basic_tool/basic_tool_dialog.dart').readAsStringSync();
    expect(src, contains("type: 'clear_chat'"));
    expect(src, isNot(contains('cleat_chat')));
    expect(src, isNot(contains('removeChat')));
    expect(src, contains('RoomClearChat.run('));
  });
}
