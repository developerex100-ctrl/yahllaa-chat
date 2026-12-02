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
import 'package:general/src/features/messages/presentation/messages/view/conversation_scroll_keeper.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

const _me = 77;

class _GroupBloc extends Bloc<GroupChatEvent, GroupChatState> {
  _GroupBloc() : super(const GroupChatState(group: GroupEntity(id: 4, chatRoomId: 8)));
}

class _ChannelBloc extends Bloc<ChannelChatEvent, ChannelChatState> {
  _ChannelBloc() : super(const ChannelChatState(channel: ChannelEntity(id: 4, chatRoomId: 8)));
}

Message _message(int i, {int sender = 9, String? key}) => Message(
      localId: i + 1,
      clientKey: key ?? 'k$i',
      serverMessageId: i + 100,
      roomId: 8,
      serverSeq: i + 1,
      senderId: sender,
      kind: MessageKind.user,
      type: MessageContentType.text,
      body: 'body of $i',
      createdAtClient: DateTime.now().millisecondsSinceEpoch - i * 1000,
      state: MessageState.sent,
      deleteState: MessageDeleteState.none,
      forwarded: false,
    );

List<Message> _history(int count) => [for (var i = 0; i < count; i++) _message(i)];

List<Message> _withArrivals(List<Message> base, int arrived, {int sender = 9}) =>
    [for (var i = 0; i < arrived; i++) _message(1000 + i, sender: sender, key: 'n${1000 + i}'), ...base];

enum _Kind { group, channel }

Widget _list(_Kind kind, List<Message> messages, ScrollController controller, dynamic bloc) => SizedBox(
      height: 600,
      child: kind == _Kind.group
          ? GroupMessagesList(
              state: GroupChatState(group: const GroupEntity(id: 4, chatRoomId: 8), messages: messages),
              controller: controller,
              bloc: bloc as Bloc<GroupChatEvent, GroupChatState>,
            )
          : ChannelMessagesList(
              state: ChannelChatState(channel: const ChannelEntity(id: 4, chatRoomId: 8), messages: messages),
              controller: controller,
              bloc: bloc as Bloc<ChannelChatEvent, ChannelChatState>,
            ),
    );

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

List<String> _bodies() => [
      for (var i = 0; i < 60; i++)
        if (find.text('body of $i').evaluate().isNotEmpty) 'body of $i',
    ];

double _top(WidgetTester tester, String text) => tester.getTopLeft(find.text(text).first).dy;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('scroll_keeper_hive_').path);
    MyDataModel.fromJson({'id': _me});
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

      Future<List<Message>> openAndScrollUp(WidgetTester tester) async {
        final base = _history(60);
        await tester.pumpWidget(_host(_list(kind, base, controller, bloc)));
        await tester.pump();
        controller.jumpTo(1500);
        await tester.pump();
        return base;
      }

      testWidgets('messages arriving while the reader is up in the history do not move the screen', (tester) async {
        final base = await openAndScrollUp(tester);
        final visible = _bodies();
        expect(visible, isNotEmpty);
        final probe = visible.first;
        final before = _top(tester, probe);

        await tester.pumpWidget(_host(_list(kind, _withArrivals(base, 3), controller, bloc)));
        await tester.pump();
        await tester.pump();

        expect(_top(tester, probe), closeTo(before, 0.5), reason: 'the message the reader looks at stays where it was');
        expect(find.byKey(const ValueKey('conversation_scroll_to_latest')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('conversation_unseen_count')), matching: find.text('3')), findsOneWidget);
      });

      testWidgets('a steady flow of messages (60 in a minute) leaves the screen where it was', (tester) async {
        var messages = _history(60);
        await tester.pumpWidget(_host(_list(kind, messages, controller, bloc)));
        await tester.pump();
        controller.jumpTo(2000);
        await tester.pump();
        final probe = _bodies().first;
        final before = _top(tester, probe);

        for (var i = 0; i < 60; i++) {
          messages = [_message(2000 + i, key: 'flow$i'), ...messages];
          await tester.pumpWidget(_host(_list(kind, messages, controller, bloc)));
          await tester.pump();
        }

        expect(_top(tester, probe), closeTo(before, 0.5));
        expect(find.descendant(of: find.byKey(const ValueKey('conversation_unseen_count')), matching: find.text('60')), findsOneWidget);
      });

      testWidgets('a reader at the newest message takes the new ones in', (tester) async {
        final base = _history(60);
        await tester.pumpWidget(_host(_list(kind, base, controller, bloc)));
        await tester.pump();
        await tester.pumpWidget(_host(_list(kind, _withArrivals(base, 2), controller, bloc)));
        await tester.pump();
        await tester.pump();
        expect(controller.position.pixels, 0);
        expect(find.text('body of 1001'), findsOneWidget);
        expect(find.byKey(const ValueKey('conversation_scroll_to_latest')), findsNothing);
      });

      testWidgets('a message the reader sends brings the list to the bottom', (tester) async {
        final base = await openAndScrollUp(tester);
        await tester.pumpWidget(_host(_list(kind, _withArrivals(base, 1, sender: _me), controller, bloc)));
        await tester.pump();
        await tester.pump();
        expect(controller.position.pixels, 0);
        expect(find.text('body of 1000'), findsOneWidget);
      });

      testWidgets('the arrow takes the reader to the newest message and clears the count', (tester) async {
        final base = await openAndScrollUp(tester);
        await tester.pumpWidget(_host(_list(kind, _withArrivals(base, 4), controller, bloc)));
        await tester.pump();
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('conversation_scroll_to_latest')));
        await tester.pump();
        await tester.pump();
        expect(controller.position.pixels, 0);
        expect(find.byKey(const ValueKey('conversation_scroll_to_latest')), findsNothing);
        expect(find.byKey(const ValueKey('conversation_unseen_count')), findsNothing);
      });
    });
  }

  testWidgets('a list with separators (the private chat) keeps its place too', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget build(List<int> ids) => _host(
          SizedBox(
            height: 600,
            child: ConversationScrollKeeper(
              controller: controller,
              keys: ids,
              newestIsMine: false,
              indexStep: 2,
              child: ListView.separated(
                reverse: true,
                controller: controller,
                itemCount: ids.length,
                separatorBuilder: (_, __) => const SizedBox(height: 20),
                itemBuilder: (_, i) => SizedBox(height: 40.0 + (ids[i] % 3) * 10, child: Text('m${ids[i]}')),
              ),
            ),
          ),
        );
    var ids = [for (var i = 59; i >= 0; i--) i];
    await tester.pumpWidget(build(ids));
    controller.jumpTo(900);
    await tester.pump();
    final probe = (find.textContaining('m').evaluate().first.widget as Text).data!;
    final before = tester.getTopLeft(find.text(probe)).dy;
    ids = [101, 100, 99, ...ids];
    await tester.pumpWidget(build(ids));
    await tester.pump();
    expect(tester.getTopLeft(find.text(probe)).dy, closeTo(before, 0.5));
  });
}
