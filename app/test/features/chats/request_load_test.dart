import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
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
  const peer = 200;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {'data': const <dynamic>[]},
        );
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
    RealtimeClient.coalesceEvery = const Duration(milliseconds: 150);
    ChatRepository.readReceiptEvery = const Duration(milliseconds: 150);
  });

  tearDown(() async {
    await client.dispose();
    RealtimeLinks.clear();
    RealtimeClient.coalesceEvery = const Duration(seconds: 5);
    ChatRepository.readReceiptEvery = const Duration(seconds: 5);
    MyDataModel.getInstance().clearInstance();
    await db.close();
  });

  List<int> envelope(String event, Object payload) => utf8.encode(jsonEncode({'event': event, 'payload': payload}));

  Future<int> seedRoom(int serverRoomId, {int? peerId}) => db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: RoomType.dm,
        serverRoomId: drift.Value(serverRoomId),
        peerUserId: peerId == null ? const drift.Value.absent() : drift.Value(peerId),
      ));

  Map<String, dynamic> liveMessage(int seq, int roomId) => {
        'id': 1000 + seq,
        'client_key': 'srv-$roomId-$seq',
        'server_seq': seq,
        'chat_room_id': roomId,
        'user_id': peer,
        'type': 'text',
        'message': 'm$seq',
        'created_at': 1700000000000 + seq,
      };

  test('sixty signals of busy rooms cost a handful of requests, not one each', () async {
    final a = await seedRoom(11, peerId: 1);
    final b = await seedRoom(12, peerId: 2);
    expect(a, isNot(b));

    for (var i = 1; i <= 60; i++) {
      client.debugRouteOutsideRoomPublication(envelope('chat-updated', {'chat_room_id': i.isEven ? 11 : 12, 'server_seq': i, 'unread': i}));
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(http.getCalls.length, lessThanOrEqualTo(4), reason: 'two rooms, each fetched once at the start and once at the end of the burst');
    expect(http.getCalls.where((p) => p.contains('/rooms/11/')).length, lessThanOrEqualTo(2));
  });

  test('a signal for a message the phone already holds asks for nothing', () async {
    final room = await seedRoom(21, peerId: 3);
    await db.messagesDao.upsertFromServer(MessagesCompanion.insert(
      clientKey: 'held',
      roomId: room,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: 1,
      state: MessageState.delivered,
      serverMessageId: const drift.Value(5),
      serverSeq: const drift.Value(7),
      senderId: const drift.Value(peer),
      body: const drift.Value('hi'),
    ));

    client.debugRouteOutsideRoomPublication(envelope('chat-updated', {'chat_room_id': 21, 'server_seq': 7, 'unread': 0}));
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(http.getCalls, isEmpty);
  });

  test('rooms-list refreshes asked by a burst of group events collapse', () async {
    for (var i = 0; i < 20; i++) {
      client.debugRouteOutsideRoomPublication(envelope('group.added', {'chat_room_id': 100 + i}));
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(http.getCalls.where((p) => p.contains('/sync/rooms')).length, lessThanOrEqualTo(2));
  });

  test('messages arriving in an open conversation one after another fetch nothing over REST', () async {
    RealtimeLinks.provide(_QuietLink());
    final room = await seedRoom(31, peerId: peer);
    await client.openChat(peerUserId: peer, roomLocalId: room, serverRoomId: 31);
    final afterOpen = http.getCalls.length;
    const channel = 'private-encrypted-chat.dm.100_200';

    for (var seq = 1; seq <= 40; seq++) {
      client.debugRoute(RealtimeEvent(channel: channel, event: 'message', payload: liveMessage(seq, 31)));
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));

    expect(await db.messagesDao.maxServerSeq(room), 40);
    expect(http.getCalls.length, afterOpen, reason: 'a burst is not a gap: every message is applied in order, none is fetched again');
    await client.closeChat(peerUserId: peer);
  });

  test('a gap fetch that never answers does not hold the messages behind it', () async {
    RealtimeClient.inOrderJobTimeout = const Duration(milliseconds: 150);
    addTearDown(() => RealtimeClient.inOrderJobTimeout = const Duration(seconds: 10));
    RealtimeLinks.provide(_QuietLink());
    final room = await seedRoom(51, peerId: peer);
    await client.openChat(peerUserId: peer, roomLocalId: room, serverRoomId: 51);
    http.onGet = (path) => Completer<Response<dynamic>>().future;
    const channel = 'private-encrypted-chat.dm.100_200';

    client.debugRoute(RealtimeEvent(channel: channel, event: 'message', payload: liveMessage(1, 51)));
    client.debugRoute(RealtimeEvent(channel: channel, event: 'message', payload: liveMessage(5, 51)));
    client.debugRoute(RealtimeEvent(channel: channel, event: 'message', payload: liveMessage(6, 51)));
    await Future<void>.delayed(const Duration(milliseconds: 600));

    expect(await db.messagesDao.maxServerSeq(room), 6, reason: 'the hanging fetch of the gap gives up and the next message is applied');
    await client.closeChat(peerUserId: peer);
  });

  test('a conversation read while sixty messages arrive tells the server twice at most', () async {
    final room = await seedRoom(41, peerId: peer);
    final repo = ChatRepository(
      roomsDao: db.roomsDao,
      messagesDao: db.messagesDao,
      outboxDao: db.outboxDao,
      mediaUploadsDao: db.mediaUploadsDao,
      syncEngine: engine,
      currentUserId: () => me,
    );

    for (var seq = 1; seq <= 60; seq++) {
      await repo.markReadRemote(roomLocalId: room, readPath: '/rooms/41/read', upToSeq: seq);
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));

    final ops = await db.select(db.outbox).get();
    expect(ops.length, lessThanOrEqualTo(2));
    expect(jsonDecode(ops.last.payloadJson)['last_read_seq'], 60, reason: 'the last word is the newest seq');
  });
}

class _QuietLink implements RealtimeLink {
  @override
  Stream<RealtimeEvent> get events => const Stream.empty();
  @override
  Stream<bool> get connection => const Stream.empty();
  @override
  Stream<void> get onConnectionEstablished => const Stream.empty();
  @override
  Stream<WatchlistChange> get watchlist => const Stream.empty();
  @override
  Future<String?> get socketId async => '1.2';
  @override
  Future<void> signIn() async {}
  @override
  Future<void> trigger(String channel, String event, Map<String, dynamic> data) async {}
  @override
  Future<void> connect() async {}
  @override
  Future<void> disconnect() async {}
  @override
  Stream<RealtimeEvent> subscribe(String channel) => const Stream.empty();
  @override
  Future<void> unsubscribe(String channel) async {}
}
