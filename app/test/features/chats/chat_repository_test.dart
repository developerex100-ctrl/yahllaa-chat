
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';

import 'support/fake_realtime_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;
  const me = 100;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
  });

  tearDown(() async => db.close());

  SyncEngine makeEngine() => SyncEngine(
        http: http,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (roomId, sinceSeq) =>
            '/rooms/$roomId/messages?since_seq=$sinceSeq',
      );

  ChatRepository makeRepo({
    void Function()? onEnqueued,
    int Function()? clock,
  }) =>
      ChatRepository(
        roomsDao: db.roomsDao,
        messagesDao: db.messagesDao,
        outboxDao: db.outboxDao,
        mediaUploadsDao: db.mediaUploadsDao,
        syncEngine: makeEngine(),
        currentUserId: () => me,
        onEnqueued: onEnqueued,
        clock: clock,
      );

  Future<int> seedRoom(int serverRoomId) => db.roomsDao.insertRoom(
        RoomsCompanion.insert(
          type: RoomType.dm,
          serverRoomId: Value(serverRoomId),
        ),
      );

  Response<dynamic> withMessages(List<Map<String, dynamic>> msgs) =>
      Response<dynamic>(
        requestOptions: RequestOptions(path: '/sync'),
        statusCode: 200,
        data: {'data': msgs},
      );

  test('a reply keeps the quote of the message it answers from the first moment, with its author and its words', () async {
    final localId = await seedRoom(1);
    await db.messagesDao.insertPending(MessagesCompanion(
      clientKey: const Value('orig'),
      roomId: Value(localId),
      senderId: const Value(7),
      kind: const Value(MessageKind.user),
      type: const Value(MessageContentType.text),
      body: const Value('where are you'),
      serverMessageId: const Value(555),
      createdAtClient: const Value(1),
      state: const Value(MessageState.sent),
    ));
    final repo = makeRepo();

    final sent = await repo.send(roomLocalId: localId, peerUserId: 7, body: 'on my way', replyToServerMessageId: 555);

    final row = await db.messagesDao.findByClientKey(sent.clientKey);
    final quote = jsonDecode(row!.replyPreviewJson!) as Map<String, dynamic>;
    expect(quote['messageId'], 555);
    expect(quote['messageUserId'], 7);
    expect(quote['message'], 'where are you');
    final plain = await repo.send(roomLocalId: localId, peerUserId: 7, body: 'no quote');
    expect((await db.messagesDao.findByClientKey(plain.clientKey))!.replyPreviewJson, isNull);
  });

  test('send writes an optimistic pending row and a matching outbox op',
      () async {
    final localId = await seedRoom(1);
    var kicked = 0;
    final repo = makeRepo(onEnqueued: () => kicked++);

    final sent = await repo.send(
      roomLocalId: localId,
      peerUserId: 7,
      body: 'hello',
    );

    expect(sent.alreadyQueued, isFalse);
    expect(sent.clientKey, isNotEmpty);

    final row = await db.messagesDao.findByClientKey(sent.clientKey);
    expect(row, isNotNull);
    expect(row!.state, MessageState.pending);
    expect(row.body, 'hello');
    expect(row.senderId, me);
    expect(row.serverSeq, isNull);

    final ops = await db.outboxDao.dueOps(nowMs: 1 << 50);
    expect(ops.length, 1);
    expect(ops.first.clientKey, sent.clientKey);
    expect(ops.first.opType, OutboxOpType.sendMsg);
    final payload = jsonDecode(ops.first.payloadJson) as Map<String, dynamic>;
    expect(payload['client_key'], sent.clientKey);
    expect(payload['message'], 'hello');
    expect(payload['user_id'], 7);
    expect(payload['type'], 'text');

    expect(kicked, 1);
  });

  test('double-send with the same client_key does not duplicate', () async {
    final localId = await seedRoom(1);
    var kicked = 0;
    final repo = makeRepo(onEnqueued: () => kicked++);

    final first = await repo.send(
      roomLocalId: localId,
      peerUserId: 7,
      body: 'dup',
      clientKey: 'fixed-uid',
    );
    final second = await repo.send(
      roomLocalId: localId,
      peerUserId: 7,
      body: 'dup',
      clientKey: 'fixed-uid',
    );

    expect(first.alreadyQueued, isFalse);
    expect(second.alreadyQueued, isTrue);

    final rows = await repo.conversation(localId, limit: 100);
    expect(rows.length, 1);
    final ops = await db.outboxDao.dueOps(nowMs: 1 << 50);
    expect(ops.length, 1);
    expect(kicked, 1);
  });

  test('server echo dedups onto the optimistic row by client_key', () async {
    final localId = await seedRoom(1);
    final repo = makeRepo();

    final sent = await repo.send(
      roomLocalId: localId,
      peerUserId: 7,
      body: 'echo',
    );

    const mapper = RealtimeMessageMapper();
    final companion = mapper.toCompanion({
      'id': 555,
      'client_key': sent.clientKey,
      'server_seq': 9,
      'chat_room_id': 1,
      'user_id': me,
      'type': 'text',
      'message': 'echo',
      'created_at': 1700000000000,
    }, roomLocalId: localId);
    await db.messagesDao.upsertFromServer(companion!);

    final rows = await repo.conversation(localId, limit: 100);
    expect(rows.length, 1);
    expect(rows.first.serverMessageId, 555);
    expect(rows.first.serverSeq, 9);
  });

  test('openConversation creates the room and pulls the REST delta', () async {
    http.onGet = (path) async {
      expect(path, contains('since_seq=0'));
      return withMessages([
        {
          'id': 1,
          'client_key': 'srv-1',
          'server_seq': 1,
          'chat_room_id': 42,
          'user_id': 7,
          'type': 'text',
          'message': 'hi from peer',
          'created_at': 1700000000000,
        },
      ]);
    };

    final repo = makeRepo();
    final ref = await repo.openConversation(serverRoomId: 42, peerUserId: 7);

    expect(ref.serverRoomId, 42);
    final rows = await repo.conversation(ref.localId, limit: 100);
    expect(rows.length, 1);
    expect(rows.first.body, 'hi from peer');
    expect(http.getCalls.length, 1);
  });

  test('olderPage is keyset (server_seq < cursor), bounded and newest-first',
      () async {
    final localId = await seedRoom(1);
    const mapper = RealtimeMessageMapper();
    for (var seq = 1; seq <= 5; seq++) {
      await db.messagesDao.upsertFromServer(mapper.toCompanion({
        'id': seq,
        'client_key': 'm-$seq',
        'server_seq': seq,
        'chat_room_id': 1,
        'user_id': 7,
        'type': 'text',
        'message': 'm$seq',
        'created_at': 1700000000000 + seq,
      }, roomLocalId: localId)!);
    }
    final repo = makeRepo();

    final page = await repo.olderPage(
      roomLocalId: localId,
      beforeServerSeq: 4,
      limit: 2,
    );
    expect(page.map((m) => m.serverSeq), [3, 2]);
  });

  test('retry flips a failed message back to pending and re-enqueues', () async {
    final localId = await seedRoom(1);
    final repo = makeRepo();

    final sent = await repo.send(
      roomLocalId: localId,
      peerUserId: 7,
      body: 'will-fail',
    );
    await db.outboxDao.removeByClientKey(sent.clientKey);
    await db.messagesDao.markFailed(sent.clientKey);

    await repo.retry(sent.clientKey);

    final row = await db.messagesDao.findByClientKey(sent.clientKey);
    expect(row!.state, MessageState.pending);
    final ops = await db.outboxDao.dueOps(nowMs: 1 << 50);
    expect(ops.length, 1);
    expect(ops.first.clientKey, sent.clientKey);
  });

  test('retry on an already-delivered message is a no-op', () async {
    final localId = await seedRoom(1);
    final repo = makeRepo();
    final sent =
        await repo.send(roomLocalId: localId, peerUserId: 7, body: 'done');
    await db.messagesDao.markSent(
      clientKey: sent.clientKey,
      serverMessageId: 1,
      serverSeq: 1,
    );
    await db.outboxDao.removeByClientKey(sent.clientKey);

    await repo.retry(sent.clientKey);

    final row = await db.messagesDao.findByClientKey(sent.clientKey);
    expect(row!.state, MessageState.sent);
    final ops = await db.outboxDao.dueOps(nowMs: 1 << 50);
    expect(ops, isEmpty);
  });

  test('markRead advances the room high-water-mark', () async {
    final localId = await seedRoom(1);
    const mapper = RealtimeMessageMapper();
    await db.messagesDao.upsertFromServer(mapper.toCompanion({
      'id': 1,
      'client_key': 'r-1',
      'server_seq': 5,
      'chat_room_id': 1,
      'user_id': 7,
      'type': 'text',
      'message': 'unread',
      'created_at': 1700000000000,
    }, roomLocalId: localId)!);
    await db.roomsDao.applyIncomingMessageMeta(
      roomLocalId: localId,
      lastMessageLocalId: 1,
      serverSeq: 5,
      serverCreatedAt: 1700000000000,
      incrementUnread: true,
    );
    final repo = makeRepo();

    await repo.markRead(roomLocalId: localId, upToSeq: 5);

    final room = await db.roomsDao.findByLocalId(localId);
    expect(room!.myLastReadSeq, 5);
    expect(room.unreadCount, 0);
  });

  group('the word filter (owner 11-21: a chat is between people, nothing in it is forbidden)', () {
    setUp(() => Places.register(
        'word_filter.check',
        PlaceEntry(id: 'word_filter', data: {
          'allows': (String text) => !text.toLowerCase().contains('damn'),
        })));
    tearDown(() => Places.clearPlace('word_filter.check'));

    test('a word on the forbidden list is sent and queued like any other, a reply too', () async {
      final room = await seedRoom(7);
      final repo = makeRepo();

      final sent = await repo.send(roomLocalId: room, peerUserId: 5, body: 'well Damn it');
      await repo.send(
        roomLocalId: room,
        peerUserId: 5,
        body: 'damn',
        replyToServerMessageId: 3,
      );

      expect(sent.alreadyQueued, isFalse);
      expect(await repo.conversation(room), hasLength(2));
      expect(await db.outboxDao.dueOps(nowMs: 1 << 40), hasLength(2));
    });
  });

  group('the rooms list sync', () {
    test('a network failure ends the sync with 0 and a report, it does not throw into whoever fired it', () async {
      http.onGet = (path) async => throw DioException(requestOptions: RequestOptions(path: path), type: DioExceptionType.connectionError);
      final reports = <String>[];
      final engine = SyncEngine(
        http: http,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
        roomsListUrl: '/sync/rooms',
        onRecoverableDbError: (e, s, context) => reports.add(context),
      );

      expect(await engine.syncRoomsList(), 0);
      expect(reports, hasLength(1));
      expect(await engine.syncRoomsList(), 0, reason: 'and the next sync is not blocked by the failed one');
    });
  });
}
