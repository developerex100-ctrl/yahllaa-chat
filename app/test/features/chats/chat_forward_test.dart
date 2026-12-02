// test_feature: isolate
// "Forward": a copy of a message goes to another conversation marked forwarded, the request carries only which message
// (nothing is uploaded again), a deleted or missing message is not forwarded, and the flag survives the server's copy.

import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';

import 'support/fake_realtime_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  const me = 100;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  ChatRepository makeRepo() => ChatRepository(
        roomsDao: db.roomsDao,
        messagesDao: db.messagesDao,
        outboxDao: db.outboxDao,
        mediaUploadsDao: db.mediaUploadsDao,
        syncEngine: SyncEngine(
          http: FakeRealtimeHttp(),
          messagesDao: db.messagesDao,
          roomsDao: db.roomsDao,
          syncStateDao: db.syncStateDao,
          sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
        ),
        currentUserId: () => me,
      );

  Future<int> seedRoom(int serverId) => db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: Value(serverId)));

  Future<void> seedMessage(int roomId, {required int serverId, MessageDeleteState deleteState = MessageDeleteState.none}) =>
      db.messagesDao.insertPending(MessagesCompanion(
        clientKey: Value('src-$serverId'),
        serverMessageId: Value(serverId),
        roomId: Value(roomId),
        senderId: const Value(7),
        kind: const Value(MessageKind.user),
        type: const Value(MessageContentType.image),
        body: const Value('the beach'),
        attachmentJson: Value(jsonEncode({'file': 'chat/a.jpg', 'type': 'img'})),
        deleteState: Value(deleteState),
        createdAtClient: const Value(1),
        state: const Value(MessageState.sent),
      ));

  test('a forwarded picture is a pending copy marked forwarded and the request names only the source message', () async {
    final from = await seedRoom(1);
    final to = await seedRoom(2);
    await seedMessage(from, serverId: 50);

    final sent = await makeRepo().forward(sourceServerMessageId: 50, roomLocalId: to, peerUserId: 9);

    expect(sent, isNotNull);
    final copy = (await db.messagesDao.findByClientKey(sent!.clientKey))!;
    expect(copy.forwarded, isTrue);
    expect(copy.roomId, to);
    expect(copy.body, 'the beach');
    expect(copy.type, MessageContentType.image);
    expect(jsonDecode(copy.attachmentJson!)['file'], 'chat/a.jpg');
    final op = (await db.outboxDao.select(db.outboxDao.outbox).get()).single;
    final payload = jsonDecode(op.payloadJson) as Map<String, dynamic>;
    expect(payload['forward_of'], 50);
    expect(payload['user_id'], 9);
    expect(payload.containsKey('file'), isFalse, reason: 'nothing is uploaded again');
    expect(payload.containsKey('message'), isFalse);
    expect(op.mediaLocalRef, isNull);
  });

  test('a group or channel forward goes to the send route of that conversation', () async {
    final from = await seedRoom(1);
    final to = await seedRoom(2);
    await seedMessage(from, serverId: 50);

    await makeRepo().forward(sourceServerMessageId: 50, roomLocalId: to, sendPath: '/groups/3/messages');

    final payload = jsonDecode((await db.outboxDao.select(db.outboxDao.outbox).get()).single.payloadJson) as Map<String, dynamic>;
    expect(payload['__path'], '/groups/3/messages');
    expect(payload['forward_of'], 50);
    expect(payload.containsKey('user_id'), isFalse);
  });

  test('a deleted message and one this device does not hold are not forwarded', () async {
    final from = await seedRoom(1);
    final to = await seedRoom(2);
    await seedMessage(from, serverId: 50, deleteState: MessageDeleteState.deletedForAll);

    expect(await makeRepo().forward(sourceServerMessageId: 50, roomLocalId: to, peerUserId: 9), isNull);
    expect(await makeRepo().forward(sourceServerMessageId: 999, roomLocalId: to, peerUserId: 9), isNull);
    expect(await db.outboxDao.select(db.outboxDao.outbox).get(), isEmpty);
  });

  test('the same client key forwards once', () async {
    final from = await seedRoom(1);
    final to = await seedRoom(2);
    await seedMessage(from, serverId: 50);
    final repo = makeRepo();

    await repo.forward(sourceServerMessageId: 50, roomLocalId: to, peerUserId: 9, clientKey: 'k');
    final again = await repo.forward(sourceServerMessageId: 50, roomLocalId: to, peerUserId: 9, clientKey: 'k');

    expect(again!.alreadyQueued, isTrue);
    expect(await db.outboxDao.select(db.outboxDao.outbox).get(), hasLength(1));
  });

  test('the server copy that comes back keeps the forwarded flag', () async {
    final room = await seedRoom(2);
    final companion = const RealtimeMessageMapper().toCompanion(
      {'id': 70, 'client_key': 'c', 'user_id': me, 'type': 'message', 'message': 'hi', 'forwarded': true, 'server_seq': 1},
      roomLocalId: room,
      myUserId: me,
    )!;
    expect(companion.forwarded, const Value(true));
    final plain = const RealtimeMessageMapper().toCompanion(
      {'id': 71, 'client_key': 'd', 'user_id': me, 'type': 'message', 'message': 'hi', 'server_seq': 2},
      roomLocalId: room,
      myUserId: me,
    )!;
    expect(plain.forwarded, const Value(false));
  });
}
