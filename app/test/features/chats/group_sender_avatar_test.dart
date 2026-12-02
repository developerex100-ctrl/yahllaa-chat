import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/internal_slot.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/chats/api.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

const _sender = 9;

Message _message() => Message(
      localId: 1,
      clientKey: 'k1',
      serverMessageId: 100,
      roomId: 8,
      serverSeq: 5,
      senderId: _sender,
      kind: MessageKind.user,
      type: MessageContentType.text,
      body: 'hello group',
      createdAtClient: DateTime.now().millisecondsSinceEpoch,
      state: MessageState.sent,
      deleteState: MessageDeleteState.none,
      forwarded: false,
    );

Widget _bubble({int? senderUserId}) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: ConversationMessageBubble(
            message: _message(),
            isMe: false,
            showSender: true,
            senderName: 'Lina',
            senderAvatar: '',
            memberName: (_) => 'Lina',
            showReadReceipt: false,
            readByText: null,
            onRetry: () {},
            replyLabel: 'Reply',
            deleteLabel: 'Delete',
            senderUserId: senderUserId,
          ),
        ),
      ),
    );

final _avatar = find.byKey(const ValueKey('conversation_sender_avatar'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Object?> profilesOpened;

  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('group_sender_avatar_hive_').path);
    MyDataModel.fromJson({'id': 77});
  });

  setUp(() {
    Places.clear();
    chatAvatarStatusSlot.clear();
    profilesOpened = [];
    Places.register(
      'user.open',
      PlaceEntry(id: 'profile', data: {
        'call': (Map<String, Object?> args) async {
          profilesOpened.add(args['userId']);
          return <String, Object?>{};
        },
      }),
    );
  });

  tearDown(() {
    Places.clear();
    chatAvatarStatusSlot.clear();
  });

  testWidgets('a tap on the sender picture in a group opens his full profile', (tester) async {
    await tester.pumpWidget(_bubble(senderUserId: _sender));
    await tester.tap(_avatar);
    await tester.pump();
    expect(profilesOpened, ['9']);
  });

  testWidgets('a channel post (no sender id) keeps a plain picture', (tester) async {
    await tester.pumpWidget(_bubble());
    expect(_avatar, findsNothing);
  });

  group('with the status add-on', () {
    late List<int> played;
    var unseen = true;

    setUp(() {
      played = [];
      unseen = true;
      chatAvatarStatusSlot.register(InternalSlot(
        id: 'story_ring',
        order: 10,
        feature: 'chat_stories',
        builder: ChatAvatarStatus(
          wrap: (context, {required userId, required avatar, required otherwise}) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => unseen ? played.add(userId) : otherwise(),
            child: avatar,
          ),
        ),
      ));
    });

    testWidgets('the first tap plays an unseen status, not the profile', (tester) async {
      await tester.pumpWidget(_bubble(senderUserId: _sender));
      await tester.tap(_avatar);
      await tester.pump();
      expect(played, [9]);
      expect(profilesOpened, isEmpty);
    });

    testWidgets('once watched, the tap opens the profile', (tester) async {
      unseen = false;
      await tester.pumpWidget(_bubble(senderUserId: _sender));
      await tester.tap(_avatar);
      await tester.pump();
      expect(played, isEmpty);
      expect(profilesOpened, ['9']);
    });
  });
}
