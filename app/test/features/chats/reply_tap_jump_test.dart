import 'dart:convert';
import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/channels/presentation/channel_chat/bloc/channel_chat_bloc.dart';
import 'package:general/src/features/channels/presentation/channel_chat/view/channel_chat_screen.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/groups/domain/entities/group_entity.dart';
import 'package:general/src/features/groups/presentation/group_chat/bloc/group_chat_bloc.dart';
import 'package:general/src/features/groups/presentation/group_chat/view/group_chat_screen.dart';
import 'package:general/src/features/messages/domain/entities/messages_entity.dart';
import 'package:general/src/features/messages/presentation/messages/view/conversation_jump.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart' show ConversationReplyQuote;
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

class _GroupBloc extends Bloc<GroupChatEvent, GroupChatState> {
  _GroupBloc() : super(const GroupChatState(group: GroupEntity(id: 4, chatRoomId: 8)));
}

class _ChannelBloc extends Bloc<ChannelChatEvent, ChannelChatState> {
  _ChannelBloc() : super(const ChannelChatState(channel: ChannelEntity(id: 4, chatRoomId: 8)));
}

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

const _quotedIndex = 190;
const _quotedId = _quotedIndex + 100;

Message _message(int i) => Message(
      localId: i + 1,
      clientKey: 'k$i',
      serverMessageId: i + 100,
      roomId: 8,
      serverSeq: i + 1,
      senderId: 9,
      kind: MessageKind.user,
      type: MessageContentType.text,
      body: i == 0 ? 'the answer' : 'body of $i',
      createdAtClient: DateTime.now().millisecondsSinceEpoch - i * 1000,
      state: MessageState.sent,
      deleteState: MessageDeleteState.none,
      forwarded: false,
      replyPreviewJson: i == 0
          ? jsonEncode({'messageId': _quotedId, 'messageUserId': 9, 'message': 'message $_quotedIndex', 'messageType': 'text'})
          : null,
    );

final _messages = [for (var i = 0; i < 200; i++) _message(i)];

Future<void> _settle(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapTheQuoteAndExpectTheOriginal(WidgetTester tester, ConversationJump jump) async {
  expect(find.text('body of $_quotedIndex'), findsNothing, reason: 'the original is far above and not drawn yet');
  await tester.tap(find.byKey(const ValueKey('conversation_reply')));
  await _settle(tester, () => jump.highlighted.value != null);
  expect(jump.highlighted.value, _quotedId, reason: 'the original message is marked');
  await tester.pump(const Duration(milliseconds: 400));
  final original = find.text('body of $_quotedIndex');
  expect(original, findsAtLeastNWidgets(1), reason: 'the list moved to the original');
  final top = tester.getTopLeft(original.last).dy;
  expect(top, greaterThan(0));
  expect(top, lessThan(tester.view.physicalSize.height / tester.view.devicePixelRatio));
  await tester.pump(const Duration(seconds: 3));
  expect(jump.highlighted.value, isNull, reason: 'the mark goes away by itself');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('reply_jump_hive_').path);
  });

  testWidgets('a group: the quote of a reply carries to the original message and marks it', (tester) async {
    final controller = ScrollController();
    final bloc = _GroupBloc();
    final jump = ConversationJump(
      controller: controller,
      indexOf: (id) => _messages.indexWhere((m) => m.serverMessageId == id),
      loadOlder: () {},
      reachedTop: () => true,
    );
    addTearDown(() async {
      jump.dispose();
      controller.dispose();
      await bloc.close();
    });
    await tester.pumpWidget(_host(GroupMessagesList(
      state: GroupChatState(group: const GroupEntity(id: 4, chatRoomId: 8), messages: _messages),
      controller: controller,
      bloc: bloc,
      jump: jump,
    )));
    await tester.pump();
    await _tapTheQuoteAndExpectTheOriginal(tester, jump);
  });

  testWidgets('a channel: the quote of a reply carries to the original message and marks it', (tester) async {
    final controller = ScrollController();
    final bloc = _ChannelBloc();
    final jump = ConversationJump(
      controller: controller,
      indexOf: (id) => _messages.indexWhere((m) => m.serverMessageId == id),
      loadOlder: () {},
      reachedTop: () => true,
    );
    addTearDown(() async {
      jump.dispose();
      controller.dispose();
      await bloc.close();
    });
    await tester.pumpWidget(_host(ChannelMessagesList(
      state: ChannelChatState(channel: const ChannelEntity(id: 4, chatRoomId: 8), messages: _messages),
      controller: controller,
      bloc: bloc,
      jump: jump,
    )));
    await tester.pump();
    await _tapTheQuoteAndExpectTheOriginal(tester, jump);
  });

  testWidgets('a quote whose original is older than what is loaded asks for older messages until it arrives', (tester) async {
    final controller = ScrollController();
    final bloc = _GroupBloc();
    var loaded = _messages.sublist(0, 100);
    var asked = 0;
    late ConversationJump jump;
    jump = ConversationJump(
      controller: controller,
      indexOf: (id) => loaded.indexWhere((m) => m.serverMessageId == id),
      loadOlder: () {
        asked++;
        loaded = _messages;
      },
      reachedTop: () => false,
    );
    addTearDown(() async {
      jump.dispose();
      controller.dispose();
      await bloc.close();
    });
    Widget list() => _host(GroupMessagesList(
          state: GroupChatState(group: const GroupEntity(id: 4, chatRoomId: 8), messages: loaded),
          controller: controller,
          bloc: bloc,
          jump: jump,
        ));
    await tester.pumpWidget(list());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('conversation_reply')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(list());
    await _settle(tester, () => jump.highlighted.value != null);

    expect(asked, 1);
    expect(jump.highlighted.value, _quotedId);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a quote whose original is nowhere in the room tells it is not found and moves nothing', (tester) async {
    final controller = ScrollController();
    final bloc = _GroupBloc();
    final jump = ConversationJump(
      controller: controller,
      indexOf: (_) => -1,
      loadOlder: () {},
      reachedTop: () => true,
    );
    addTearDown(() async {
      jump.dispose();
      controller.dispose();
      await bloc.close();
    });
    await tester.pumpWidget(_host(GroupMessagesList(
      state: GroupChatState(group: const GroupEntity(id: 4, chatRoomId: 8), messages: _messages),
      controller: controller,
      bloc: bloc,
      jump: jump,
    )));
    await tester.pump();
    final result = jump.to(_quotedId);
    await tester.pump(const Duration(milliseconds: 100));
    expect(await result, isFalse);
    expect(controller.position.pixels, 0);
  });

  testWidgets('the quote of the private chat taps through the same scope with the id of the original', (tester) async {
    int? jumpedTo;
    await tester.pumpWidget(_host(ReplyJumpScope(
      onJump: (id) => jumpedTo = id,
      child: const ConversationReplyQuote(
        entity: MessagesEntity(replay: ReplayEntity(messageId: 55, messageUserId: 9, message: 'hi', messageType: 'text')),
        mine: false,
        otherName: 'Sara',
      ),
    )));
    await tester.tap(find.byKey(const ValueKey('conversation_reply')));

    expect(jumpedTo, 55);
  });

  testWidgets('a quote with no scope around it is not a button', (tester) async {
    await tester.pumpWidget(_host(const ConversationReplyQuote(
      entity: MessagesEntity(replay: ReplayEntity(messageId: 55, messageUserId: 9, message: 'hi', messageType: 'text')),
      mine: false,
      otherName: 'Sara',
    )));
    await tester.tap(find.byKey(const ValueKey('conversation_reply')));
    expect(tester.takeException(), isNull);
  });
}
