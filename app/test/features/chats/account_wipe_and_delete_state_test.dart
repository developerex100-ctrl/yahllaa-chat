
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppDatabase.wipeChatData (#6 cross-account leak)', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('wipes every chat table so the next account starts clean', () async {
      final room = await db.roomsDao.insertRoom(
        RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(10)),
      );

      await db.into(db.messages).insert(MessagesCompanion.insert(
            clientKey: 'c1',
            roomId: room,
            kind: MessageKind.user,
            type: MessageContentType.text,
            createdAtClient: 0,
            state: MessageState.sent,
            body: const Value('secret of account A'),
          ));
      await db.into(db.outbox).insert(OutboxCompanion.insert(
            opType: OutboxOpType.sendMsg,
            clientKey: 'o1',
            roomId: room,
            payloadJson: '{}',
            createdAt: 0,
          ));
      await db.into(db.mediaUploads).insert(MediaUploadsCompanion.insert(
            clientKey: 'm1',
            localPath: '/tmp/x.jpg',
            uploadState: MediaUploadState.queued,
          ));
      await db.into(db.syncState).insert(
            SyncStateCompanion.insert(roomId: Value(room)),
          );

      expect((await db.select(db.rooms).get()), isNotEmpty);
      expect((await db.select(db.messages).get()), isNotEmpty);
      expect((await db.select(db.outbox).get()), isNotEmpty);
      expect((await db.select(db.mediaUploads).get()), isNotEmpty);
      expect((await db.select(db.syncState).get()), isNotEmpty);

      await db.wipeChatData();

      expect((await db.select(db.rooms).get()), isEmpty);
      expect((await db.select(db.messages).get()), isEmpty);
      expect((await db.select(db.outbox).get()), isEmpty);
      expect((await db.select(db.mediaUploads).get()), isEmpty);
      expect((await db.select(db.syncState).get()), isEmpty);
    });

  });

  group('RealtimeMessageMapper deleteState (#5 delete-for-everyone)', () {
    const mapper = RealtimeMessageMapper();

    MessagesCompanion mapWith(Object? sender, Object? receiver) {
      final c = mapper.toCompanion(
        {
          'client_key': 'u1',
          'chat_room_id': 1,
          'message': 'hello',
          'sender_deleted': sender,
          'receiver_deleted': receiver,
        },
        roomLocalId: 1,
      );
      expect(c, isNotNull);
      return c!;
    }

    test('both sides deleted -> deletedForAll (survives resync)', () {
      final c = mapWith(true, true);
      expect(c.deleteState.present, isTrue);
      expect(c.deleteState.value, MessageDeleteState.deletedForAll);
    });

    test('accepts non-bool truthy encodings (1 / "1" / "true")', () {
      for (final pair in <List<Object?>>[
        [1, 1],
        ['1', '1'],
        ['true', 'true'],
      ]) {
        final c = mapWith(pair[0], pair[1]);
        expect(c.deleteState.present, isTrue, reason: 'for $pair');
        expect(c.deleteState.value, MessageDeleteState.deletedForAll,
            reason: 'for $pair');
      }
    });

    test('only one side deleted -> column left absent (preserves local state)',
        () {
      expect(mapWith(true, false).deleteState.present, isFalse);
      expect(mapWith(false, true).deleteState.present, isFalse);
      expect(mapWith(1, 0).deleteState.present, isFalse);
    });

  });
}
