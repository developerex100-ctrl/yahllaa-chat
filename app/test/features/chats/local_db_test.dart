import 'dart:io';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';



void main_0() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> seedRoom({int? serverRoomId}) {
    return db.roomsDao.insertRoom(RoomsCompanion.insert(
      type: RoomType.dm,
      serverRoomId: Value(serverRoomId),
    ));
  }

  MessagesCompanion msg({
    required String clientKey,
    required int roomId,
    int? serverMessageId,
    int? serverSeq,
    int createdAtClient = 0,
    MessageState state = MessageState.pending,
    String body = 'hi',
  }) {
    return MessagesCompanion.insert(
      clientKey: clientKey,
      roomId: roomId,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: createdAtClient,
      state: state,
      serverMessageId: Value(serverMessageId),
      serverSeq: Value(serverSeq),
      body: Value(body),
    );
  }

  group('MessagesDao', () {
    test('upsertFromServer dedups by server_message_id when uid differs',
        () async {
      final room = await seedRoom();
      await db.messagesDao.upsertFromServer(
        msg(
          clientKey: 'c1',
          roomId: room,
          serverMessageId: 900,
          serverSeq: 5,
          state: MessageState.sent,
        ),
      );

      await db.messagesDao.upsertFromServer(
        msg(
          clientKey: 'c2',
          roomId: room,
          serverMessageId: 900,
          serverSeq: 5,
          state: MessageState.delivered,
        ),
      );

      final all = await db.messagesDao.watchRoomMessages(room).first;
      expect(all, hasLength(1), reason: 'same server_message_id -> one row');
      expect(all.single.state, MessageState.delivered);
    });

    test('stream orders confirmed by server_seq DESC, pending on top',
        () async {
      final room = await seedRoom();
      await db.messagesDao.upsertFromServer(msg(
          clientKey: 's1',
          roomId: room,
          serverMessageId: 1,
          serverSeq: 1,
          state: MessageState.sent));
      await db.messagesDao.upsertFromServer(msg(
          clientKey: 's2',
          roomId: room,
          serverMessageId: 2,
          serverSeq: 2,
          state: MessageState.sent));
      await db.messagesDao.insertPending(
          msg(clientKey: 'p1', roomId: room, createdAtClient: 9999));

      final list = await db.messagesDao.watchRoomMessages(room).first;
      expect(list.map((m) => m.clientKey).toList(), ['p1', 's2', 's1']);
    });

    test('maxServerSeq returns highest stored seq for gap detection',
        () async {
      final room = await seedRoom();
      await db.messagesDao.upsertFromServer(msg(
          clientKey: 'a',
          roomId: room,
          serverMessageId: 1,
          serverSeq: 7,
          state: MessageState.sent));
      await db.messagesDao.upsertFromServer(msg(
          clientKey: 'b',
          roomId: room,
          serverMessageId: 2,
          serverSeq: 3,
          state: MessageState.sent));
      await db.messagesDao.insertPending(msg(clientKey: 'c', roomId: room));

      expect(await db.messagesDao.maxServerSeq(room), 7);
    });

  });

  group('RoomsDao', () {
    test(
        'upsertByServerRoomId deletes orphan DM row for same peer (no duplicate)',
        () async {
      final orphan = await db.roomsDao.upsertByServerRoomId(
        RoomsCompanion.insert(
          type: RoomType.dm,
          serverRoomId: const Value(0),
          peerUserId: const Value(7),
        ),
      );
      final real = await db.roomsDao.upsertByServerRoomId(
        RoomsCompanion.insert(
          type: RoomType.dm,
          serverRoomId: const Value(42),
          peerUserId: const Value(7),
        ),
      );
      expect(real, isNot(orphan));
      expect(await db.roomsDao.findByLocalId(orphan), isNull);
      final rooms = await db.roomsDao.watchRoomsWithLast().first;
      final forPeer =
          rooms.where((r) => r.room.peerUserId == 7).toList();
      expect(forPeer.length, 1);
      expect(forPeer.first.room.serverRoomId, 42);
    });

    test('applyIncomingMessageMeta bumps seq + unread', () async {
      final room = await seedRoom(serverRoomId: 1);
      await db.roomsDao.applyIncomingMessageMeta(
        roomLocalId: room,
        lastMessageLocalId: 123,
        serverSeq: 5,
        serverCreatedAt: 1000,
        incrementUnread: true,
      );
      final r = await db.roomsDao.findByLocalId(room);
      expect(r!.lastServerSeq, 5);
      expect(r.lastMessageLocalId, 123);
      expect(r.unreadCount, 1);
    });

  });

  group('OutboxDao', () {
    test('dueOps returns FIFO and respects next_retry_at backoff', () async {
      const now = 1000;
      await db.outboxDao.enqueue(OutboxCompanion.insert(
        opType: OutboxOpType.sendMsg,
        clientKey: 'a',
        roomId: 1,
        payloadJson: '{}',
        createdAt: 1,
      ));
      await db.outboxDao.enqueue(OutboxCompanion.insert(
        opType: OutboxOpType.sendMsg,
        clientKey: 'b',
        roomId: 1,
        payloadJson: '{}',
        createdAt: 2,
        nextRetryAt: const Value(5000),
      ));
      await db.outboxDao.enqueue(OutboxCompanion.insert(
        opType: OutboxOpType.sendMsg,
        clientKey: 'c',
        roomId: 1,
        payloadJson: '{}',
        createdAt: 3,
      ));

      final due = await db.outboxDao.dueOps(nowMs: now);
      expect(due.map((o) => o.clientKey).toList(), ['a', 'c']);
    });

    test('recordFailure increments attempts and schedules retry', () async {
      final id = await db.outboxDao.enqueue(OutboxCompanion.insert(
        opType: OutboxOpType.sendMsg,
        clientKey: 'a',
        roomId: 1,
        payloadJson: '{}',
        createdAt: 1,
      ));
      await db.outboxDao
          .recordFailure(localId: id, nextRetryAt: 9999, error: 'net');
      final row = await db.outboxDao.findByClientKey('a');
      expect(row!.attempts, 1);
      expect(row.nextRetryAt, 9999);
      expect(row.lastError, 'net');
    });
  });

  group('reactive streams', () {
    test('watchRoomMessages re-emits on a post-subscription insert', () async {
      final room = await seedRoom();
      final emissions = <int>[];
      final sub = db.messagesDao
          .watchRoomMessages(room)
          .listen((rows) => emissions.add(rows.length));

      await Future<void>.delayed(const Duration(milliseconds: 20));
      await db.messagesDao
          .insertPending(msg(clientKey: 'r1', roomId: room));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await db.messagesDao.upsertFromServer(msg(
          clientKey: 'r2',
          roomId: room,
          serverMessageId: 1,
          serverSeq: 1,
          state: MessageState.sent));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await sub.cancel();
      expect(emissions, [0, 1, 2]);
    });
  });

  group('MediaUploadsDao', () {
    test('upsert + state transitions by client_key', () async {
      await db.mediaUploadsDao.upsert(MediaUploadsCompanion.insert(
        clientKey: 'm1',
        localPath: '/tmp/a.jpg',
        uploadState: MediaUploadState.queued,
      ));
      await db.mediaUploadsDao
          .updateProgress(clientKey: 'm1', bytesSent: 50, state: MediaUploadState.uploading);
      await db.mediaUploadsDao
          .markDone(clientKey: 'm1', remoteUrl: 'https://x/a.jpg');

      final m = await db.mediaUploadsDao.findByClientKey('m1');
      expect(m!.uploadState, MediaUploadState.done);
      expect(m.remoteUrl, 'https://x/a.jpg');
      expect(m.bytesSent, 50);
    });
  });
}




