// A room the server no longer lists leaves the list, but never takes with it what the person still needs:
// the conversation open now, something typed here that has not reached the server, or a delivered conversation
// that is the only one with that person. What leaves is the doubled row of a person who has a listed room.

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/engine/in_app_chat_notifier.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';

import 'support/fake_realtime_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
    InAppChatNotifier.instance.setActivePeer(null);
  });

  tearDown(() async {
    InAppChatNotifier.instance.setActivePeer(null);
    await db.close();
  });

  SyncEngine engine() => SyncEngine(
        http: http,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (r, s) => '/rooms/$r/messages?since_seq=$s',
        roomsListUrl: '/sync/rooms',
      );

  Future<void> serverListsOnly(List<Map<String, dynamic>> rooms) async {
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {
            'success': true,
            'data': rooms,
            'paginates': {'has_more': false, 'next_before_room_id': null, 'per_page': 30, 'total_rooms': rooms.length},
          },
        );
    await engine().syncRoomsList();
  }

  Map<String, dynamic> listed(int roomId, int peer) =>
      {'room_id': roomId, 'type': 'dm', 'last_seq': 0, 'my_last_read_seq': 0, 'peer_user_id': peer, 'title': 'P$peer'};

  Future<int> room(int serverRoomId, int peer) =>
      db.roomsDao.getOrCreateDmRoom(serverRoomId: serverRoomId, peerUserId: peer, title: 'P$peer');

  Future<void> message(int roomId, String key, {int? seq}) => db.messagesDao.upsertFromServer(MessagesCompanion.insert(
        clientKey: key,
        roomId: roomId,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: 1700000000000,
        state: seq == null ? MessageState.pending : MessageState.sent,
        serverSeq: Value(seq),
        serverMessageId: Value(seq),
        body: Value(key),
      ));

  Future<List<String>> bodies(int serverRoomId) async {
    final r = await db.roomsDao.findByServerRoomId(serverRoomId);
    if (r == null) return const [];
    return (await db.messagesDao.watchRoomMessages(r.localId).first).map((m) => m.body ?? '').toList()..sort();
  }

  test('the doubled row goes and only it: the listed room of the same person keeps all its messages', () async {
    final old = await room(7, 5);
    await message(old, 'old-1', seq: 1);
    final survivor = await room(9, 5);
    await message(survivor, 'kept-1', seq: 1);
    await message(survivor, 'kept-2', seq: 2);

    await serverListsOnly([listed(9, 5)]);

    expect(await db.roomsDao.findByServerRoomId(7), isNull);
    expect(await bodies(9), ['kept-1', 'kept-2']);
    expect((await db.roomsDao.watchRoomsWithLast().first).length, 1);
  });

  test('a listed room with delivered messages is never touched', () async {
    final r = await room(7, 5);
    await message(r, 'a', seq: 1);
    await message(r, 'b', seq: 2);

    await serverListsOnly([listed(7, 5)]);

    expect(await bodies(7), ['a', 'b']);
  });

  test('an unlisted room with a message typed here that has no server number stays', () async {
    final r = await room(7, 5);
    await message(r, 'typed-offline');

    await serverListsOnly([listed(9, 42)]);

    expect(await db.roomsDao.findByServerRoomId(7), isNotNull);
    expect(await bodies(7), ['typed-offline']);
  });

  test('an unlisted room with something waiting in the outbox stays, and goes once the outbox is empty', () async {
    final r = await room(7, 5);
    await message(r, 'delivered', seq: 1);
    final op = await db.outboxDao.enqueue(OutboxCompanion.insert(
      opType: OutboxOpType.react,
      clientKey: 'delivered',
      roomId: r,
      payloadJson: '{}',
      createdAt: 1700000000000,
    ));

    await serverListsOnly([listed(9, 42)]);
    expect(await db.roomsDao.findByServerRoomId(7), isNotNull);

    await db.outboxDao.remove(op);
    await serverListsOnly([listed(9, 42)]);
    expect(await db.roomsDao.findByServerRoomId(7), isNull);
  });

  test('the conversation open now stays, even unlisted, and goes after it is closed', () async {
    final r = await room(7, 5);
    await message(r, 'delivered', seq: 1);
    InAppChatNotifier.instance.setActivePeer(5);

    await serverListsOnly([listed(9, 42)]);
    expect(await db.roomsDao.findByServerRoomId(7), isNotNull);

    InAppChatNotifier.instance.setActivePeer(null);
    await serverListsOnly([listed(9, 42)]);
    expect(await db.roomsDao.findByServerRoomId(7), isNull);
  });
}
