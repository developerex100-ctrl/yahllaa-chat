import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/services/notification/notification_service.dart';
import 'package:general/src/features/chats/chats_module.dart';
import 'package:general/src/features/chats/chats_routes.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/domain/group_chat_parameter.dart';
import 'package:get_it/get_it.dart';

import 'push_wire_fixtures.dart';

/// A person taps the alert of a message and the conversation opens. The app in the background (`onMessageOpenedApp`) and the app
/// closed (`getInitialMessage`, after the readiness gate) both hand the `data` of the FCM message to `RemoteNotificationModel.fromJson`
/// and then to `openMessageHandler`, so that is where these start: with the `data` exactly as the server sends it
/// (`push_wire_fixtures.dart`), for the private chat, a group and a channel, with one token and with several.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final opened = <RouteSettings>[];

  setUp(() {
    opened.clear();
    notificationRoutes.clear();
    ChatsModule().registerDependencies(GetIt.asNewInstance());
  });

  tearDown(notificationRoutes.clear);

  Future<void> tapOnTheAlert(WidgetTester tester, Map<String, String> wire) async {
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navKey,
      home: const Scaffold(body: Text('where the person was')),
      onGenerateRoute: (settings) {
        opened.add(settings);
        return MaterialPageRoute<void>(settings: settings, builder: (_) => Scaffold(body: Text('screen ${settings.name}')));
      },
    ));
    await NotificationService().openMessageHandler(RemoteNotificationModel.fromJson(Map<String, dynamic>.of(wire)));
    await tester.pumpAndSettle();
  }

  group('the private chat', () {
    testWidgets('a message for one person opens the chat with the sender, in the room the message is in', (tester) async {
      await tapOnTheAlert(tester, directMessageWire);

      expect(opened.map((s) => s.name), [ChatsRoutes.messages]);
      final params = opened.single.arguments as MessagesParameter;
      expect([params.userId, params.name, params.image, params.hasColorName, params.conversationId], ['1', 'Sama', '', false, 5]);
    });
  });

  group('a group', () {
    testWidgets('a message for one member opens the group by its own number, not by the number of its room', (tester) async {
      await tapOnTheAlert(tester, groupMessageToOneWire);

      expect(opened.map((s) => s.name), [ChatsRoutes.groupChatDetailScreen]);
      final params = opened.single.arguments as GroupChatParameter;
      expect([params.groupId, params.chatRoomId], [7, 12]);
    });

    testWidgets('a message for several members opens the same group', (tester) async {
      await tapOnTheAlert(tester, groupMessageToManyWire);

      expect(opened.map((s) => s.name), [ChatsRoutes.groupChatDetailScreen]);
      final params = opened.single.arguments as GroupChatParameter;
      expect([params.groupId, params.chatRoomId], [7, 12]);
    });
  });

  group('a channel', () {
    testWidgets('a message for one follower opens the channel by its own number, not by the number of its room', (tester) async {
      await tapOnTheAlert(tester, channelMessageToOneWire);

      expect(opened.map((s) => s.name), [ChatsRoutes.channelChatDetailScreen]);
      final params = opened.single.arguments as GroupChatParameter;
      expect([params.groupId, params.chatRoomId], [3, 34]);
    });

    testWidgets('a message for several followers opens the same channel', (tester) async {
      await tapOnTheAlert(tester, channelMessageToManyWire);

      expect(opened.map((s) => s.name), [ChatsRoutes.channelChatDetailScreen]);
      final params = opened.single.arguments as GroupChatParameter;
      expect([params.groupId, params.chatRoomId], [3, 34]);
    });
  });

  test('the chat registers the route of each of the three alerts', () {
    expect(
      notificationRoutes.visible().map((r) => r.id),
      containsAll(['chat-message', 'chat-group-message', 'chat-channel-message']),
    );
  });

  testWidgets('an alert that names only the kind of the message (a server before the rooms were named) opens nothing', (tester) async {
    await tapOnTheAlert(tester, aKindOfMessageWire);

    expect(opened, isEmpty);
    expect(find.text('where the person was'), findsOneWidget);
  });
}
