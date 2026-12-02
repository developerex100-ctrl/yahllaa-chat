import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/features/chats/data/engine/coalesced_calls.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';

import 'support/fake_realtime_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;
  late SyncEngine engine;
  late RealtimeClient client;
  const me = 100;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
    engine = SyncEngine(
      http: http,
      messagesDao: db.messagesDao,
      roomsDao: db.roomsDao,
      syncStateDao: db.syncStateDao,
      sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
      roomsListUrl: '/sync/rooms',
    );
    client = RealtimeClient(
      messagesDao: db.messagesDao,
      roomsDao: db.roomsDao,
      syncStateDao: db.syncStateDao,
      syncEngine: engine,
    );
    MyDataModel.fromJson(const {'id': me});
  });

  tearDown(() async {
    await client.dispose();
    RealtimeLinks.clear();
    RealtimeClient.coalesceEvery = const Duration(seconds: 5);
    RealtimeClient.followUpEvery = const Duration(seconds: 1);
    MyDataModel.getInstance().clearInstance();
    await db.close();
  });

  List<int> envelope(String event, Object payload) => utf8.encode(jsonEncode({'event': event, 'payload': payload}));

  Map<String, dynamic> serverRoom({required int lastSeq, required int atMs, required String body, required int messageId}) => {
        'room_id': 5,
        'type': 'dm',
        'last_seq': lastSeq,
        'my_last_read_seq': lastSeq,
        'peer_user_id': 7,
        'title': 'Peer',
        'last_message': {
          'id': messageId,
          'client_key': 'srv-$messageId',
          'server_seq': lastSeq,
          'chat_room_id': 5,
          'user_id': 7,
          'type': 'message',
          'message': body,
          'created_at': atMs,
        },
      };

  void serverListsRooms(List<Map<String, dynamic>> rooms) {
    http.onGet = (path) async => Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {'data': rooms});
  }

  test('a list refresh that answers from before my send does not take the row down from the top nor put the old words back', () async {
    const serverAt = 1700000000000;
    serverListsRooms([serverRoom(lastSeq: 3, atMs: serverAt, body: 'old words', messageId: 30)]);
    await engine.syncRoomsList();
    final room = (await db.roomsDao.findByServerRoomId(5))!;

    final sentAt = serverAt + 20000;
    final localId = await db.messagesDao.insertPending(MessagesCompanion.insert(
      clientKey: 'mine-1',
      roomId: room.localId,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: sentAt,
      state: MessageState.pending,
      senderId: const drift.Value(me),
      body: const drift.Value('my new words'),
    ));
    await db.roomsDao.applyOutgoingMessageMeta(roomLocalId: room.localId, lastMessageLocalId: localId, createdAtClient: sentAt);

    // the list was asked for before the send reached the server: its answer still ends at the old message
    await engine.syncRoomsList();

    final after = (await db.roomsDao.findByServerRoomId(5))!;
    expect(after.updatedAt, sentAt, reason: 'the row sorts by this: the older value drops it below the rooms that were busy meanwhile');
    expect(after.lastMessageLocalId, localId);
    expect(after.lastPreviewText, 'my new words');
  });

  test('a list answer that does hold a newer message than my pending one wins', () async {
    const serverAt = 1700000000000;
    serverListsRooms([serverRoom(lastSeq: 3, atMs: serverAt, body: 'old words', messageId: 30)]);
    await engine.syncRoomsList();
    final room = (await db.roomsDao.findByServerRoomId(5))!;
    final sentAt = serverAt + 20000;
    final localId = await db.messagesDao.insertPending(MessagesCompanion.insert(
      clientKey: 'mine-2',
      roomId: room.localId,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: sentAt,
      state: MessageState.pending,
      senderId: const drift.Value(me),
      body: const drift.Value('mine'),
    ));
    await db.roomsDao.applyOutgoingMessageMeta(roomLocalId: room.localId, lastMessageLocalId: localId, createdAtClient: sentAt);

    serverListsRooms([serverRoom(lastSeq: 4, atMs: sentAt + 5000, body: 'their reply', messageId: 31)]);
    await engine.syncRoomsList();

    final after = (await db.roomsDao.findByServerRoomId(5))!;
    expect(after.updatedAt, sentAt + 5000);
    expect(after.lastPreviewText, 'their reply');
  });

  test('the second message of a burst reaches the list within a second, not after the whole window', () async {
    RealtimeClient.coalesceEvery = const Duration(seconds: 3);
    await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const drift.Value(5), peerUserId: const drift.Value(7)));
    http.onGet = (path) async => Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {'data': const <dynamic>[]});

    client.debugRouteOutsideRoomPublication(envelope('chat-updated', {'chat_room_id': 5, 'server_seq': 1, 'unread': 1}));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    client.debugRouteOutsideRoomPublication(envelope('chat-updated', {'chat_room_id': 5, 'server_seq': 2, 'unread': 2}));
    await Future<void>.delayed(const Duration(milliseconds: 1500));

    expect(http.getCalls.where((p) => p.contains('/rooms/5/')).length, 2, reason: 'the first at once, the second right after it');
  });

  test('three signals in a row for one room cost one catch-up request, not three', () async {
    RealtimeClient.coalesceEvery = const Duration(hours: 1);
    RealtimeClient.followUpEvery = const Duration(hours: 1);
    await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const drift.Value(5), peerUserId: const drift.Value(7)));
    http.onGet = (path) async => Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {'data': const <dynamic>[]});

    for (var i = 1; i <= 3; i++) {
      client.debugRouteOutsideRoomPublication(envelope('chat-updated', {'chat_room_id': 5, 'server_seq': i, 'unread': i}));
      await pumpEventQueue();
    }

    expect(http.getCalls.where((p) => p.contains('/rooms/5/')).length, 1);
  });

  test('three signals for a room the phone does not know cost one rooms-list request, not three', () async {
    RealtimeClient.coalesceEvery = const Duration(hours: 1);
    RealtimeClient.followUpEvery = const Duration(hours: 1);
    http.onGet = (path) async => Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {'data': const <dynamic>[]});

    for (var i = 1; i <= 3; i++) {
      client.debugRouteOutsideRoomPublication(envelope('chat-updated', {'chat_room_id': 9, 'server_seq': i, 'unread': i}));
      await pumpEventQueue();
    }

    expect(http.getCalls.where((p) => p.contains('/sync/rooms')).length, 1);
  });

  test('the quick follow-up waits for its own time, counted from the start of the window, not from the second signal', () {
    fakeAsync((async) {
      final origin = DateTime(2026);
      final runs = <int>[];
      final calls = CoalescedCalls<int>(() => const Duration(seconds: 3), quick: () => const Duration(seconds: 1), now: () => origin.add(async.elapsed));
      calls(1, () async => runs.add(0));
      async.elapse(const Duration(milliseconds: 600));
      calls(1, () async => runs.add(1));

      async.elapse(const Duration(milliseconds: 300));
      expect(runs, [0], reason: 'at 900 ms the quick one is not due yet');
      async.elapse(const Duration(milliseconds: 150));
      expect(runs, [0, 1], reason: 'at 1050 ms it ran');
      calls.dispose();
    });
  });

  test('a long burst still costs one request a window once the quick follow-up is spent', () {
    fakeAsync((async) {
      final origin = DateTime(2026);
      final runs = <int>[];
      final calls = CoalescedCalls<int>(() => const Duration(milliseconds: 600), quick: () => const Duration(seconds: 1), now: () => origin.add(async.elapsed));
      for (var i = 1; i <= 60; i++) {
        calls(5, () async => runs.add(i));
        async.elapse(const Duration(milliseconds: 20));
      }
      async.elapse(const Duration(milliseconds: 700));
      calls.dispose();

      expect(runs.length, lessThanOrEqualTo(4));
      expect(runs.length, greaterThan(1), reason: 'the first at once, then one at the end of each window');
    });
  });

  Future<int> pendingMine(int roomLocalId, int at, {MessageState state = MessageState.pending, String key = 'mine-x'}) async {
    final localId = await db.messagesDao.insertPending(MessagesCompanion.insert(
      clientKey: key,
      roomId: roomLocalId,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: at,
      state: state,
      senderId: const drift.Value(me),
      body: const drift.Value('my new words'),
    ));
    await db.roomsDao.applyOutgoingMessageMeta(roomLocalId: roomLocalId, lastMessageLocalId: localId, createdAtClient: at);
    return localId;
  }

  test('a phone clock an hour ahead does not keep a pending message over a newer reply from the server', () async {
    const serverAt = 1700000000000;
    serverListsRooms([serverRoom(lastSeq: 3, atMs: serverAt, body: 'old words', messageId: 30)]);
    await engine.syncRoomsList();
    final room = (await db.roomsDao.findByServerRoomId(5))!;
    await pendingMine(room.localId, serverAt + 3600000);

    serverListsRooms([serverRoom(lastSeq: 4, atMs: serverAt + 5000, body: 'their reply', messageId: 31)]);
    await engine.syncRoomsList();

    final after = (await db.roomsDao.findByServerRoomId(5))!;
    expect(after.lastPreviewText, 'their reply');
    expect(after.updatedAt, serverAt + 5000);
  });

  for (final state in [MessageState.failed, MessageState.sent]) {
    test('a $state message is not held at the top: the server answer puts its own last message back', () async {
      const serverAt = 1700000000000;
      serverListsRooms([serverRoom(lastSeq: 3, atMs: serverAt, body: 'old words', messageId: 30)]);
      await engine.syncRoomsList();
      final room = (await db.roomsDao.findByServerRoomId(5))!;
      final localId = await pendingMine(room.localId, serverAt + 20000, state: state, key: 'mine-$state');

      await engine.syncRoomsList();

      final after = (await db.roomsDao.findByServerRoomId(5))!;
      expect(after.lastMessageLocalId, isNot(localId));
      expect(after.lastPreviewText, 'old words');
    });
  }

  test('a room that signals a little slower than the quick follow-up still costs two requests a window, not one each', () {
    fakeAsync((async) {
      final origin = DateTime(2026);
      final runs = <int>[];
      final calls = CoalescedCalls<int>(() => const Duration(milliseconds: 500), quick: () => const Duration(milliseconds: 100), now: () => origin.add(async.elapsed));
      for (var i = 0; i < 27; i++) {
        calls(1, () async => runs.add(i));
        async.elapse(const Duration(milliseconds: 110));
      }
      async.elapse(const Duration(milliseconds: 600));
      calls.dispose();

      expect(runs.length, lessThanOrEqualTo(9), reason: '3 seconds of signals every 110 ms: the first, one quick one, then one a window');
      expect(runs.length, greaterThan(3));
    });
  });
}
