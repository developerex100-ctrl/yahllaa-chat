import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' show MaterialApp, MaterialPageRoute, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/features/chats/common/message_edit.dart' show EditWindows, MessageEditRule;
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/messages_dao.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/daos/sync_state_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'support/fake_realtime_http.dart';




void main_0() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;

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

  Future<int> seedRoom({
    required int serverRoomId,
    int myLastReadSeq = 0,
    RoomType type = RoomType.dm,
  }) async {
    return db.roomsDao.insertRoom(RoomsCompanion.insert(
      type: type,
      serverRoomId: Value(serverRoomId),
      myLastReadSeq: Value(myLastReadSeq),
    ));
  }

  Response<dynamic> withMessages(List<Map<String, dynamic>> msgs) =>
      Response<dynamic>(
        requestOptions: RequestOptions(path: '/sync'),
        statusCode: 200,
        data: {'data': msgs},
      );

  Map<String, dynamic> serverMsg({
    required int id,
    required int seq,
    int roomId = 1,
    String body = 'm',
  }) =>
      {
        'id': id,
        'client_key': 'srv-$id',
        'server_seq': seq,
        'chat_room_id': roomId,
        'user_id': 2,
        'type': 'text',
        'message': body,
        'created_at': 1700000000000,
      };

  test('syncRoom fetches since the local max and applies all messages',
      () async {
    final localId = await seedRoom(serverRoomId: 1);
    http.onGet = (path) async {
      expect(path, contains('since_seq=0'));
      return withMessages([
        serverMsg(id: 1, seq: 1),
        serverMsg(id: 2, seq: 2),
        serverMsg(id: 3, seq: 3),
      ]);
    };

    final applied =
        await makeEngine().syncRoom(roomLocalId: localId, serverRoomId: 1);

    expect(applied, 3);
    expect(await db.messagesDao.maxServerSeq(localId), 3);
    final state = await db.syncStateDao.forRoom(localId);
    expect(state!.lastKnownSeq, 3);
    final room = await db.roomsDao.findByLocalId(localId);
    expect(room!.lastServerSeq, 3);
  });

  test('a room first learned from the rooms list shows its last message in the list (an image says Photo, not blank)', () async {
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {
            'data': [
              {
                'room_id': 5,
                'type': 'dm',
                'last_seq': 1,
                'my_last_read_seq': 0,
                'peer_user_id': 2,
                'title': 'QA Dina B',
                'last_message': {
                  'id': 50,
                  'client_key': 'srv-50',
                  'server_seq': 1,
                  'chat_room_id': 5,
                  'user_id': 2,
                  'type': 'img',
                  'message': '',
                  'created_at': 1700000000000,
                },
              },
            ],
          },
        );
    final engine = SyncEngine(
      http: http,
      messagesDao: db.messagesDao,
      roomsDao: db.roomsDao,
      syncStateDao: db.syncStateDao,
      sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
      roomsListUrl: '/sync/rooms',
    );

    await engine.syncRoomsList();

    final row = (await db.roomsDao.watchRoomsWithLast().first).single;
    expect(row.preview.type, MessageContentType.image);
    expect(row.preview.senderId, 2);
    expect(row.preview.isEmpty, isFalse);
  });

  test('the sync of a room brings the minutes an edit may wait for its kind, and the rule follows them', () async {
    addTearDown(EditWindows.resetForTest);
    final localId = await seedRoom(serverRoomId: 658);
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {'data': [], 'edits': [], 'paginates': {'server_time': 1800000000, 'edit_window_minutes': 7}},
        );

    await makeEngine().syncRoomFrom(roomLocalId: localId, serverRoomId: 658, sinceSeq: 4);

    expect(EditWindows.of(RoomType.dm), const Duration(minutes: 7));
    expect(EditWindows.of(RoomType.channel), MessageEditRule.longestWindow, reason: 'a kind that was not read keeps the day');
  });

  test('the sync of a group or a channel brings the minutes of ITS kind: the number of a group is not the number of the private chat', () async {
    addTearDown(EditWindows.resetForTest);
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {'data': [], 'edits': [], 'paginates': {'server_time': 1800000000, 'edit_window_minutes': 7}},
        );

    final group = await seedRoom(serverRoomId: 659, type: RoomType.group);
    await makeEngine().syncRoomFrom(roomLocalId: group, serverRoomId: 659, sinceSeq: 4);
    expect(EditWindows.of(RoomType.group), const Duration(minutes: 7));
    expect(EditWindows.of(RoomType.dm), MessageEditRule.longestWindow, reason: 'the private chat did not hear of the number of a group');
    expect(EditWindows.of(RoomType.channel), MessageEditRule.longestWindow);

    EditWindows.resetForTest();
    final channel = await seedRoom(serverRoomId: 660, type: RoomType.channel);
    await makeEngine().syncRoomFrom(roomLocalId: channel, serverRoomId: 660, sinceSeq: 4);
    expect(EditWindows.of(RoomType.channel), const Duration(minutes: 7));
    expect(EditWindows.of(RoomType.group), MessageEditRule.longestWindow);
    expect(EditWindows.of(RoomType.dm), MessageEditRule.longestWindow);
  });

  test('syncRoom resumes from the highest local seq', () async {
    final localId = await seedRoom(serverRoomId: 1);
    await db.messagesDao.upsertFromServer(MessagesCompanion.insert(
      clientKey: 'existing',
      roomId: localId,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: 0,
      state: MessageState.delivered,
      serverMessageId: const Value(10),
      serverSeq: const Value(7),
    ));
    http.onGet = (path) async {
      expect(path, contains('since_seq=7'));
      return withMessages([serverMsg(id: 11, seq: 8)]);
    };

    final applied =
        await makeEngine().syncRoom(roomLocalId: localId, serverRoomId: 1);
    expect(applied, 1);
    expect(await db.messagesDao.maxServerSeq(localId), 8);
  });

  test('fillGap fetches only when a real hole exists', () async {
    final localId = await seedRoom(serverRoomId: 1);
    final noHole = await makeEngine().fillGap(
      roomLocalId: localId,
      serverRoomId: 1,
      expectedAfterSeq: 1,
      beforeMax: 0,
    );
    expect(noHole, 0);
    expect(http.getCalls, isEmpty);

    http.onGet = (_) async => withMessages([
          serverMsg(id: 1, seq: 1),
          serverMsg(id: 2, seq: 2),
        ]);
    final filled = await makeEngine().fillGap(
      roomLocalId: localId,
      serverRoomId: 1,
      expectedAfterSeq: 5,
      beforeMax: 0,
    );
    expect(filled, 2);
    expect(http.getCalls.length, 1);
  });

  test('catchUp fetches what the room missed from the local cursor', () async {
    final localId = await seedRoom(serverRoomId: 1);
    http.onGet = (_) async => withMessages([serverMsg(id: 1, seq: 1)]);

    final applied = await makeEngine().catchUp(
      roomLocalId: localId,
      serverRoomId: 1,
    );
    expect(applied, 1);
    expect(http.getCalls.length, 1);
    expect(http.getCalls.single, contains('since_seq=0'));
  });

  test('catchUp restarts from the highest seq the room already holds', () async {
    final localId = await seedRoom(serverRoomId: 1);
    await db.syncStateDao.setCursor(roomId: localId, lastKnownSeq: 9);
    http.onGet = (path) async {
      expect(path, contains('since_seq=9'));
      return withMessages([serverMsg(id: 10, seq: 10)]);
    };

    final applied = await makeEngine().catchUp(
      roomLocalId: localId,
      serverRoomId: 1,
    );
    expect(applied, 1);
  });

}





