import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:general/src/features/chats/common/message_content_type.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/message_icon_type.dart';
import 'package:general/src/features/messages/data/mappers/drift_message_mapper.dart';
import 'package:general/src/features/messages/presentation/messages/view/widgets/unsupported_message_bubble.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:drift/drift.dart' show Value;

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

void main() {
  setUpAll(() => initializeDateFormatting());

  group('the kind of an incoming message', () {
    test('the chat\'s own kinds keep their kind', () {
      expect(MessageContentType.fromWire('img'), MessageContentType.image);
      expect(MessageContentType.fromWire('voice'), MessageContentType.audio);
      expect(MessageContentType.fromWire('video'), MessageContentType.video);
      expect(MessageContentType.fromWire('message'), MessageContentType.text);
      expect(MessageContentType.fromWire('text'), MessageContentType.text);
      expect(MessageContentType.fromWire(null), MessageContentType.text);
      expect(MessageContentType.fromWire('file'), MessageContentType.text);
    });

    test('a kind no feature of this build registered is unsupported', () {
      expect(MessageContentType.fromWire('reel_share'), MessageContentType.unsupported);
      expect(MessageContentType.fromWire('some_card_nobody_registered'), MessageContentType.unsupported);
      expect(MessageContentType.unsupported.listWire, 'unsupported');
    });

    test('a stored row of an unsupported kind comes back unsupported and reaches the bubble as that', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(900)));
      final comp = const RealtimeMessageMapper().toCompanion(
        {'id': 41, 'room_id': 900, 'server_seq': 1, 'user_id': 7, 'type': 'reel_share', 'message': 'share_reel:KEY:x\n:12:Reel', 'created_at': '2026-11-02T04:41:20Z'},
        roomLocalId: room,
      );
      await db.messagesDao.upsertFromServer(comp!);
      final row = (await db.messagesDao.findByServerMessageId(41))!;

      expect(row.type, MessageContentType.unsupported);
      expect(DriftMessageMapper.toEntity(row, currentUserId: 5).type, 'unsupported');
    });

    test('a system line never turns unsupported', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(901)));
      final comp = const RealtimeMessageMapper().toCompanion(
        {'id': 42, 'room_id': 901, 'server_seq': 1, 'user_id': 7, 'kind': 'system', 'type': 'group_renamed', 'message': 'renamed'},
        roomLocalId: room,
      );
      await db.messagesDao.upsertFromServer(comp!);

      expect((await db.messagesDao.findByServerMessageId(42))!.type, MessageContentType.text);
    });
  });

  testWidgets('the bubble says the message is not supported, and does not show a body', (tester) async {
    await tester.pumpWidget(_host(const UnsupportedMessageBubble(isMe: false, createdAt: '2026-11-02T04:41:20Z')));

    expect(find.text('Unsupported message'), findsOneWidget);
    expect(find.textContaining('share_reel'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the list preview of an unsupported message is the same sentence, not the wire', (tester) async {
    await tester.pumpWidget(_host(const MessageIconType(type: 'unsupported', message: 'share_reel:KEY:x')));

    expect(find.text('Unsupported message'), findsOneWidget);
    expect(find.textContaining('share_reel'), findsNothing);
  });
}
