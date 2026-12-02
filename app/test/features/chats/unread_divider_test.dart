import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/channels/presentation/channel_chat/bloc/channel_chat_bloc.dart';
import 'package:general/src/features/channels/presentation/channel_chat/view/channel_chat_screen.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/groups/domain/entities/group_entity.dart';
import 'package:general/src/features/groups/presentation/group_chat/bloc/group_chat_bloc.dart';
import 'package:general/src/features/groups/presentation/group_chat/view/group_chat_screen.dart';
import 'package:general/src/features/messages/presentation/messages/view/unread_divider.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

const _me = 77;

class _GroupBloc extends Bloc<GroupChatEvent, GroupChatState> {
  _GroupBloc() : super(const GroupChatState(group: GroupEntity(id: 4, chatRoomId: 8)));
}

class _ChannelBloc extends Bloc<ChannelChatEvent, ChannelChatState> {
  _ChannelBloc() : super(const ChannelChatState(channel: ChannelEntity(id: 4, chatRoomId: 8)));
}

/// Newest first: index 0 has the highest server sequence.
List<Message> _conversation(int count, {Set<int> mine = const {}}) => [
      for (var i = 0; i < count; i++)
        Message(
          localId: i + 1,
          clientKey: 'k$i',
          serverMessageId: i + 100,
          roomId: 8,
          serverSeq: count - i,
          senderId: mine.contains(count - i) ? _me : 9,
          kind: MessageKind.user,
          type: MessageContentType.text,
          body: 'body ${count - i}',
          createdAtClient: DateTime.now().millisecondsSinceEpoch - i * 1000,
          state: MessageState.sent,
          deleteState: MessageDeleteState.none,
          forwarded: false,
        ),
    ];

enum _Kind { group, channel }

Widget _list(_Kind kind, List<Message> messages, int? unreadAfter, ScrollController controller, UnreadScroller scroller, dynamic bloc) =>
    SizedBox(
      height: 600,
      child: kind == _Kind.group
          ? GroupMessagesList(
              state: GroupChatState(group: const GroupEntity(id: 4, chatRoomId: 8), messages: messages, unreadAfterSeq: unreadAfter),
              controller: controller,
              bloc: bloc as Bloc<GroupChatEvent, GroupChatState>,
              unread: scroller,
            )
          : ChannelMessagesList(
              state: ChannelChatState(channel: const ChannelEntity(id: 4, chatRoomId: 8), messages: messages, unreadAfterSeq: unreadAfter),
              controller: controller,
              bloc: bloc as Bloc<ChannelChatEvent, ChannelChatState>,
              unread: scroller,
            ),
    );

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('unread_divider_hive_').path);
    MyDataModel.fromJson({'id': _me});
  });

  group('the unread marker', () {
    test('sits above the oldest unread message from other people and counts them', () {
      final marker = UnreadMarker.find(readSeq: 7, seqs: [10, 9, 8, 7, 6], mine: [false, false, false, false, false]);
      expect(marker?.index, 2);
      expect(marker?.count, 3);
    });

    test('is absent when nothing was unread on opening', () {
      expect(UnreadMarker.find(readSeq: null, seqs: [3, 2, 1], mine: [false, false, false]), isNull);
    });

    test('is absent when every newer message is mine or still sending', () {
      expect(UnreadMarker.find(readSeq: 2, seqs: [null, 3, 2], mine: [true, true, false]), isNull);
    });

    test('does not count my own messages among the unread', () {
      final marker = UnreadMarker.find(readSeq: 1, seqs: [4, 3, 2, 1], mine: [false, true, false, false]);
      expect(marker?.index, 2);
      expect(marker?.count, 2);
    });
  });

  for (final kind in _Kind.values) {
    group('a ${kind.name} conversation', () {
      late ScrollController controller;
      late dynamic bloc;

      setUp(() {
        controller = ScrollController();
        bloc = kind == _Kind.group ? _GroupBloc() : _ChannelBloc();
      });

      tearDown(() async {
        controller.dispose();
        await bloc.close();
      });

      testWidgets('shows the unread line above the first unread message', (tester) async {
        await tester.pumpWidget(_host(_list(kind, _conversation(20), 17, controller, UnreadScroller(), bloc)));
        await tester.pumpAndSettle();

        expect(find.byType(UnreadDivider), findsOneWidget);
        expect(tester.widget<UnreadDivider>(find.byType(UnreadDivider)).count, 3);
        expect(tester.getTopLeft(find.byType(UnreadDivider)).dy, lessThan(tester.getTopLeft(find.text('body 18')).dy));
      });

      testWidgets('shows no line when nothing was unread', (tester) async {
        await tester.pumpWidget(_host(_list(kind, _conversation(20), null, controller, UnreadScroller(), bloc)));
        await tester.pumpAndSettle();
        expect(find.byType(UnreadDivider), findsNothing);
      });

      testWidgets('keeps the line while new messages arrive and are read', (tester) async {
        final scroller = UnreadScroller();
        await tester.pumpWidget(_host(_list(kind, _conversation(20), 17, controller, scroller, bloc)));
        await tester.pumpAndSettle();
        await tester.pumpWidget(_host(_list(kind, _conversation(22), 17, controller, scroller, bloc)));
        await tester.pumpAndSettle();
        expect(tester.widget<UnreadDivider>(find.byType(UnreadDivider)).count, 5);
      });

      testWidgets('opens at the line when the unread is far above the bottom', (tester) async {
        await tester.pumpWidget(_host(_list(kind, _conversation(200), 120, controller, UnreadScroller(), bloc)));
        await tester.pumpAndSettle();

        expect(find.byType(UnreadDivider), findsOneWidget);
        final top = tester.getTopLeft(find.byType(UnreadDivider)).dy;
        expect(top, inInclusiveRange(0, 600), reason: 'the line is on the screen, not at the bottom of the conversation');
        expect(controller.position.pixels, greaterThan(1000));
      });

      testWidgets('stays at the bottom when nothing was unread', (tester) async {
        await tester.pumpWidget(_host(_list(kind, _conversation(200), null, controller, UnreadScroller(), bloc)));
        await tester.pumpAndSettle();
        expect(controller.position.pixels, 0);
      });
    });
  }
}
