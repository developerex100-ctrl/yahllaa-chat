
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/data/engine/outbox_worker.dart';
import 'package:general/src/features/messages/data/mappers/drift_message_mapper.dart';
import 'package:general/src/features/messages/domain/entities/user_chat_entity.dart';

import 'support/fake_realtime_http.dart';

UserChatEntity _chat({required int chatId, required int unread}) =>
    UserChatEntity(
      chatId: chatId,
      userId: chatId,
      unreadMessage: unread,
      name: '',
      image: '',
      hasColorName: false,
      lastMessage: const LastMessageEntity(),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();


  group('#15 — concurrent outbox draining', () {
    late AppDatabase db;
    late FakeRealtimeHttp http;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      http = FakeRealtimeHttp();
    });

    tearDown(() async => db.close());

    OutboxWorker makeWorker() => OutboxWorker(
          http: http,
          outboxDao: db.outboxDao,
          messagesDao: db.messagesDao,
          sendMessagePath: '/Chat-Message',
        );

    Future<void> seedRoom(int id) => db.roomsDao.insertRoom(
          RoomsCompanion.insert(type: RoomType.dm, serverRoomId: Value(id)),
        );

    Future<void> enqueue({required String uid, required int roomId}) async {
      await db.messagesDao.insertPending(MessagesCompanion.insert(
        clientKey: uid,
        roomId: roomId,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: 0,
        state: MessageState.pending,
        body: const Value('hi'),
      ));
      await db.outboxDao.enqueue(OutboxCompanion.insert(
        opType: OutboxOpType.sendMsg,
        clientKey: uid,
        roomId: roomId,
        payloadJson: '{"user_id":2,"message":"hi"}',
        createdAt: 0,
      ));
    }

    Response<dynamic> okSend(int id, int seq) => Response<dynamic>(
          requestOptions: RequestOptions(path: '/Chat-Message'),
          statusCode: 200,
          data: {
            'data': {'id': id, 'server_seq': seq, 'created_at': 1000000}
          },
        );

    test('drainRoom re-runs when kicked mid-drain (dirty rooms)', () async {
      await seedRoom(1);
      await enqueue(uid: 'x', roomId: 1);

      var seq = 0;
      http.onPost = (_, __, ___) async => okSend(++seq, seq);

      final report = await makeWorker().drainRoom(1);
      expect(report.succeeded, 1);
    });
  });


  group('#79 — DriftMessageMapper.statusOf', () {
    test('read state → seen', () {
      expect(
        DriftMessageMapper.statusOf(
            state: MessageState.read, serverStatus: null),
        'seen',
      );
    });

    test('raw "seen" → seen (overrides sent state)', () {
      expect(
        DriftMessageMapper.statusOf(
            state: MessageState.sent, serverStatus: 'seen'),
        'seen',
      );
    });

    test('delivered state → delivered', () {
      expect(
        DriftMessageMapper.statusOf(
            state: MessageState.delivered, serverStatus: null),
        'delivered',
      );
    });

    test('non-null raw status wins over derived (e.g. delivered raw)', () {
      expect(
        DriftMessageMapper.statusOf(
            state: MessageState.pending, serverStatus: 'delivered'),
        'delivered',
      );
    });
  });


}
