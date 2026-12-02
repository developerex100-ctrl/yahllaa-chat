// A group or channel invitation inside a conversation is the invitation card, never the card of the "download the app" page behind its link.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/channels/channels_chat_slots.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/channels/domain/repository/channels_repository.dart';
import 'package:general/src/features/chats/api.dart';
import 'package:general/src/features/chats/common/chat_text.dart';
import 'package:general/src/features/chats/common/link_preview.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:general/src/core/index.dart';
import 'package:dartz/dartz.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

const _link = 'https://app.example.com/deeplink?data=channel_5_Ab12Cd';

final _wrongCard = jsonEncode({
  'url': _link,
  'title': 'App Go - Download App',
  'description': '',
  'domain': 'app.example.com',
});

class _Repo extends Fake implements ChannelsRepository {
  @override
  ResultFuture<BaseResponse<ChannelEntity>> fetchChannelDetail(int channelId, {String? token}) async => Right(BaseResponse<ChannelEntity>(
        success: true,
        message: 'ok',
        data: ChannelEntity(id: 5, chatRoomId: 50, name: 'Daily news', ownerName: 'Dina', membersCount: 40, isMember: false),
      ));
}

Message _message(String body) => Message(
      localId: 1,
      clientKey: 'k1',
      serverMessageId: 100,
      roomId: 8,
      serverSeq: 5,
      senderId: 9,
      kind: MessageKind.user,
      type: MessageContentType.text,
      body: body,
      linkPreviewJson: _wrongCard,
      createdAtClient: DateTime.now().millisecondsSinceEpoch,
      state: MessageState.sent,
      deleteState: MessageDeleteState.none,
      forwarded: false,
    );

Widget _bubble(String body) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConversationMessageBubble(
              message: _message(body),
              isMe: true,
              showSender: false,
              senderName: 'Lina',
              senderAvatar: '',
              memberName: (_) => 'Lina',
              showReadReceipt: false,
              readByText: null,
              onRetry: () {},
              replyLabel: 'Reply',
              deleteLabel: 'Delete',
            ),
          ),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('invite_no_link_card_hive_').path);
    MyDataModel.fromJson({'id': 77});
  });

  setUp(() async {
    await di.reset();
    di.registerSingleton<ChannelsRepository>(_Repo());
    Places.clear();
    chatLinkSlot.clear();
    registerChannelsChatSlots();
  });

  tearDown(() async {
    chatLinkSlot.clear();
    Places.clear();
    await di.reset();
  });

  testWidgets('a channel invitation in a conversation is the invitation card, not the card of the page behind the link', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_bubble('Follow Daily news on App Go\n$_link'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('channel_invite_card')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_link_card')), findsNothing);
    expect(find.text('App Go - Download App'), findsNothing);
  });

  testWidgets('words around an invitation link keep the link as words and never get the card of its page', (tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: ChatText(
            'please read $_link before the meeting',
            linkPreview: LinkPreview.fromWire(_wrongCard),
          ),
        ),
      ),
    ));
    await tester.pump();

    expect(find.byKey(const ValueKey('chat_link_card')), findsNothing);
  });
}
