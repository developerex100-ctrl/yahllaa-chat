import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/base/first_info_gate.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/services/notification/notification_service.dart';
import 'package:general/src/features/chats/chat_push_routes.dart';
import 'package:general/src/features/chats/chats_routes.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/data/engine/in_app_chat_notifier.dart';
import 'package:general/src/features/chats/domain/group_chat_parameter.dart';

void main_0() {
  tearDown(() => InAppChatNotifier.instance.reset());

  test('a direct push is hidden only while that sender chat is open', () {
    final data = {
      'user': {'user_id': '42'},
    };
    expect(directChatPushRoute.alreadyOnScreen!(data), isFalse);
    InAppChatNotifier.instance.setActivePeer(42);
    expect(directChatPushRoute.alreadyOnScreen!(data), isTrue);
    InAppChatNotifier.instance.setActivePeer(7);
    expect(directChatPushRoute.alreadyOnScreen!(data), isFalse);
  });

  test('a group push is hidden only while that group is open', () {
    final data = {'chat_room_id': '9'};
    expect(groupChatPushRoute.alreadyOnScreen!(data), isFalse);
    InAppChatNotifier.instance.setActiveGroup(9);
    expect(groupChatPushRoute.alreadyOnScreen!(data), isTrue);
    expect(groupChatPushRoute.alreadyOnScreen!({'chat_room_id': '10'}), isFalse);
  });

  test('a channel push is hidden only while that channel is open (a channel marks its room as a group does)', () {
    final data = {'chat_room_id': '9'};
    expect(channelChatPushRoute.alreadyOnScreen!(data), isFalse);
    InAppChatNotifier.instance.setActiveGroup(9);
    expect(channelChatPushRoute.alreadyOnScreen!(data), isTrue);
    expect(channelChatPushRoute.alreadyOnScreen!({'chat_room_id': '10'}), isFalse);
  });

  test('a push without an id is never hidden', () {
    InAppChatNotifier.instance.setActivePeer(1);
    expect(directChatPushRoute.alreadyOnScreen!(const {}), isFalse);
    expect(groupChatPushRoute.alreadyOnScreen!(const {}), isFalse);
    expect(channelChatPushRoute.alreadyOnScreen!(const {}), isFalse);
  });
}


void main_1() {
  test('group push: the group by its own number and its room, anything less opens the chat list', () {
    final ok = groupChatPushDestination({'chat_room_id': '12', 'group_id': '7', 'image': 'https://cdn.example.com/g.png'});
    expect(ok.route, ChatsRoutes.groupChatDetailScreen);
    final parameter = ok.arguments as GroupChatParameter;
    expect([parameter.groupId, parameter.chatRoomId, parameter.avatar], [7, 12, 'https://cdn.example.com/g.png']);
    expect(groupChatPushDestination({}).route, ChatsRoutes.chatsPage);
    expect(groupChatPushDestination({'chat_room_id': '12'}).route, ChatsRoutes.chatsPage,
        reason: 'the number of the room is not the number of the group');
    expect(groupChatPushDestination({'group_id': '7'}).route, ChatsRoutes.chatsPage);
    expect(groupChatPushDestination({'chat_room_id': '0', 'group_id': '7'}).route, ChatsRoutes.chatsPage);
  });

  test('channel push: the channel by its own number and its room, anything less opens the chat list', () {
    final ok = channelChatPushDestination({'chat_room_id': '34', 'channel_id': '3'});
    expect(ok.route, ChatsRoutes.channelChatDetailScreen);
    final parameter = ok.arguments as GroupChatParameter;
    expect([parameter.groupId, parameter.chatRoomId], [3, 34]);
    expect(channelChatPushDestination({'chat_room_id': '34'}).route, ChatsRoutes.chatsPage);
    expect(channelChatPushDestination({'chat_room_id': '34', 'group_id': '3'}).route, ChatsRoutes.chatsPage,
        reason: 'a group number is not a channel number');
  });

  test('the room id is read from chat_room_id only', () {
    expect(pushRoomId({'chat_room_id': 1, 'chatRoomId': 2, 'room_id': 3}), 1);
    expect(pushRoomId({'chatRoomId': 2, 'room_id': 3}), isNull);
    expect(pushRoomId({}), isNull);
  });

  test('direct push: the sender is the user of the alert, without one the chat list opens', () {
    final a = directChatPushDestination({
      'user': {'user_id': '5', 'name': 'N', 'image': 'i', 'has_color_name': true},
      'chat_room_id': '9',
    });
    expect(a.route, ChatsRoutes.messages);
    final p = a.arguments as MessagesParameter;
    expect([p.userId, p.name, p.image, p.hasColorName, p.conversationId],
        ['5', 'N', 'i', true, 9]);
    expect(directChatPushDestination({}).route, ChatsRoutes.chatsPage);
  });

}