void main_1() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async => db.close());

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
    int? senderId,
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
      senderId: Value(senderId),
      serverMessageId: Value(serverMessageId),
      serverSeq: Value(serverSeq),
      body: Value(body),
    );
  }


  group('#54 setCursor is monotonic', () {
    test('a lower lastKnownSeq never regresses a higher one', () async {
      await db.syncStateDao.setCursor(roomId: 1, lastKnownSeq: 50);
      await db.syncStateDao.setCursor(roomId: 1, lastKnownSeq: 30);

      final s = await db.syncStateDao.forRoom(1);
      expect(s!.lastKnownSeq, 50, reason: 'cursor must not move backward');
    });
  });


  group('#61 markRead unread math', () {
    test('reaching the high-water-mark fully clears unread', () async {
      final room = await seedRoom(serverRoomId: 1);
      await db.roomsDao.applyIncomingMessageMeta(
        roomLocalId: room,
        lastMessageLocalId: 1,
        serverSeq: 8,
        serverCreatedAt: 1,
        incrementUnread: true,
      );
      await db.roomsDao.markRead(room, 8);

      final r = await db.roomsDao.findByLocalId(room);
      expect(r!.myLastReadSeq, 8);
      expect(r.unreadCount, 0);
    });

    test('own messages in the span do NOT inflate the count at the HWM',
        () async {
      final room = await seedRoom(serverRoomId: 1);
      await db.roomsDao.updateRoom(
        room,
        const RoomsCompanion(
          lastServerSeq: Value(10),
          unreadCount: Value(1),
          myLastReadSeq: Value(9),
        ),
      );
      await db.roomsDao.markRead(room, 10);

      final r = await db.roomsDao.findByLocalId(room);
      expect(r!.unreadCount, 0,
          reason: 'caught up to HWM => 0, never a re-derived span');
    });

    test('a read short of the HWM does not re-derive an inflated remainder',
        () async {
      final room = await seedRoom(serverRoomId: 1);
      await db.roomsDao.updateRoom(
        room,
        const RoomsCompanion(
          lastServerSeq: Value(20),
          unreadCount: Value(3),
          myLastReadSeq: Value(5),
        ),
      );
      await db.roomsDao.markRead(room, 12);

      final r = await db.roomsDao.findByLocalId(room);
      expect(r!.myLastReadSeq, 12);
      expect(r.unreadCount, 3);
    });

    test('a stale (<= myLastReadSeq) receipt is a no-op', () async {
      final room = await seedRoom(serverRoomId: 1);
      await db.roomsDao.updateRoom(
        room,
        const RoomsCompanion(
          lastServerSeq: Value(10),
          unreadCount: Value(2),
          myLastReadSeq: Value(7),
        ),
      );
      await db.roomsDao.markRead(room, 5);

      final r = await db.roomsDao.findByLocalId(room);
      expect(r!.myLastReadSeq, 7);
      expect(r.unreadCount, 2);
    });
  });


  group('#21 upsertFromServer dedup by serverMessageId', () {
    test('uid-matched row claiming an id held by a phantom does not throw',
        () async {
      final room = await seedRoom(serverRoomId: 1);

      await db.messagesDao.upsertFromServer(msg(
        clientKey: 'srv:900',
        roomId: room,
        serverMessageId: 900,
        serverSeq: 5,
        state: MessageState.delivered,
        body: 'phantom',
      ));

      final mineLocalId = await db.messagesDao.insertPending(
        msg(clientKey: 'mine', roomId: room, body: 'real'),
      );

      final resolved = await db.messagesDao.upsertFromServer(msg(
        clientKey: 'mine',
        roomId: room,
        serverMessageId: 900,
        serverSeq: 5,
        state: MessageState.sent,
        body: 'real',
      ));

      expect(resolved, mineLocalId,
          reason: 'id moves onto our canonical row, not a new insert');

      final all = await db.messagesDao.getOlderPage(
        roomId: room,
        beforeServerSeq: 1000,
        limit: 100,
      );
      expect(all.where((m) => m.serverMessageId == 900), hasLength(1));
      expect(all, hasLength(1), reason: 'phantom reconciled, not duplicated');
      expect(all.single.clientKey, 'mine');
      expect(all.single.state, MessageState.sent);
    });

  });


  group('#18 applyIncomingMessageMeta does not rewind', () {
    test('a non-advancing (re-delivered) seq keeps the newer last message',
        () async {
      final room = await seedRoom(serverRoomId: 1);
      await db.roomsDao.applyIncomingMessageMeta(
        roomLocalId: room,
        lastMessageLocalId: 100,
        serverSeq: 10,
        serverCreatedAt: 5000,
      );
      await db.roomsDao.applyIncomingMessageMeta(
        roomLocalId: room,
        lastMessageLocalId: 70,
        serverSeq: 7,
        serverCreatedAt: 3000,
      );

      final r = await db.roomsDao.findByLocalId(room);
      expect(r!.lastMessageLocalId, 100, reason: 'pointer must not rewind');
      expect(r.lastServerSeq, 10);
      expect(r.updatedAt, 5000, reason: 'ordering timestamp must not rewind');
    });

  });

  group('#19 _fetchAndApply bumps the room with the newest row', () {
    late FakeRealtimeHttp http;

    setUp(() => http = FakeRealtimeHttp());

    SyncEngine makeEngine() => SyncEngine(
          http: http,
          messagesDao: db.messagesDao,
          roomsDao: db.roomsDao,
          syncStateDao: db.syncStateDao,
          sinceSeqUrl: (roomId, sinceSeq) =>
              '/rooms/$roomId/messages?since_seq=$sinceSeq',
        );

    Map<String, dynamic> serverMsg({
      required int id,
      required int seq,
      required int createdAt,
    }) =>
        {
          'id': id,
          'client_key': 'srv-$id',
          'server_seq': seq,
          'chat_room_id': 1,
          'user_id': 2,
          'type': 'text',
          'message': 'm$seq',
          'created_at': createdAt,
        };

    test('a newest-first page leaves the NEWEST message as room.lastMessage',
        () async {
      final localId = await seedRoom(serverRoomId: 1);
      http.onGet = (_) async => Response<dynamic>(
            requestOptions: RequestOptions(path: '/sync'),
            statusCode: 200,
            data: {
              'data': [
                serverMsg(id: 3, seq: 3, createdAt: 3000),
                serverMsg(id: 2, seq: 2, createdAt: 2000),
                serverMsg(id: 1, seq: 1, createdAt: 1000),
              ],
            },
          );

      final applied =
          await makeEngine().syncRoom(roomLocalId: localId, serverRoomId: 1);
      expect(applied, 3);

      final room = await db.roomsDao.findByLocalId(localId);
      expect(room!.lastServerSeq, 3);
      expect(room.updatedAt, 3000,
          reason: 'room ordering ts is the newest message, not the last-iterated');

      final newest = await db.messagesDao.findByServerMessageId(3);
      expect(room.lastMessageLocalId, newest!.localId,
          reason: 'last message pointer is the newest row');
    });
  });
}






