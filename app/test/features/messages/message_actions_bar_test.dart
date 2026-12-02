import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/groups/domain/entities/group_entity.dart';
import 'package:general/src/features/groups/presentation/group_chat/view/widgets/group_message_bubble.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart' show MessageActionsBar;

Message _message() => Message(
      localId: 1,
      clientKey: 'k1',
      serverMessageId: 101,
      roomId: 8,
      serverSeq: 1,
      senderId: 9,
      kind: MessageKind.user,
      type: MessageContentType.text,
      body: 'hello there',
      createdAtClient: DateTime.now().millisecondsSinceEpoch,
      state: MessageState.sent,
      deleteState: MessageDeleteState.none,
      forwarded: false,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => initializeDateFormatting('en'));

  Future<({List<String> log})> pumpBubble(WidgetTester tester) async {
    final log = <String>[];
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 300),
              child: GroupMessageBubble(
                message: _message(),
                isMe: false,
                showSenderHeader: false,
                showReadReceipt: false,
                members: const [],
                group: const GroupEntity(id: 4, chatRoomId: 8),
                onRetry: () {},
                onReply: () => log.add('reply'),
                onDelete: () => log.add('delete'),
                onReact: (r) => log.add('react $r'),
              ),
            ),
          ),
        ),
      ),
    ));
    return (log: log);
  }

  testWidgets('a long press on the bubble brings the reactions and the actions up together, and the first tap on an action does it', (tester) async {
    final h = await pumpBubble(tester);
    await tester.longPress(find.text('hello there'));
    await tester.pump();
    expect(MessageActionsBar.isShown, isTrue);
    expect(find.byKey(const ValueKey('react_love')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('action_Reply')));
    await tester.pump();
    expect(h.log, ['reply'], reason: 'one tap, no tap before it to close a barrier');
    expect(MessageActionsBar.isShown, isFalse);
  });

  testWidgets('a long press beside the bubble does the same', (tester) async {
    final h = await pumpBubble(tester);
    final bubble = tester.getRect(find.text('hello there'));
    await tester.longPressAt(Offset(bubble.right + 80, bubble.center.dy));
    await tester.pump();
    expect(MessageActionsBar.isShown, isTrue);
    await tester.tap(find.byKey(const ValueKey('react_love')));
    await tester.pump();
    expect(h.log, ['react love']);
  });

  testWidgets('a tap on an empty place closes the bar and nothing else happens', (tester) async {
    final h = await pumpBubble(tester);
    await tester.longPress(find.text('hello there'));
    await tester.pump();
    expect(MessageActionsBar.isShown, isTrue);
    await tester.tapAt(const Offset(10, 700));
    await tester.pump();
    expect(MessageActionsBar.isShown, isFalse);
    expect(h.log, isEmpty);
  });
  testWidgets('the bar does not stay over the screen under when the reader leaves or another page opens on top', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: Text('under')),
      ),
    ));
    Future<void> openChat() async {
      navigatorKey.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 300),
              child: GroupMessageBubble(
                message: _message(),
                isMe: false,
                showSenderHeader: false,
                showReadReceipt: false,
                members: const [],
                group: const GroupEntity(id: 4, chatRoomId: 8),
                onRetry: () {},
                onReply: () {},
                onDelete: () {},
                onReact: (r) {},
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('hello there'));
      await tester.pump();
      expect(MessageActionsBar.isShown, isTrue);
    }

    await openChat();
    navigatorKey.currentState!.pop();
    await tester.pump();
    expect(MessageActionsBar.isShown, isFalse, reason: 'back from the chat takes the bar with it');
    await tester.pumpAndSettle();

    await openChat();
    navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('profile'))));
    await tester.pump();
    expect(MessageActionsBar.isShown, isFalse, reason: 'a page opened over the chat takes the bar away');
    await tester.pumpAndSettle();
  });
}