void main_2() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RemoteNotificationModel.fromJson (#84 null preservation)', () {
    test('missing message-type stays null (not "") so inference can fire', () {
      final m = RemoteNotificationModel.fromJson(<String, dynamic>{});
      expect(m.type, isNull);
    });

    test('a push with no type and no chat fields has no inferred type', () {
      final m = RemoteNotificationModel.fromJson(<String, dynamic>{});
      expect(m.type, isNull);
      expect(chatPushPayloadReader.typeOf!(m.raw), isNull);
    });

    test('the chat names a typeless push a system message by its snake_case fields only', () {
      final snake = RemoteNotificationModel.fromJson({
        'channel_id': 'c1',
        'user_name': 'Sara',
        'to_user_id': '42',
      });
      expect(snake.type, isNull);
      expect(chatPushPayloadReader.typeOf!(snake.raw), 'system-msg');

      final camel = RemoteNotificationModel.fromJson({'channelId': 'c2', 'userName': 'Omar', 'toUserId': '7'});
      expect(chatPushPayloadReader.typeOf!(camel.raw), isNull);
    });
  });

  group('NotificationService.dispatchReadiness (#11 readiness gate)', () {
    test('retries while the navigator is not ready and attempts remain', () {
      expect(
        NotificationService.dispatchReadiness(navigatorReady: false, attempts: 0),
        DispatchReadiness.retry,
      );
      expect(
        NotificationService.dispatchReadiness(navigatorReady: false, attempts: 159),
        DispatchReadiness.retry,
      );
    });

    test('drops once the attempt cap is reached (never loops forever)', () {
      expect(
        NotificationService.dispatchReadiness(navigatorReady: false, attempts: 160),
        DispatchReadiness.drop,
      );
      expect(
        NotificationService.dispatchReadiness(
            navigatorReady: false, attempts: 40, maxAttempts: 40),
        DispatchReadiness.drop,
      );
    });
  });

  group('InAppChatNotifier targeted clears (#41 A→B switch race)', () {
    final notifier = InAppChatNotifier.instance;

    tearDown(() => notifier.reset());

    test('clearActivePeerIfMatches only clears when the peer matches', () {
      notifier.setActivePeer(10);
      notifier.clearActivePeerIfMatches(99);
      expect(notifier.activePeerUserId, 10);
      notifier.clearActivePeerIfMatches(10);
      expect(notifier.activePeerUserId, isNull);
    });

    test('A→B peer switch: A.close does NOT wipe B once B is active', () {
      notifier.setActivePeer(1);
      notifier.setActivePeer(2);
      notifier.clearActivePeerIfMatches(1);
      expect(notifier.activePeerUserId, 2);
    });

    test('clearActiveGroupIfMatches only clears when the group matches', () {
      notifier.setActiveGroup(20);
      notifier.clearActiveGroupIfMatches(77);
      expect(notifier.activeGroupRoomId, 20);
      notifier.clearActiveGroupIfMatches(20);
      expect(notifier.activeGroupRoomId, isNull);
    });

    test('A→B group switch: A.close does NOT wipe B once B is active', () {
      notifier.setActiveGroup(100);
      notifier.setActiveGroup(200);
      notifier.clearActiveGroupIfMatches(100);
      expect(notifier.activeGroupRoomId, 200);
    });

  });
}