class _SpySyncEngine extends SyncEngine {
  _SpySyncEngine({
    required super.http,
    required super.messagesDao,
    required super.roomsDao,
    required super.syncStateDao,
    required super.sinceSeqUrl,
    super.roomsListUrl,
  });

  final List<
      ({
        int roomLocalId,
        int serverRoomId,
        int expectedAfterSeq,
        int beforeMax
      })> fillGapCalls = [];
  int syncRoomsListCalls = 0;
  final List<({int roomLocalId, int serverRoomId})> catchUpCalls = [];

  @override
  Future<int> catchUp({required int roomLocalId, required int serverRoomId}) async {
    catchUpCalls.add((roomLocalId: roomLocalId, serverRoomId: serverRoomId));
    return 0;
  }

  @override
  Future<int> fillGap({
    required int roomLocalId,
    required int serverRoomId,
    required int expectedAfterSeq,
    required int beforeMax,
  }) async {
    fillGapCalls.add((
      roomLocalId: roomLocalId,
      serverRoomId: serverRoomId,
      expectedAfterSeq: expectedAfterSeq,
      beforeMax: beforeMax,
    ));
    return 0;
  }

  @override
  Future<int> syncRoomsList() async {
    syncRoomsListCalls++;
    return super.syncRoomsList();
  }
}

class _UpDownLink extends _RecordingLink {
  final up = StreamController<bool>.broadcast();

  @override
  Stream<bool> get connection => up.stream;
}

class _RecordingLink implements RealtimeLink {
  final subscribed = <String>[];
  final unsubscribed = <String>[];
  final triggers = <({String channel, String event, Map<String, dynamic> data})>[];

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
  Future<void> trigger(String channel, String event, Map<String, dynamic> data) async =>
      triggers.add((channel: channel, event: event, data: data));
  @override
  Future<void> connect() async {}
  @override
  Future<void> disconnect() async {}
  @override
  Stream<RealtimeEvent> subscribe(String channel) {
    subscribed.add(channel);
    return const Stream.empty();
  }
  @override
  Future<void> unsubscribe(String channel) async => unsubscribed.add(channel);
}

class _ThrowingTriggerLink extends _RecordingLink {
  int tried = 0;

  @override
  Future<void> trigger(String channel, String event, Map<String, dynamic> data) async {
    tried++;
    throw StateError('no realtime connection to send on');
  }
}

