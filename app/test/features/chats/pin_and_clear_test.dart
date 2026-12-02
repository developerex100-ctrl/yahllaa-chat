import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> room(int server, int updatedAt) => db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: RoomType.dm,
        serverRoomId: Value(server),
        updatedAt: Value(updatedAt),
      ));

  Future<int> say(int roomId, String key, int seq) async {
    final id = await db.messagesDao.into(db.messages).insert(MessagesCompanion.insert(
          clientKey: key,
          roomId: roomId,
          kind: MessageKind.user,
          type: MessageContentType.text,
          createdAtClient: seq,
          state: MessageState.sent,
          serverSeq: Value(seq),
          body: Value('m$seq'),
        ));
    await db.roomsDao.applyIncomingMessageMeta(
        roomLocalId: roomId, lastMessageLocalId: id, serverSeq: seq, serverCreatedAt: seq, incrementUnread: true);
    return id;
  }

  test('pinned rooms come first, the last pinned on top, then the newest', () async {
    final a = await room(1, 100);
    final b = await room(2, 300);
    final c = await room(3, 200);
    await db.roomsDao.setPinned(a, 10);
    await db.roomsDao.setPinned(c, 20);

    final order = (await db.roomsDao.watchRoomsWithLast().first).map((r) => r.room.localId).toList();
    expect(order, [c, a, b]);
    expect((await db.select(db.rooms).get()).where((r) => r.pinnedAt != null).length, 2);

    await db.roomsDao.setPinned(c, null);
    expect((await db.roomsDao.watchRoomsWithLast().first).map((r) => r.room.localId).toList(), [a, b, c]);
  });

  test('clearing keeps the row, drops the messages and the unread, and empties the preview', () async {
    final r = await room(1, 100);
    await say(r, 'k1', 1);
    await say(r, 'k2', 2);

    await db.roomsDao.clearHistory(r);

    final row = (await db.roomsDao.findByLocalId(r))!;
    expect(row.unreadCount, 0);
    expect(row.lastMessageLocalId, isNull);
    expect(row.lastPreviewText, isNull);
    expect(await db.select(db.messages).get(), isEmpty);
  });

  test('clearing through a sequence keeps what came after it, and the unread the server counted', () async {
    final r = await room(1, 100);
    await say(r, 'k1', 1);
    await say(r, 'k2', 2);
    await say(r, 'k3', 3);

    await db.roomsDao.clearHistory(r, throughSeq: 2);

    final left = await db.select(db.messages).get();
    expect(left.map((m) => m.body), ['m3']);
    final row = (await db.roomsDao.findByLocalId(r))!;
    expect(row.lastPreviewText, 'm3');
    expect(row.unreadCount, 3);
  });

  test('a message still waiting to be sent survives a clear', () async {
    final r = await room(1, 100);
    await say(r, 'k1', 1);
    await db.messagesDao.into(db.messages).insert(MessagesCompanion.insert(
          clientKey: 'pending',
          roomId: r,
          kind: MessageKind.user,
          type: MessageContentType.text,
          createdAtClient: 9,
          state: MessageState.pending,
          body: const Value('unsent'),
        ));

    await db.roomsDao.clearHistory(r);

    expect((await db.select(db.messages).get()).map((m) => m.body), ['unsent']);
  });
}
