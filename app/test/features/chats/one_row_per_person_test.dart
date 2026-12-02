// The chats list showed Dina twice: the row of the real room and a nameless row made when the chat was
// opened from search before the server had answered which room it is. One person is one row, on every path.

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show MyDataModel;
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/room_to_conversation_mapper.dart';

import 'support/fake_realtime_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
  });

  tearDown(() async => db.close());

  SyncEngine engine() => SyncEngine(
        http: http,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
        roomsListUrl: '/sync/rooms',
      );

  ChatRepository repo() => ChatRepository(
        roomsDao: db.roomsDao,
        messagesDao: db.messagesDao,
        outboxDao: db.outboxDao,
        mediaUploadsDao: db.mediaUploadsDao,
        syncEngine: engine(),
        currentUserId: () => 1,
        http: http,
        ensureRoomUrl: '/Chat-room/ensure',
      );

  Map<String, dynamic> serverRoom({required String clientKey}) => {
        'room_id': 7,
        'type': 'dm',
        'last_seq': 2,
        'my_last_read_seq': 2,
        'peer_user_id': 5,
        'title': 'Dina',
        'avatar': 'https://x/a.png',
        'last_message': {
          'id': 83,
          'client_key': clientKey,
          'server_seq': 2,
          'chat_room_id': 7,
          'user_id': 1,
          'type': 'message',
          'message': 'hello',
          'created_at': 1700000000000,
        },
      };

  void serverListsRoom(String clientKey) {
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {
            'data': [serverRoom(clientKey: clientKey)],
          },
        );
  }

  test('a chat opened from search while the server cannot answer, sent in, then the list syncs: one row, one named person', () async {
    http.onPost = (path, data, headers) async => throw DioException(requestOptions: RequestOptions(path: path), type: DioExceptionType.connectionTimeout);
    final ref = await repo().ensureDmRoomResolved(serverRoomId: 0, peerUserId: 5);
    final sent = await repo().send(roomLocalId: ref.localId, peerUserId: 5, body: 'hello');
    await db.messagesDao.markSent(clientKey: sent.clientKey, serverMessageId: 83, serverSeq: 2, serverCreatedAt: 1700000000000);

    serverListsRoom(sent.clientKey);
    await engine().syncRoomsList();

    final rooms = await db.roomsDao.watchRoomsWithLast().first;
    expect(rooms.length, 1);
    expect(rooms.single.room.title, 'Dina');
    expect(rooms.single.room.serverRoomId, 7);
    final texts = await db.messagesDao.watchRoomMessages(rooms.single.room.localId).first;
    expect(texts.map((m) => m.body), ['hello']);
  });

  test('a person who already has a real row is opened on that row, not a new one', () async {
    serverListsRoom('k-1');
    await engine().syncRoomsList();

    final ref = await repo().ensureDmRoomResolved(serverRoomId: 0, peerUserId: 5);

    expect((await db.roomsDao.watchRoomsWithLast().first).length, 1);
    expect(ref.localId, (await db.roomsDao.findByServerRoomId(7))!.localId);
  });

  test('a row whose person has no name is not drawn blank: it says user #id like everywhere else', () async {
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {
            'data': [
              {'room_id': 9, 'type': 'dm', 'last_seq': 0, 'my_last_read_seq': 0, 'peer_user_id': 42, 'title': null},
            ],
          },
        );
    await engine().syncRoomsList();

    final row = (await db.roomsDao.watchRoomsWithLast().first).single;

    expect(RoomToConversationMapper.toUserChat(row).name, 'user #42');
  });

  test('a direct chat nobody wrote in is no row of the list, and shows once the first message is there', () async {
    Response<dynamic> answer(int lastSeq) => Response<dynamic>(
          requestOptions: RequestOptions(path: '/sync/rooms'),
          statusCode: 200,
          data: {
            'data': [
              {'room_id': 9, 'type': 'dm', 'last_seq': lastSeq, 'my_last_read_seq': 0, 'peer_user_id': 42, 'title': 'Dina'},
            ],
          },
        );
    http.onGet = (path) async => answer(0);
    await engine().syncRoomsList();
    expect(await db.roomsDao.watchListedRooms().first, isEmpty);

    http.onGet = (path) async => answer(1);
    await engine().syncRoomsList();
    expect((await db.roomsDao.watchListedRooms().first).single.room.title, 'Dina');
  });

  test('an old direct chat with messages and no last_message_at stays a row of the list', () async {
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/sync/rooms'),
          statusCode: 200,
          data: {
            'data': [
              {'room_id': 9, 'type': 'dm', 'last_seq': 40, 'my_last_read_seq': 40, 'peer_user_id': 42, 'title': 'Dina', 'last_message_at': null},
            ],
          },
        );
    await engine().syncRoomsList();
    expect((await db.roomsDao.watchListedRooms().first).single.room.title, 'Dina');
  });

  Map<String, dynamic> listOf(List<Map<String, dynamic>> rooms, {required bool hasMore}) => {
        'success': true,
        'data': rooms,
        'paginates': {'has_more': hasMore, 'next_before_room_id': null, 'per_page': 30, 'total_rooms': rooms.length},
      };

  void serverAnswers(Map<String, dynamic> body) {
    http.onGet = (path) async => Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: body);
  }

  test('a room the server no longer lists, in a complete answer, leaves the list with its messages', () async {
    serverListsRoom('k-1');
    await engine().syncRoomsList();
    expect((await db.roomsDao.watchRoomsWithLast().first).length, 1);

    serverAnswers(listOf([{'room_id': 9, 'type': 'dm', 'last_seq': 0, 'my_last_read_seq': 0, 'peer_user_id': 42, 'title': 'Other'}], hasMore: false));
    await engine().syncRoomsList();

    final rooms = await db.roomsDao.watchRoomsWithLast().first;
    expect(rooms.map((r) => r.room.serverRoomId), [9]);
    expect(await db.roomsDao.findByServerRoomId(7), isNull);
  });

  test('an answer that has a next page never removes a room', () async {
    serverListsRoom('k-1');
    await engine().syncRoomsList();

    serverAnswers(listOf([{'room_id': 9, 'type': 'dm', 'last_seq': 0, 'my_last_read_seq': 0, 'peer_user_id': 42, 'title': 'Other'}], hasMore: true));
    await engine().syncRoomsList();

    expect((await db.roomsDao.watchRoomsWithLast().first).length, 2);
  });

  test('the room with myself is named You, not my own name', () async {
    MyDataModel.fromJson({'id': 7});
    serverAnswers(listOf([{'room_id': 3, 'type': 'dm', 'last_seq': 0, 'my_last_read_seq': 0, 'peer_user_id': 7, 'title': 'My Own Name'}], hasMore: false));
    await engine().syncRoomsList();

    final row = (await db.roomsDao.watchRoomsWithLast().first).single;

    expect(RoomToConversationMapper.toUserChat(row).name, ChatStrings.you);
  });
  test('a person who opened the app before the upgrade: the old nameless room and its old message become the one named row, nothing lost', () async {
    final old = await db.roomsDao.getOrCreateDmRoom(serverRoomId: 7, peerUserId: null);
    await db.messagesDao.upsertFromServer(MessagesCompanion.insert(
      clientKey: 'old-1',
      roomId: old,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: 1690000000000,
      state: MessageState.sent,
      serverMessageId: const Value(11),
      body: const Value('written before the upgrade'),
    ));

    serverListsRoom('k-new');
    await engine().syncRoomsList();

    final rows = await db.roomsDao.watchRoomsWithLast().first;
    expect(rows.length, 1);
    expect(rows.single.room.localId, old);
    expect(rows.single.room.title, 'Dina');
    expect(rows.single.room.peerUserId, 5);
    final texts = await db.messagesDao.watchRoomMessages(old).first;
    expect(texts.map((m) => m.body), contains('written before the upgrade'));
  });
}