void main_2() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late MessagesDao messagesDao;
  late RoomsDao roomsDao;
  late SyncStateDao syncStateDao;
  late FakeRealtimeHttp http;
  late _SpySyncEngine syncEngine;
  late RealtimeClient client;

  const int myId = 100;
  const int peerId = 200;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    messagesDao = db.messagesDao;
    roomsDao = db.roomsDao;
    syncStateDao = db.syncStateDao;
    http = FakeRealtimeHttp();
    http.onGet = (_) async => _ok(const <dynamic>[]);

    syncEngine = _SpySyncEngine(
      http: http,
      messagesDao: messagesDao,
      roomsDao: roomsDao,
      syncStateDao: syncStateDao,
      sinceSeqUrl: (roomId, sinceSeq) =>
          '/rooms/$roomId/messages?since_seq=$sinceSeq',
      roomsListUrl: '/sync/rooms',
    );

    client = RealtimeClient(
      messagesDao: messagesDao,
      roomsDao: roomsDao,
      syncStateDao: syncStateDao,
      syncEngine: syncEngine,
    );

    MyDataModel.fromJson(const {'id': myId});
  });

  tearDown(() async {
    MyDataModel.getInstance().clearInstance();
    await db.close();
  });

  List<int> envelope(String event, Object payload) =>
      utf8.encode(jsonEncode({'event': event, 'payload': payload}));

  Future<int> countMessages() async {
    final rows = await db.select(db.messages).get();
    return rows.length;
  }

  Future<({int roomLocalId, int messageLocalId})> seedRoomWithPeerMessage({
    required int serverRoomId,
    required int serverMessageId,
    required int serverSeq,
  }) async {
    final roomLocalId = await roomsDao.insertRoom(RoomsCompanion.insert(
      type: RoomType.dm,
      serverRoomId: drift.Value(serverRoomId),
      peerUserId: const drift.Value(peerId),
    ));
    final messageLocalId = await messagesDao.upsertFromServer(
      MessagesCompanion.insert(
        clientKey: 'peer-$serverMessageId',
        roomId: roomLocalId,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: 1700000000000,
        state: MessageState.delivered,
        serverMessageId: drift.Value(serverMessageId),
        serverSeq: drift.Value(serverSeq),
        senderId: const drift.Value(peerId),
        body: const drift.Value('hello'),
      ),
    );
    return (roomLocalId: roomLocalId, messageLocalId: messageLocalId);
  }


  test('peer delete-message is routed to drift, flips the existing row, no '
      'phantom row', () async {
    const serverRoomId = 321;
    const serverMessageId = 5001;
    final seeded = await seedRoomWithPeerMessage(
      serverRoomId: serverRoomId,
      serverMessageId: serverMessageId,
      serverSeq: 10,
    );
    final before = await countMessages();
    expect(before, 1);

    client.debugRouteOutsideRoomPublication(envelope('delete-message', {
      'message_id': ['$serverMessageId'],
      'chat_room_id': serverRoomId,
    }));
    await Future<void>.delayed(const Duration(milliseconds: 30));

    final row = await messagesDao.findByServerMessageId(serverMessageId);
    expect(row, isNotNull, reason: 'the delete must not drop the row');
    expect(
      row!.deleteState,
      MessageDeleteState.deletedForAll,
      reason: 'delete-message must flip the existing row to deletedForAll',
    );
    expect(row.localId, seeded.messageLocalId);

    expect(await countMessages(), before,
        reason: 'delete-message must never insert a (phantom) row');
    expect(syncEngine.fillGapCalls, isEmpty);
  });

  test('peer delete-message for an unknown server id is a safe no-op', () async {
    await seedRoomWithPeerMessage(
      serverRoomId: 1,
      serverMessageId: 1,
      serverSeq: 1,
    );
    final before = await countMessages();

    client.debugRouteOutsideRoomPublication(envelope('delete-message', {
      'message_id': [999999],
    }));
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(await countMessages(), before,
        reason: 'unknown delete target must not insert anything');
    final survivor = await messagesDao.findByServerMessageId(1);
    expect(survivor!.deleteState, MessageDeleteState.none);
  });


  test('peer react-event is routed to drift, replaces reactions on the '
      'existing row, no phantom row', () async {
    const serverRoomId = 654;
    const serverMessageId = 6002;
    await seedRoomWithPeerMessage(
      serverRoomId: serverRoomId,
      serverMessageId: serverMessageId,
      serverSeq: 4,
    );
    final before = await countMessages();
    expect(before, 1);

    client.debugRouteOutsideRoomPublication(envelope('react-event', {
      'id': serverMessageId,
      'chat_room_id': serverRoomId,
      'reacts': [
        {
          'id': 1,
          'react': 'like',
          'userReact': {'userId': peerId, 'userName': 'Peer'},
        },
      ],
    }));
    await Future<void>.delayed(const Duration(milliseconds: 30));

    final row = await messagesDao.findByServerMessageId(serverMessageId);
    expect(row, isNotNull, reason: 'react must not drop the row');
    expect(row!.reactsJson, isNotNull,
        reason: 'react-event must persist the reactions onto the row');
    final decoded = jsonDecode(row.reactsJson!) as List;
    expect(decoded.first['react'], 'like');
    expect(decoded.first['userReact']['userId'], peerId);

    expect(await countMessages(), before,
        reason: 'react-event must never insert a (phantom) row');
    expect(syncEngine.fillGapCalls, isEmpty);
  });


  test('link-preview event puts the card the server fetched after the send on the existing row, and never adds a row', () async {
    const serverRoomId = 655;
    const serverMessageId = 6003;
    await seedRoomWithPeerMessage(serverRoomId: serverRoomId, serverMessageId: serverMessageId, serverSeq: 4);
    final before = await countMessages();

    client.debugRouteOutsideRoomPublication(envelope('link-preview', {
      'id': serverMessageId,
      'chat_room_id': serverRoomId,
      'link_preview': {'url': 'https://news.example.com/story', 'title': 'Big story', 'description': '', 'image': null, 'domain': 'news.example.com'},
    }));
    client.debugRouteOutsideRoomPublication(envelope('link-preview', {'id': 999999, 'chat_room_id': serverRoomId, 'link_preview': {'url': 'https://x.example.com/', 'title': 'x'}}));
    client.debugRouteOutsideRoomPublication(envelope('link-preview', {'id': serverMessageId, 'chat_room_id': serverRoomId, 'link_preview': {'url': 'javascript:alert(1)', 'title': 'bad'}}));
    await Future<void>.delayed(const Duration(milliseconds: 30));

    final row = await messagesDao.findByServerMessageId(serverMessageId);
    expect(jsonDecode(row!.linkPreviewJson!)['title'], 'Big story', reason: 'the card is kept; a card that is not a web address is not');
    expect(await countMessages(), before, reason: 'a card event for an unknown message adds nothing');
    expect(syncEngine.fillGapCalls, isEmpty);
  });


  test('link-preview without a card (the signal on my channel) reads that message again and writes only its card', () async {
    const serverRoomId = 656;
    const serverMessageId = 6004;
    final seeded = await seedRoomWithPeerMessage(serverRoomId: serverRoomId, serverMessageId: serverMessageId, serverSeq: 4);
    final roomBefore = await roomsDao.findByLocalId(seeded.roomLocalId);
    final cursorBefore = (await db.syncStateDao.forRoom(seeded.roomLocalId))?.lastKnownSeq;
    http.onGet = (path) async => _ok({
          'data': [
            {
              'id': serverMessageId,
              'server_seq': 4,
              'message': 'words the answer carries',
              'link_preview': {'url': 'https://news.example.com/story', 'title': 'Big story', 'description': '', 'image': null, 'domain': 'news.example.com'},
            },
          ],
        });

    client.debugRouteOutsideRoomPublication(envelope('link-preview', {'id': serverMessageId, 'chat_room_id': serverRoomId, 'server_seq': 4}));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(http.getCalls, ['/rooms/$serverRoomId/messages?since_seq=3&limit=1'], reason: 'the one message right after the seq before it');
    final row = (await messagesDao.findByServerMessageId(serverMessageId))!;
    expect(jsonDecode(row.linkPreviewJson!)['title'], 'Big story');
    expect(row.body, 'hello', reason: 'only the card is written, not the words the answer carries');
    expect(await roomsDao.findByLocalId(seeded.roomLocalId), roomBefore, reason: 'the room, its last message and its count did not move');
    expect((await db.syncStateDao.forRoom(seeded.roomLocalId))?.lastKnownSeq, cursorBefore, reason: 'the cursor of the room did not move: only the card was read');
    expect(syncEngine.catchUpCalls, isEmpty);
  });

  test('link-preview without a card whose answer starts with another message (the room was emptied up to a higher seq) writes no card on the one asked for', () async {
    const serverRoomId = 657;
    const serverMessageId = 6005;
    final seeded = await seedRoomWithPeerMessage(serverRoomId: serverRoomId, serverMessageId: serverMessageId, serverSeq: 4);
    http.onGet = (path) async => _ok({
          'data': [
            {
              'id': serverMessageId + 50,
              'server_seq': 9,
              'message': 'another message',
              'link_preview': {'url': 'https://news.example.com/other', 'title': 'Another story', 'description': '', 'image': null, 'domain': 'news.example.com'},
            },
          ],
        });

    client.debugRouteOutsideRoomPublication(envelope('link-preview', {'id': serverMessageId, 'chat_room_id': serverRoomId, 'server_seq': 4}));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(http.getCalls, ['/rooms/$serverRoomId/messages?since_seq=3&limit=1']);
    final row = (await messagesDao.findByServerMessageId(serverMessageId))!;
    expect(row.linkPreviewJson, isNull, reason: 'the card of another message is not put on this one');
    expect(await messagesDao.findByServerMessageId(serverMessageId + 50), isNull, reason: 'and the other message is not written either');
    expect(seeded.roomLocalId, isPositive);
  });

  test('link-preview without a card whose read fails costs only the card: nothing is thrown and the message stays as it is', () async {
    const serverRoomId = 659;
    const serverMessageId = 6007;
    await seedRoomWithPeerMessage(serverRoomId: serverRoomId, serverMessageId: serverMessageId, serverSeq: 4);
    http.onGet = (path) async => throw DioException(requestOptions: RequestOptions(path: path), type: DioExceptionType.connectionError);

    client.debugRouteOutsideRoomPublication(envelope('link-preview', {'id': serverMessageId, 'chat_room_id': serverRoomId, 'server_seq': 4}));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(http.getCalls, hasLength(1));
    final row = (await messagesDao.findByServerMessageId(serverMessageId))!;
    expect([row.body, row.linkPreviewJson], ['hello', null]);
  });

  test('link-preview without a card asks for nothing when the conversation is open, when it names no seq, or when the room is not held', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);
    const serverRoomId = 657;
    const serverMessageId = 6005;
    final seeded = await seedRoomWithPeerMessage(serverRoomId: serverRoomId, serverMessageId: serverMessageId, serverSeq: 4);
    await client.openChat(peerUserId: peerId, roomLocalId: seeded.roomLocalId, serverRoomId: serverRoomId);

    client.debugRouteOutsideRoomPublication(envelope('link-preview', {'id': serverMessageId, 'chat_room_id': serverRoomId, 'server_seq': 4}));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(http.getCalls, isEmpty, reason: 'the open conversation brings the card on its own encrypted channel');

    await client.closeChat(peerUserId: peerId);
    client.debugRouteOutsideRoomPublication(envelope('link-preview', {'id': serverMessageId, 'chat_room_id': serverRoomId}));
    client.debugRouteOutsideRoomPublication(envelope('link-preview', {'id': serverMessageId, 'chat_room_id': 99999, 'server_seq': 4}));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(http.getCalls, isEmpty, reason: 'no seq, no way to find the message; a room the phone does not hold, nothing to write on');
  });

  test('a signal with no seq (an edit takes none) catches a closed room up even when every seq is held; one with a seq that is held does not', () async {
    const serverRoomId = 658;
    final seeded = await seedRoomWithPeerMessage(serverRoomId: serverRoomId, serverMessageId: 6006, serverSeq: 4);

    client.debugRouteOutsideRoomPublication(envelope('chat-updated', {'chat_room_id': serverRoomId, 'server_seq': 4, 'unread': 0}));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(syncEngine.catchUpCalls, isEmpty, reason: 'the seq is held: nothing to fetch');

    client.debugRouteOutsideRoomPublication(envelope('chat-updated', {'chat_room_id': serverRoomId, 'server_seq': null, 'unread': 0}));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(syncEngine.catchUpCalls.map((c) => c.roomLocalId), [seeded.roomLocalId], reason: 'no seq to compare: the room is caught up, and the sync carries the edit');
  });


  test('typing is sent as client-typing on the pair typing channel, at most once per window', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    RealtimeClient.typingEvery = const Duration(milliseconds: 80);
    addTearDown(() {
      RealtimeLinks.clear();
      RealtimeClient.typingEvery = const Duration(seconds: 3);
    });

    await client.sendTyping(peerId);
    expect(link.triggers, isEmpty, reason: 'the channel is not confirmed yet: the native side has no channel to trigger on and throws');
    client.debugRoute(RealtimeEvent(channel: 'presence-chat.dm.${myId}_$peerId', event: 'pusher:subscription_succeeded', payload: {'members': []}));
    await client.sendTyping(peerId);
    await client.sendTyping(peerId);
    await client.sendTyping(peerId);
    expect(link.triggers.length, 1, reason: 'the debounce keeps a burst of keys to one event');
    expect(link.triggers.single.channel, 'private-chat.typing.${myId}_$peerId');
    expect(link.triggers.single.event, 'client-typing');

    await Future<void>.delayed(const Duration(milliseconds: 100));
    await client.sendTyping(peerId);
    expect(link.triggers.length, 2);
  });

  test('an open conversation whose channel is never confirmed is caught up over REST until it is', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    RealtimeClient.fallbackEvery = const Duration(milliseconds: 40);
    addTearDown(() {
      RealtimeLinks.clear();
      RealtimeClient.fallbackEvery = const Duration(seconds: 6);
    });
    final roomLocalId = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(41)));
    await client.openChat(peerUserId: 9, roomLocalId: roomLocalId, serverRoomId: 41);
    final opening = syncEngine.catchUpCalls.length;

    await Future<void>.delayed(const Duration(milliseconds: 130));
    expect(syncEngine.catchUpCalls.length, greaterThan(opening), reason: 'the server refused the channel: REST is the only way a message arrives');

    client.debugRoute(RealtimeEvent(channel: 'private-encrypted-chat.dm.${myId < 9 ? myId : 9}_${myId < 9 ? 9 : myId}', event: 'pusher:subscription_succeeded', payload: {'members': []}));
    final settled = syncEngine.catchUpCalls.length;
    await Future<void>.delayed(const Duration(milliseconds: 130));
    expect(syncEngine.catchUpCalls.length, settled, reason: 'a confirmed channel is live: no polling');
    await client.closeChat(peerUserId: 9);
  });

  test('a channel left and opened again after the server stopped admitting me is caught up over REST, not taken for a confirmed one', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    RealtimeClient.fallbackEvery = const Duration(milliseconds: 40);
    addTearDown(() {
      RealtimeLinks.clear();
      RealtimeClient.fallbackEvery = const Duration(seconds: 6);
    });
    final roomLocalId = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.channel, serverRoomId: const Value(8)));
    await client.openGroupChat(serverGroupRoomId: 8, roomLocalId: roomLocalId, kind: RoomType.channel);
    client.debugRoute(const RealtimeEvent(channel: 'private-encrypted-channels.msg.8', event: 'pusher:subscription_succeeded', payload: {'members': []}));
    await client.closeGroupChat(serverGroupRoomId: 8, kind: RoomType.channel);

    await client.openGroupChat(serverGroupRoomId: 8, roomLocalId: roomLocalId, kind: RoomType.channel);
    final opening = syncEngine.catchUpCalls.length;
    await Future<void>.delayed(const Duration(milliseconds: 130));
    expect(syncEngine.catchUpCalls.length, greaterThan(opening), reason: 'the second opening is not confirmed yet: REST carries the posts until it is');
    await client.closeGroupChat(serverGroupRoomId: 8, kind: RoomType.channel);
  });

  test('a status_update with from_seq marks read only from there up (the old hidden message stays delivered)', () async {
    final roomLocalId = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(61), peerUserId: const Value(peerId)));
    for (final seq in [1, 2]) {
      await messagesDao.upsertFromServer(MessagesCompanion.insert(
        clientKey: 'mine-$seq',
        roomId: roomLocalId,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: seq,
        state: MessageState.delivered,
        serverMessageId: Value(700 + seq),
        serverSeq: Value(seq),
        senderId: const Value(myId),
        body: Value('m$seq'),
      ));
    }

    client.debugRouteOutsideRoomPublication(envelope('status_update', {'chat_room_id': 61, 'status': 'read', 'up_to_seq': 2, 'from_seq': 2}));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect((await messagesDao.findByClientKey('mine-1'))?.state, MessageState.delivered);
    expect((await messagesDao.findByClientKey('mine-2'))?.state, MessageState.read);
  });

  test('closing a private chat leaves the typing channel with the others', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);
    final roomLocalId = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(62), peerUserId: const Value(peerId)));
    await client.openChat(peerUserId: peerId, roomLocalId: roomLocalId, serverRoomId: 62);
    expect(link.subscribed, contains('private-chat.typing.${myId}_$peerId'));

    await client.closeChat(peerUserId: peerId);

    expect(link.unsubscribed, contains('private-chat.typing.${myId}_$peerId'));
  });

  test('typing while the connection is down is a lost signal, not an error', () async {
    final link = _ThrowingTriggerLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);
    client.debugRoute(RealtimeEvent(channel: 'presence-chat.dm.${myId}_$peerId', event: 'pusher:subscription_succeeded', payload: {'members': []}));

    await client.sendTyping(peerId);

    expect(link.tried, 1);
  });

  test('the peer typing event and the presence member lists reach their streams', () async {
    final typing = <int>[];
    final presence = <PeerPresence>[];
    client.typingOf(peerId).listen(typing.add);
    client.presenceOf(peerId).listen(presence.add);
    final typingChannel = 'private-chat.typing.${myId}_$peerId';
    final channel = 'presence-chat.dm.${myId}_$peerId';

    client.debugRoute(RealtimeEvent(channel: typingChannel, event: 'client-typing', payload: {'user_id': peerId}));
    client.debugRoute(RealtimeEvent(channel: typingChannel, event: 'client-typing', payload: {'user_id': 999}));
    client.debugRoute(RealtimeEvent(channel: channel, event: 'pusher:subscription_succeeded', payload: {
      'members': [{'id': '$peerId', 'info': {'id': peerId}}],
    }));
    client.debugRoute(RealtimeEvent(channel: channel, event: 'pusher:member_removed', payload: {'id': '$peerId'}));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(typing, [peerId], reason: 'only the peer is shown as typing');
    expect(presence.map((p) => p.online).toList(), [true, false]);
  });

  test('a group opens on its encrypted message channel and its presence channel, and closes both', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);
    final roomLocalId = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.group, serverRoomId: const Value(5)));

    await client.openGroupChat(serverGroupRoomId: 5, roomLocalId: roomLocalId);
    expect(link.subscribed, containsAll(['private-encrypted-groups.msg.5', 'presence-groups.room.5']));

    await client.closeGroupChat(serverGroupRoomId: 5);
    expect(link.unsubscribed, containsAll(['private-encrypted-groups.msg.5', 'presence-groups.room.5']));
  });

  test('a reaction told on the encrypted channel of a group and of a channel lands on the row of its message and adds no row', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);
    final rooms = [
      (kind: RoomType.group, channel: 'private-encrypted-groups.msg.41', serverRoomId: 41, serverMessageId: 7001),
      (kind: RoomType.channel, channel: 'private-encrypted-channels.msg.42', serverRoomId: 42, serverMessageId: 7002),
    ];
    for (final r in rooms) {
      final roomLocalId = await roomsDao.insertRoom(RoomsCompanion.insert(type: r.kind, serverRoomId: Value(r.serverRoomId)));
      await messagesDao.upsertFromServer(
        MessagesCompanion.insert(
          clientKey: 'm-${r.serverMessageId}',
          roomId: roomLocalId,
          kind: MessageKind.user,
          type: MessageContentType.text,
          createdAtClient: 1700000000000,
          state: MessageState.delivered,
          serverMessageId: Value(r.serverMessageId),
          serverSeq: const Value(3),
          senderId: const Value(peerId),
          body: const Value('hello'),
        ),
      );
      await client.openGroupChat(serverGroupRoomId: r.serverRoomId, roomLocalId: roomLocalId, kind: r.kind);
      final before = await countMessages();

      client.debugRoute(RealtimeEvent(channel: r.channel, event: 'react-event', payload: {
        'id': r.serverMessageId,
        'chat_room_id': r.serverRoomId,
        'reacts': [
          {'id': 1, 'react': 'like', 'userReact': {'userId': peerId, 'userName': 'Peer'}},
        ],
      }));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final row = await messagesDao.findByServerMessageId(r.serverMessageId);
      expect(row!.reactsJson, isNotNull, reason: r.channel);
      expect((jsonDecode(row.reactsJson!) as List).first['react'], 'like', reason: r.channel);
      expect(await countMessages(), before, reason: 'a reaction never adds a row');
    }
  });

  test('group.removed leaves the group channels and refreshes the list', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);
    final roomLocalId = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.group, serverRoomId: const Value(5)));
    await client.openGroupChat(serverGroupRoomId: 5, roomLocalId: roomLocalId);
    final listSyncsBefore = syncEngine.syncRoomsListCalls;

    client.debugRouteOutsideRoomPublication(envelope('group.removed', {'chat_room_id': 5}));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(link.unsubscribed, containsAll(['private-encrypted-groups.msg.5', 'presence-groups.room.5']));
    expect(syncEngine.syncRoomsListCalls, greaterThan(listSyncsBefore));
  });

  test('group_deleted and channel_deleted take the room out of the list at once and leave its channels', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);
    final groupLocal = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.group, serverRoomId: const drift.Value(5)));
    final channelLocal = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.channel, serverRoomId: const drift.Value(6)));
    await client.openGroupChat(serverGroupRoomId: 5, roomLocalId: groupLocal);
    await client.openGroupChat(serverGroupRoomId: 6, roomLocalId: channelLocal, kind: RoomType.channel);

    client.debugRouteOutsideRoomPublication(envelope('group_deleted', {'chat_room_id': 5, 'room_id': 5, 'type': 'group_deleted'}));
    client.debugRouteOutsideRoomPublication(envelope('channel_deleted', {'chat_room_id': 6, 'room_id': 6, 'type': 'channel_deleted'}));
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(await roomsDao.findByServerRoomId(5), isNull);
    expect(await roomsDao.findByServerRoomId(6), isNull, reason: 'a deleted channel goes from the list as a deleted group does');
    expect(
      link.unsubscribed,
      containsAll(['private-encrypted-groups.msg.5', 'presence-groups.room.5', 'private-encrypted-channels.msg.6', 'presence-channels.room.6']),
    );
  });

  testWidgets('the screen of a channel that is deleted while it is open is closed', (tester) async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);
    await tester.pumpWidget(MaterialApp(navigatorKey: navKey, home: const Text('the chats list')));
    await tester.runAsync(() async {
      final local = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.channel, serverRoomId: const drift.Value(6)));
      await client.openGroupChat(serverGroupRoomId: 6, roomLocalId: local, kind: RoomType.channel);
    });
    navKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Text('the channel screen')));
    await tester.pumpAndSettle();
    expect(find.text('the channel screen'), findsOneWidget);

    await tester.runAsync(() async {
      client.debugRouteOutsideRoomPublication(envelope('channel_deleted', {'chat_room_id': 6, 'room_id': 6, 'type': 'channel_deleted'}));
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();

    expect(find.text('the channel screen'), findsNothing);
    expect(find.text('the chats list'), findsOneWidget);
  });

  test('group.added asks for the rooms list at once, so the row shows while the list is open', () async {
    final before = syncEngine.syncRoomsListCalls;

    client.debugRouteOutsideRoomPublication(envelope('group.added', {'chat_room_id': 5}));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(syncEngine.syncRoomsListCalls, greaterThan(before));
  });

  test('chat-unblocked on my channel takes both pair channels again and catches the open conversation up', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);
    final roomLocalId = await roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(41), peerUserId: const Value(9)));
    await client.openChat(peerUserId: 9, roomLocalId: roomLocalId, serverRoomId: 41);
    final subscribedBefore = link.subscribed.length;
    final catchUpsBefore = syncEngine.catchUpCalls.length;

    client.debugRouteOutsideRoomPublication(envelope('chat-unblocked', {'peer_id': 9}));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(link.unsubscribed.length, 3, reason: 'the refused pair channels are dropped');
    expect(link.subscribed.length, subscribedBefore + 3, reason: 'and joined again, the encrypted one, the presence one and the typing one');
    expect(link.subscribed.skip(subscribedBefore).toSet(), link.subscribed.take(subscribedBefore).toSet());
    expect(syncEngine.catchUpCalls.length, greaterThan(catchUpsBefore), reason: 'what was sent meanwhile is fetched by the existing REST sync');
  });

  test('chat-unblocked for a person whose conversation is not open does nothing', () async {
    final link = _RecordingLink();
    RealtimeLinks.provide(link);
    addTearDown(RealtimeLinks.clear);

    client.debugRouteOutsideRoomPublication(envelope('chat-unblocked', {'peer_id': 77}));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(link.subscribed, isEmpty);
    expect(link.unsubscribed, isEmpty);
  });

  test('card-delete-message on my channel is the same signal as chat-updated: the room is caught up over REST', () async {
    const serverRoomId = 778;
    final seeded = await seedRoomWithPeerMessage(serverRoomId: serverRoomId, serverMessageId: 31, serverSeq: 3);

    client.debugRouteOutsideRoomPublication(envelope('card-delete-message', {
      'chat_room_id': serverRoomId,
      'server_seq': 4,
      'unread': 0,
    }));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(syncEngine.catchUpCalls.length, 1);
    expect(syncEngine.catchUpCalls.single.roomLocalId, seeded.roomLocalId);
  });

  test('chat-updated on my channel catches a closed room up over REST and writes no row', () async {
    const serverRoomId = 777;
    final seeded = await seedRoomWithPeerMessage(
      serverRoomId: serverRoomId,
      serverMessageId: 30,
      serverSeq: 3,
    );
    final before = await countMessages();

    client.debugRouteOutsideRoomPublication(envelope('chat-updated', {
      'chat_room_id': serverRoomId,
      'server_seq': 9,
      'unread': 1,
    }));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(syncEngine.catchUpCalls.length, 1, reason: 'the signal opens the gap by the REST sync, once');
    expect(syncEngine.catchUpCalls.single.serverRoomId, serverRoomId);
    expect(syncEngine.catchUpCalls.single.roomLocalId, seeded.roomLocalId);
    expect(await countMessages(), before, reason: 'a signal is not a message: it never inserts a row');
  });


  test('the connection coming up triggers the rooms-list catch-up, and going down does not', () async {
    final link = _UpDownLink();
    RealtimeLinks.provide(link);
    final wired = RealtimeClient(
      messagesDao: messagesDao,
      roomsDao: roomsDao,
      syncStateDao: syncStateDao,
      syncEngine: syncEngine,
    );
    addTearDown(() async {
      await wired.dispose();
      RealtimeLinks.clear();
      await link.up.close();
    });
    final before = syncEngine.syncRoomsListCalls;

    link.up.add(false);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(syncEngine.syncRoomsListCalls, before, reason: 'a drop is not a catch-up');

    link.up.add(true);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(syncEngine.syncRoomsListCalls, before + 1, reason: 'Pusher keeps no history: the list is fetched over REST when the link is back');
  });

  test('a reconnect catch-up triggers a rooms-list resync', () async {
    expect(syncEngine.syncRoomsListCalls, 0);

    client.debugReconnectCatchUp();
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(syncEngine.syncRoomsListCalls, 1,
        reason: 'reconnect must resync the chats list (recovery-loss fallback)');
    expect(http.getCalls.where((p) => p.contains('/sync/rooms')), isNotEmpty);
  });


  group('WAVE-2 banners never take the message path', () {
    for (final event in const [
      'win.lucky.gift.event',
      'game.win.event',
      'room.comment.event',
    ]) {
      test('$event writes no drift row',
          () async {
        final before = await countMessages();
        client.debugRouteOutsideRoomPublication(envelope(event, {
          'messageContent': {'event': event, 'uId': 7},
          'room_id': 424242,
        }));
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(await countMessages(), before,
            reason: '$event must not create a message row');
        expect(await roomsDao.findByServerRoomId(424242), isNull,
            reason: '$event must not create a phantom room');
        expect(syncEngine.fillGapCalls, isEmpty,
            reason: 'a banner is not a message: no gap-fill');
      });
    }
  });
}

Response<dynamic> _ok(dynamic body) => Response<dynamic>(
      requestOptions: RequestOptions(path: '/'),
      statusCode: 200,
      data: body,
    );


void main() {
  group('sync_engine', main_0);
  group('sync_cursor_and_unread', main_1);
  group('realtime_routing_invariants', main_2);
}