void main_1() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> seedRoom({int? serverRoomId, int? peerUserId}) {
    return db.roomsDao.insertRoom(RoomsCompanion.insert(
      type: RoomType.dm,
      serverRoomId: Value(serverRoomId),
      peerUserId: Value(peerUserId),
    ));
  }

  Future<int> insertMsg({
    required String clientKey,
    required int roomId,
    int? serverMessageId,
    int? serverSeq,
    int senderId = 7,
    MessageContentType type = MessageContentType.text,
    String? body = 'hello',
    MessageState state = MessageState.sent,
    String? serverStatus,
    MessageDeleteState deleteState = MessageDeleteState.none,
  }) {
    return db.messagesDao.upsertFromServer(MessagesCompanion.insert(
      clientKey: clientKey,
      roomId: roomId,
      kind: MessageKind.user,
      type: type,
      createdAtClient: 0,
      state: state,
      serverMessageId: Value(serverMessageId),
      serverSeq: Value(serverSeq),
      senderId: Value(senderId),
      body: Value(body),
      serverStatus: Value(serverStatus),
      deleteState: Value(deleteState),
    ));
  }

  group('denormalized last-message preview (#20)', () {
    test('applyIncomingMessageMeta writes the preview; list reads it w/o a join',
        () async {
      final room = await seedRoom(serverRoomId: 1);
      final localId = await insertMsg(
        clientKey: 'm1',
        roomId: room,
        serverMessageId: 100,
        serverSeq: 5,
        body: 'ping',
        serverStatus: 'sent',
        senderId: 42,
      );

      await db.roomsDao.applyIncomingMessageMeta(
        roomLocalId: room,
        lastMessageLocalId: localId,
        serverSeq: 5,
        serverCreatedAt: 1000,
        incrementUnread: true,
      );

      final rows = await db.roomsDao.watchRoomsWithLast().first;
      expect(rows, hasLength(1));
      final preview = rows.single.preview;
      expect(rows.single.last, isNull, reason: 'live path carries no join row');
      expect(preview.text, 'ping');
      expect(preview.type, MessageContentType.text);
      expect(preview.senderId, 42);
      expect(preview.serverMessageId, 100);
      expect(preview.status, 'sent');
      expect(preview.state, MessageState.sent);
      expect(preview.deleteState, MessageDeleteState.none);
    });

    test('media body denormalizes type so the list shows the right glyph',
        () async {
      final room = await seedRoom(serverRoomId: 2);
      final localId = await insertMsg(
        clientKey: 'v1',
        roomId: room,
        serverMessageId: 200,
        serverSeq: 3,
        type: MessageContentType.image,
        body: null,
      );
      await db.roomsDao.applyIncomingMessageMeta(
        roomLocalId: room,
        lastMessageLocalId: localId,
        serverSeq: 3,
        serverCreatedAt: 10,
      );

      final r = await db.roomsDao.findByLocalId(room);
      expect(r!.lastPreviewType, MessageContentType.image.index);
      expect(r.lastPreviewText, isNull);
    });

    test('applyOutgoingMessageMeta denormalizes a pending own message',
        () async {
      final room = await seedRoom(serverRoomId: 3);
      final localId = await db.messagesDao.insertPending(
        MessagesCompanion.insert(
          clientKey: 'p1',
          roomId: room,
          kind: MessageKind.user,
          type: MessageContentType.text,
          createdAtClient: 50,
          state: MessageState.pending,
          senderId: const Value(7),
          body: const Value('draft sent'),
        ),
      );
      await db.roomsDao.applyOutgoingMessageMeta(
        roomLocalId: room,
        lastMessageLocalId: localId,
        createdAtClient: 50,
      );

      final preview = (await db.roomsDao.watchRoomsWithLast().first).single.preview;
      expect(preview.text, 'draft sent');
      expect(preview.state, MessageState.pending);
      expect(preview.senderId, 7);
    });

  });

  group('schema v5 -> v6 upgrade (onCreate == onUpgrade)', () {
    test('upgrade adds the preview columns + every index and backfills',
        () async {
      final raw = sqlite3.openInMemory();
      raw.execute('PRAGMA user_version = 5');
      raw.execute('''
        CREATE TABLE rooms (
          local_id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          server_room_id INTEGER UNIQUE,
          type INTEGER NOT NULL,
          title TEXT,
          avatar_url TEXT,
          peer_user_id INTEGER,
          group_id INTEGER,
          member_count INTEGER NOT NULL DEFAULT 0,
          last_message_local_id INTEGER,
          last_server_seq INTEGER NOT NULL DEFAULT 0,
          my_last_read_seq INTEGER NOT NULL DEFAULT 0,
          unread_count INTEGER NOT NULL DEFAULT 0,
          muted_until INTEGER,
          draft_text TEXT,
          is_archived INTEGER NOT NULL DEFAULT 0,
          my_role TEXT,
          updated_at INTEGER
        )
      ''');
      raw.execute(
          'CREATE TABLE sync_state (room_id INTEGER NOT NULL PRIMARY KEY, last_known_seq INTEGER NOT NULL DEFAULT 0, epoch TEXT, last_synced_at INTEGER)');
      raw.execute('''
        CREATE TABLE messages (
          local_id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          client_key TEXT NOT NULL UNIQUE,
          server_message_id INTEGER UNIQUE,
          room_id INTEGER NOT NULL,
          server_seq INTEGER,
          sender_id INTEGER,
          kind INTEGER NOT NULL,
          system_event TEXT,
          type INTEGER NOT NULL,
          body TEXT,
          reply_to_client_key TEXT,
          created_at_client INTEGER NOT NULL,
          server_created_at INTEGER,
          state INTEGER NOT NULL,
          delete_state INTEGER NOT NULL DEFAULT 0,
          server_status TEXT,
          reacts_json TEXT,
          attachment_json TEXT,
          reply_preview_json TEXT
        )
      ''');
      raw.execute('''
        CREATE TABLE outbox (
          local_id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          op_type INTEGER NOT NULL,
          client_key TEXT NOT NULL,
          room_id INTEGER NOT NULL,
          payload_json TEXT NOT NULL,
          media_local_ref TEXT,
          attempts INTEGER NOT NULL DEFAULT 0,
          next_retry_at INTEGER,
          last_error TEXT,
          created_at INTEGER NOT NULL
        )
      ''');
      raw.execute(
          "INSERT INTO messages (local_id, client_key, server_message_id, "
          "room_id, server_seq, sender_id, kind, type, body, created_at_client, "
          "state, delete_state, server_status) VALUES "
          "(1, 'u1', 500, 1, 4, 9, 0, 0, 'restored', 0, 1, 0, 'sent')");
      raw.execute(
          "INSERT INTO rooms (local_id, server_room_id, type, "
          "last_message_local_id, last_server_seq, updated_at) VALUES "
          "(1, 1, 0, 1, 4, 1234)");

      final upgraded = AppDatabase.forTesting(NativeDatabase.opened(raw));
      addTearDown(() async => upgraded.close());

      final names = (await upgraded
              .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'index'")
              .get())
          .map((r) => r.read<String>('name'))
          .toSet();
      expect(names, containsAll(<String>[
        'idx_messages_room_seq',
        'idx_messages_room_created',
        'idx_rooms_updated',
        'idx_rooms_peer',
        'idx_outbox_room_created',
        'idx_outbox_client_key',
        'idx_messages_body',
      ]), reason: 'onUpgrade must add every index onCreate adds');

      final room = await upgraded.roomsDao.findByLocalId(1);
      expect(room, isNotNull);
      expect(room!.lastPreviewText, 'restored');
      expect(room.lastPreviewServerMessageId, 500);
      expect(room.lastPreviewStatus, 'sent');
      expect(room.lastPreviewState, MessageState.sent.index);
      expect(room.lastPreviewType, MessageContentType.text.index);
      expect(room.lastPreviewDeleteState, MessageDeleteState.none.index);
      expect(room.updatedAt, 1234, reason: 'backfill must not reorder');

      final freshNames = (await db
              .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'index'")
              .get())
          .map((r) => r.read<String>('name'))
          .toSet();
      Set<String> idxOnly(Set<String> s) =>
          s.where((n) => n.startsWith('idx_')).toSet();
      expect(idxOnly(names), idxOnly(freshNames),
          reason: 'onCreate and onUpgrade converge on the same explicit indexes');
    });
  });

  group('schema 14 and older -> 15 upgrade (messages.edited_at, rooms.edits_synced_at)', () {
    Future<AppDatabase> upgrade(String tag, int version, void Function(Database raw) shape) async {
      final dir = Directory.systemTemp.createTempSync(tag);
      final file = File('${dir.path}/chat.sqlite');
      addTearDown(() => dir.deleteSync(recursive: true));
      final fresh = AppDatabase.forTesting(NativeDatabase(file));
      await fresh.customSelect('SELECT 1').get();
      await fresh.close();
      final raw = sqlite3.open(file.path);
      raw.execute('ALTER TABLE rooms DROP COLUMN edits_synced_at');
      raw.execute('ALTER TABLE messages DROP COLUMN edited_at');
      shape(raw);
      raw.execute("INSERT INTO rooms (local_id, server_room_id, type, title, member_count, updated_at) VALUES (1, 11, 2, 'News', 0, 1234)");
      raw.execute("INSERT INTO messages (local_id, client_key, room_id, kind, type, created_at_client, state, body, server_message_id, server_seq) VALUES (1,'k',1,0,0,5,1,'hello',77,1)");
      raw.execute('PRAGMA user_version = $version');
      raw.dispose();
      final db = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(() async => db.close());
      return db;
    }

    test('a v14 database keeps its rows; the new columns are NULL', () async {
      final db = await upgrade('chat_v14_', 14, (_) {});
      final room = (await db.roomsDao.findByLocalId(1))!;
      final message = (await db.messagesDao.findByServerMessageId(77))!;
      expect([room.title, room.editsSyncedAt, message.body, message.editedAt], ['News', null, 'hello', null]);
    });

    test('a v10 database gets editsSyncedAt as NULL, never the column name as text, and the room reads', () async {
      final db = await upgrade('chat_v10e_', 10, (raw) {
        raw.execute('ALTER TABLE rooms DROP COLUMN last_preview_sender_name');
        raw.execute('ALTER TABLE rooms DROP COLUMN hide_members_count');
      });
      final room = (await db.roomsDao.findByLocalId(1))!;
      expect([room.title, room.editsSyncedAt], ['News', null]);
      final raw = await db.customSelect('SELECT typeof(edits_synced_at) AS t FROM rooms').getSingle();
      expect(raw.read<String>('t'), 'null');
    });
  });

  group('schema v10 -> v11 upgrade (rooms.is_archived is gone)', () {
    test('a v10 database keeps its rooms and loses only the dead column and its index', () async {
      final dir = Directory.systemTemp.createTempSync('chat_v10_');
      final file = File('${dir.path}/chat.sqlite');
      addTearDown(() => dir.deleteSync(recursive: true));
      final fresh = AppDatabase.forTesting(NativeDatabase(file));
      await fresh.customSelect('SELECT 1').get();
      await fresh.close();
      final raw = sqlite3.open(file.path);
      raw.execute('ALTER TABLE rooms ADD COLUMN is_archived INTEGER NOT NULL DEFAULT 0');
      raw.execute('DROP INDEX idx_rooms_updated');
      raw.execute('CREATE INDEX idx_rooms_archived_updated ON rooms (is_archived, updated_at DESC)');
      raw.execute("INSERT INTO rooms (local_id, server_room_id, type, title, unread_count, pinned_at, updated_at, is_archived) VALUES (1, 11, 0, 'Sara', 3, 99, 1234, 0)");
      raw.execute('PRAGMA user_version = 10');
      raw.dispose();

      final upgraded = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(() async => upgraded.close());

      final room = await upgraded.roomsDao.findByLocalId(1);
      expect(room, isNotNull);
      expect(room!.title, 'Sara');
      expect(room.unreadCount, 3);
      expect(room.pinnedAt, 99);
      expect(room.updatedAt, 1234);

      final columns = (await upgraded.customSelect('PRAGMA table_info(rooms)').get()).map((r) => r.read<String>('name')).toSet();
      expect(columns, isNot(contains('is_archived')));
      final indexes = (await upgraded.customSelect("SELECT name FROM sqlite_master WHERE type = 'index'").get()).map((r) => r.read<String>('name')).toSet();
      expect(indexes, contains('idx_rooms_updated'));
      expect(indexes, isNot(contains('idx_rooms_archived_updated')));
    });

    test('a v9 database gets lastPreviewSenderName as empty (NULL), never the column name as text', () async {
      final dir = Directory.systemTemp.createTempSync('chat_v9_');
      final file = File('${dir.path}/chat.sqlite');
      addTearDown(() => dir.deleteSync(recursive: true));
      final fresh = AppDatabase.forTesting(NativeDatabase(file));
      await fresh.customSelect('SELECT 1').get();
      await fresh.close();
      final raw = sqlite3.open(file.path);
      raw.execute('ALTER TABLE rooms DROP COLUMN last_preview_sender_name');
      raw.execute('ALTER TABLE rooms DROP COLUMN pinned_at');
      raw.execute('ALTER TABLE rooms ADD COLUMN is_archived INTEGER NOT NULL DEFAULT 0');
      raw.execute('DROP INDEX idx_rooms_updated');
      raw.execute('CREATE INDEX idx_rooms_archived_updated ON rooms (is_archived, updated_at DESC)');
      raw.execute("INSERT INTO rooms (local_id, server_room_id, type, title, unread_count, updated_at, is_archived) VALUES (1, 11, 1, 'Team', 2, 1234, 0)");
      raw.execute('PRAGMA user_version = 9');
      raw.dispose();

      final upgraded = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(() async => upgraded.close());

      final room = await upgraded.roomsDao.findByLocalId(1);
      expect(room, isNotNull);
      expect(room!.title, 'Team');
      expect(room.lastPreviewSenderName, isNull, reason: 'an unknown column named in the copy turns into its own name as text');
      final raws = await upgraded.customSelect('SELECT last_preview_sender_name AS n FROM rooms').get();
      expect(raws.single.read<String?>('n'), isNull);
    });
  });

  group('schema 10, 12 and 13 -> 14 upgrade (rooms.hide_members_count and messages.forwarded)', () {
    Future<File> oldDb(String name, int version, {bool hasForwarded = false, bool hasHide = false}) async {
      final dir = Directory.systemTemp.createTempSync(name);
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/chat.sqlite');
      final fresh = AppDatabase.forTesting(NativeDatabase(file));
      await fresh.customSelect('SELECT 1').get();
      await fresh.close();
      final raw = sqlite3.open(file.path);
      if (!hasHide) raw.execute('ALTER TABLE rooms DROP COLUMN hide_members_count');
      if (!hasForwarded) raw.execute('ALTER TABLE messages DROP COLUMN forwarded');
      raw.execute("INSERT INTO rooms (local_id, server_room_id, type, title, member_count, updated_at) VALUES (1, 11, 2, 'News', 0, 1234)");
      raw.execute('PRAGMA user_version = $version');
      raw.dispose();
      return file;
    }

    Future<void> expectBothColumns(AppDatabase upgraded) async {
      final room = await upgraded.roomsDao.findByLocalId(1);
      expect(room!.title, 'News');
      expect(room.hideMembersCount, isFalse);
      final messageColumns = (await upgraded.customSelect('PRAGMA table_info(messages)').get()).map((r) => r.read<String>('name')).toSet();
      expect(messageColumns, contains('forwarded'));
    }

    for (final from in [10, 12]) {
      test('a v$from database keeps its channel and learns both columns', () async {
        final upgraded = AppDatabase.forTesting(NativeDatabase(await oldDb('chat_v${from}_', from)));
        addTearDown(() async => upgraded.close());
        await expectBothColumns(upgraded);
      });
    }

    test('a v13 database that has only messages.forwarded learns rooms.hide_members_count and loses nothing', () async {
      final upgraded = AppDatabase.forTesting(NativeDatabase(await oldDb('chat_v13f_', 13, hasForwarded: true)));
      addTearDown(() async => upgraded.close());
      await expectBothColumns(upgraded);
    });

    test('a v13 database that has only rooms.hide_members_count learns messages.forwarded and loses nothing', () async {
      final upgraded = AppDatabase.forTesting(NativeDatabase(await oldDb('chat_v13h_', 13, hasHide: true)));
      addTearDown(() async => upgraded.close());
      await expectBothColumns(upgraded);
    });

    test('a v13 database that has both columns is left as it is', () async {
      final upgraded = AppDatabase.forTesting(NativeDatabase(await oldDb('chat_v13b_', 13, hasForwarded: true, hasHide: true)));
      addTearDown(() async => upgraded.close());
      await expectBothColumns(upgraded);
    });
  });
}
void main_2() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> insertRoom({int? serverRoomId, int? peerUserId}) {
    return db.roomsDao.insertRoom(RoomsCompanion.insert(
      type: RoomType.dm,
      serverRoomId: Value(serverRoomId),
      peerUserId: Value(peerUserId),
    ));
  }

  Future<void> insertMsg({
    required String clientKey,
    required int roomId,
    int? serverSeq,
    int createdAtClient = 0,
  }) async {
    await db.messagesDao.insertPending(MessagesCompanion.insert(
      clientKey: clientKey,
      roomId: roomId,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: createdAtClient,
      state: MessageState.sent,
      serverSeq: Value(serverSeq),
      body: const Value('hi'),
    ));
  }

  Future<int> messageCountForRoom(int roomLocalId) async {
    final rows = await db.messagesDao.watchRoomMessages(roomLocalId).first;
    return rows.length;
  }

  Future<int> totalMessageCount() async {
    final rows = await db.select(db.messages).get();
    return rows.length;
  }

  group('B1 upsertByServerRoomId migrates orphan messages', () {
    test('orphan messages survive when the real room materializes', () async {
      final orphan = await insertRoom(serverRoomId: null, peerUserId: 42);
      await insertMsg(clientKey: 'm1', roomId: orphan, createdAtClient: 1);
      await insertMsg(clientKey: 'm2', roomId: orphan, createdAtClient: 2);

      final realLocalId = await db.roomsDao.upsertByServerRoomId(
        const RoomsCompanion(
          serverRoomId: Value(9001),
          type: Value(RoomType.dm),
          peerUserId: Value(42),
        ),
      );

      final orphanGone = await db.roomsDao.findByLocalId(orphan);
      expect(orphanGone, isNull);
      expect(await messageCountForRoom(realLocalId), 2);
      expect(await totalMessageCount(), 2);
    });

    test('duplicate client_uuid across rooms is skipped, not lost-and-aborted',
        () async {
      final orphan = await insertRoom(serverRoomId: null, peerUserId: 7);
      final real = await insertRoom(serverRoomId: 5000, peerUserId: 7);
      await insertMsg(clientKey: 'dup', roomId: orphan);
      await insertMsg(clientKey: 'dup', roomId: real);
      await insertMsg(clientKey: 'only-orphan', roomId: orphan);

      final realLocalId = await db.roomsDao.upsertByServerRoomId(
        const RoomsCompanion(
          serverRoomId: Value(5000),
          type: Value(RoomType.dm),
          peerUserId: Value(7),
        ),
      );
      expect(realLocalId, real);

      final bodies = await db.messagesDao.watchRoomMessages(real).first;
      final uuids = bodies.map((m) => m.clientKey).toSet();
      expect(uuids, containsAll(<String>{'dup', 'only-orphan'}));
      expect(await db.roomsDao.findByLocalId(orphan), isNull);
    });
  });

  group('B1 deleteOrphanDmRooms migrates before deleting', () {
    test('messages move to the real room; orphan removed', () async {
      final orphan = await insertRoom(serverRoomId: 0, peerUserId: 99);
      final real = await insertRoom(serverRoomId: 12345, peerUserId: 99);
      await insertMsg(clientKey: 'a', roomId: orphan);
      await insertMsg(clientKey: 'b', roomId: orphan);

      final removed = await db.roomsDao.deleteOrphanDmRooms();
      expect(removed, 1);
      expect(await db.roomsDao.findByLocalId(orphan), isNull);
      expect(await messageCountForRoom(real), 2);
      expect(await totalMessageCount(), 2);
    });

    test('orphan with no matching real room is left untouched', () async {
      final orphan = await insertRoom(serverRoomId: null, peerUserId: 1);
      await insertMsg(clientKey: 'x', roomId: orphan);

      final removed = await db.roomsDao.deleteOrphanDmRooms();
      expect(removed, 0);
      expect(await db.roomsDao.findByLocalId(orphan), isNotNull);
      expect(await messageCountForRoom(orphan), 1);
    });
  });

  group('B1 getOrCreateDmRoom is atomic and never duplicates a peer', () {
    test('serverRoomId>0 folds an existing orphan in with its messages',
        () async {
      final orphan = await insertRoom(serverRoomId: null, peerUserId: 55);
      await insertMsg(clientKey: 'g1', roomId: orphan);

      final localId = await db.roomsDao.getOrCreateDmRoom(
        serverRoomId: 7777,
        peerUserId: 55,
        title: 'Peer 55',
      );

      expect(await db.roomsDao.findByLocalId(orphan), isNull);
      expect(await messageCountForRoom(localId), 1);
      final room = await db.roomsDao.findByLocalId(localId);
      expect(room?.serverRoomId, 7777);
    });

    test('serverRoomId==0 reuses the peer existing room (no duplicate)',
        () async {
      final existing = await insertRoom(serverRoomId: 8888, peerUserId: 33);

      final localId = await db.roomsDao.getOrCreateDmRoom(
        serverRoomId: 0,
        peerUserId: 33,
        title: 'updated',
      );

      expect(localId, existing);
      final all = await db.select(db.rooms).get();
      expect(all.where((r) => r.peerUserId == 33), hasLength(1));
    });
  });

  group('B1 v7 schema recovery migrates stranded data on existing installs', () {
    test('orphan messages are recovered into the peer real room on upgrade',
        () async {
      final orphan = await insertRoom(serverRoomId: null, peerUserId: 21);
      final real = await insertRoom(serverRoomId: 4242, peerUserId: 21);
      await insertMsg(clientKey: 'r1', roomId: orphan);
      await insertMsg(clientKey: 'r2', roomId: orphan);
      await insertMsg(clientKey: 'r3', roomId: real);

      await db.runOrphanRecoveryForTest();

      expect(await db.roomsDao.findByLocalId(orphan), isNull);
      expect(await messageCountForRoom(real), 3);
      expect(await totalMessageCount(), 3);
    });
  });
}