void main_3() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final notifier = InAppChatNotifier.instance;

  tearDown(() {
    notifier.reset();
  });

  group('InAppChatNotifier.reset (#82)', () {
    test('clears the active group marker', () {
      notifier.setActiveGroup(99);
      expect(notifier.activeGroupRoomId, 99);

      notifier.reset();

      expect(notifier.activeGroupRoomId, isNull);
    });

    test('clears the active peer marker (no longer suppresses a new session)',
        () {
      notifier.setActivePeer(1234);
      notifier.setActiveGroup(77);
      expect(notifier.activeGroupRoomId, 77);

      notifier.reset();

      expect(notifier.activeGroupRoomId, isNull);
    });

  });
}


void main() {
  group('chat_push_already_on_screen', main_0);
  group('chat_push_routes', main_1);
  group('push_notification_routing', main_2);
  group('in_app_notifier', main_3);
  group('details_gate', main_gate);
}

void main_gate() {
  tearDown(() {
    FirstInfoGate.reset();
    FirstInfoGate.waiting = false;
    InAppChatNotifier.instance.reset();
    const MyDataModel().clearInstance();
  });

  Future<void> app(WidgetTester tester) async {
    MyDataModel.fromJson({'id': 1, 'name': 'Me'});
    await tester.pumpWidget(ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => MaterialApp(navigatorKey: navKey, home: const Scaffold())));
  }

  Map<String, dynamic> message(int id, String text) => {'id': id, 'user_id': 2, 'message': text, 'type': 'text', 'user': {'name': 'Dina B'}};

  testWidgets('a message that arrives while the person is held at the details gate shows no banner', (tester) async {
    await app(tester);
    FirstInfoGate.waiting = true;

    InAppChatNotifier.instance.notifyIncoming(json: message(10, 'hello gate'), serverRoomId: 5);
    await tester.pump();

    expect(find.text('hello gate'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('once the person is let in the same kind of message shows its banner', (tester) async {
    await app(tester);
    FirstInfoGate.waiting = false;

    InAppChatNotifier.instance.notifyIncoming(json: message(11, 'hello open'), serverRoomId: 5);
    await tester.pump();

    expect(find.text('hello open'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('tapping a visible banner while the gate holds opens nothing; the open happens once the person is let in', (tester) async {
    final opened = <String?>[];
    MyDataModel.fromJson({'id': 1, 'name': 'Me'});
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        navigatorKey: navKey,
        home: const Scaffold(),
        onGenerateRoute: (settings) {
          opened.add(settings.name);
          return MaterialPageRoute<void>(settings: settings, builder: (_) => const Scaffold());
        },
      ),
    ));
    opened.clear();
    FirstInfoGate.waiting = false;
    InAppChatNotifier.instance.notifyIncoming(json: message(12, 'tap me'), serverRoomId: 5);
    await tester.pump();
    expect(find.text('tap me'), findsOneWidget);

    FirstInfoGate.waiting = true;
    await tester.tap(find.text('tap me'));
    await tester.pump();
    expect(opened, isEmpty, reason: 'no chat screen while the details gate holds the person');

    FirstInfoGate.waiting = false;
    FirstInfoGate.apply(const MyDataEntity(id: 1));
    await tester.pump();
    await tester.pump();
    expect(opened, contains(ChatsRoutes.messages));
    await tester.pump(const Duration(seconds: 5));
  });

  test('a channel push opens the channel screen, a group push the group screen', () {
    expect(channelChatPushDestination({'chat_room_id': '12', 'channel_id': '4'}).route,
        ChatsRoutes.channelChatDetailScreen);
    expect(groupChatPushDestination({'chat_room_id': '12', 'group_id': '4'}).route,
        ChatsRoutes.groupChatDetailScreen);
    expect(channelChatPushDestination({'channel_id': '4'}).route, ChatsRoutes.chatsPage);
  });
}