void main_3() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File dbFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('e1_mig_test');
    dbFile = File(p.join(tempDir.path, 'e1_chat.sqlite'));
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('upgrade from v4 with delete_state already present does not crash',
      () async {
    var db = AppDatabase.forTesting(NativeDatabase(dbFile));
    await db.customStatement('SELECT 1');
    var cols = await db.customSelect('PRAGMA table_info(messages)').get();
    expect(cols.any((r) => r.data['name'] == 'delete_state'), isTrue);

    await db.customStatement('PRAGMA user_version = 4');
    await db.close();

    db = AppDatabase.forTesting(NativeDatabase(dbFile));
    cols = await db.customSelect('PRAGMA table_info(messages)').get();

    final deleteStateCols =
        cols.where((r) => r.data['name'] == 'delete_state').length;
    expect(deleteStateCols, 1);

    final roomCols = await db.customSelect('PRAGMA table_info(rooms)').get();
    expect(
      roomCols.any((r) => r.data['name'] == 'last_preview_text'),
      isTrue,
    );

    await db.close();
  });

  test('upgrade from v15 drops the conversation_members table nobody reads', () async {
    var db = AppDatabase.forTesting(NativeDatabase(dbFile));
    await db.customStatement('SELECT 1');
    expect(db.schemaVersion, 18);
    await db.customStatement('CREATE TABLE conversation_members (room_id INTEGER, user_id INTEGER)');
    await db.customStatement('PRAGMA user_version = 15');
    await db.close();

    db = AppDatabase.forTesting(NativeDatabase(dbFile));
    final tables = await db.customSelect("SELECT name FROM sqlite_master WHERE type = 'table'").get();
    expect(tables.any((r) => r.data['name'] == 'conversation_members'), isFalse);
    expect(tables.any((r) => r.data['name'] == 'messages'), isTrue, reason: 'the other tables stay');
    await db.close();
  });

  for (final from in [10, 14, 15]) {
    test('a file of v$from with the old columns, a child table of rooms and rows in every table opens at 18 with all its rows, an intact file and the old parts gone', () async {
      var db = AppDatabase.forTesting(NativeDatabase(dbFile));
      await db.customStatement('SELECT 1');
      final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(5)));
      await db.messagesDao.upsertFromServer(MessagesCompanion.insert(
        clientKey: 'c1',
        roomId: room,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: 1,
        state: MessageState.sent,
        serverMessageId: const Value(900),
        serverSeq: const Value(5),
        body: const Value('hello'),
      ));
      await db.customStatement("INSERT INTO outbox (op_type, client_key, room_id, payload_json, created_at) VALUES (0, 'o1', $room, '{}', 1)");
      for (final column in ['mime TEXT', 'width INTEGER', 'height INTEGER', 'duration_ms INTEGER', 'size_bytes INTEGER']) {
        await db.customStatement('ALTER TABLE media_uploads ADD COLUMN $column');
      }
      await db.customStatement('ALTER TABLE sync_state ADD COLUMN last_synced_at INTEGER');
      await db.customStatement("INSERT INTO media_uploads (client_key, local_path, upload_state, bytes_sent, mime, width, height, duration_ms, size_bytes) VALUES ('m1', '/a.jpg', 1, 40, 'image/jpeg', 640, 480, 10, 999)");
      await db.customStatement("INSERT INTO media_uploads (client_key, local_path, upload_state, bytes_sent) VALUES ('m2', '/b.jpg', 0, 0)");
      await db.customStatement('INSERT INTO sync_state (room_id, last_known_seq, last_synced_at) VALUES ($room, 33, 999)');
      await db.customStatement('CREATE TABLE conversation_members (room_id INTEGER NOT NULL REFERENCES rooms (local_id), user_id INTEGER NOT NULL, PRIMARY KEY (room_id, user_id))');
      await db.customStatement('INSERT INTO conversation_members (room_id, user_id) VALUES ($room, 1), ($room, 2)');
      await db.customStatement('PRAGMA user_version = $from');
      await db.close();

      db = AppDatabase.forTesting(NativeDatabase(dbFile));
      Future<int> count(String table) async => (await db.customSelect('SELECT COUNT(*) c FROM $table').getSingle()).read<int>('c');
      expect([await count('rooms'), await count('messages'), await count('outbox'), await count('media_uploads'), await count('sync_state')], [1, 1, 1, 2, 1]);
      final tables = (await db.customSelect("SELECT name FROM sqlite_master WHERE type = 'table'").get()).map((r) => r.read<String>('name')).toSet();
      expect(tables.contains('conversation_members'), isFalse);
      expect((await db.customSelect('PRAGMA integrity_check').getSingle()).data.values.first, 'ok');
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      expect((await db.customSelect('PRAGMA user_version').getSingle()).read<int>('user_version'), 18);
      for (final table in ['media_uploads', 'sync_state']) {
        final names = (await db.customSelect('PRAGMA table_info($table)').get()).map((r) => r.read<String>('name')).toSet();
        expect(names.intersection({'mime', 'width', 'height', 'duration_ms', 'size_bytes', 'last_synced_at'}), isEmpty, reason: table);
      }
      expect((await db.mediaUploadsDao.select(db.mediaUploads).get()).map((m) => m.clientKey).toSet(), {'m1', 'm2'});
      await db.syncStateDao.setCursor(roomId: room, lastKnownSeq: 40);
      expect((await db.syncStateDao.forRoom(room))!.lastKnownSeq, 40);
      await db.close();

      db = AppDatabase.forTesting(NativeDatabase(dbFile));
      expect(await count('media_uploads'), 2, reason: 'a second open, with nothing to upgrade, still reads them');
      await db.close();
    });
  }

  test('upgrade from v16 drops the media_uploads and sync_state columns nobody reads and keeps every row', () async {
    var db = AppDatabase.forTesting(NativeDatabase(dbFile));
    await db.customStatement('SELECT 1');
    for (final column in ['mime TEXT', 'width INTEGER', 'height INTEGER', 'duration_ms INTEGER', 'size_bytes INTEGER']) {
      await db.customStatement('ALTER TABLE media_uploads ADD COLUMN $column');
    }
    await db.customStatement('ALTER TABLE sync_state ADD COLUMN last_synced_at INTEGER');
    await db.customStatement("INSERT INTO media_uploads (client_key, local_path, upload_state, bytes_sent, mime, width) VALUES ('k1', '/a.jpg', 1, 40, 'image/jpeg', 640)");
    await db.customStatement('INSERT INTO sync_state (room_id, last_known_seq, last_synced_at) VALUES (7, 33, 999)');
    await db.customStatement('PRAGMA user_version = 16');
    await db.close();

    db = AppDatabase.forTesting(NativeDatabase(dbFile));
    final upload = await db.customSelect('SELECT client_key, local_path, upload_state, bytes_sent FROM media_uploads').getSingle();
    expect([upload.read<String>('client_key'), upload.read<String>('local_path'), upload.read<int>('upload_state'), upload.read<int>('bytes_sent')], ['k1', '/a.jpg', 1, 40]);
    final cursor = await db.syncStateDao.forRoom(7);
    expect(cursor!.lastKnownSeq, 33);
    for (final table in ['media_uploads', 'sync_state']) {
      final names = (await db.customSelect('PRAGMA table_info($table)').get()).map((r) => r.read<String>('name')).toSet();
      expect(names.intersection({'mime', 'width', 'height', 'duration_ms', 'size_bytes', 'last_synced_at'}), isEmpty, reason: table);
    }
    await db.close();
  });
}


void main() {
  group('local_db_dao', main_0);
  group('room_list_preview', main_1);
  group('orphan_message_migration', main_2);
  group('duplicate_column_migration', main_3);
}
