import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/chats/data/engine/in_app_chat_notifier.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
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
    MyDataModel.fromJson({'id': 1});
    InAppChatNotifier.instance.clearActive();
  });
  tearDown(() async => db.close());

  SyncEngine engine() => SyncEngine(
        http: http,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
      );

  Future<int> seed(RoomType type, {int peer = 0}) => db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: type,
        serverRoomId: const Value(7),
        peerUserId: peer == 0 ? const Value.absent() : Value(peer),
        lastServerSeq: const Value(4),
        myLastReadSeq: const Value(4),
      ));

  Map<String, dynamic> msg(int seq, {int from = 2}) => {
        'id': 100 + seq,
        'client_key': 'srv-$seq',
        'server_seq': seq,
        'chat_room_id': 7,
        'user_id': from,
        'type': 'text',
        'message': 'm$seq',
        'created_at': 1700000000000 + seq,
      };

  void serve(List<Map<String, dynamic>> msgs) => http.onGet = (path) async => Response<dynamic>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {'data': msgs},
      );

  for (final type in [RoomType.dm, RoomType.group]) {
    test('${type.name}: a message that arrives while the list is open adds one to unread and is not marked read', () async {
      final id = await seed(type, peer: type == RoomType.dm ? 2 : 0);
      serve([msg(5)]);
      await engine().catchUp(roomLocalId: id, serverRoomId: 7);
      final room = (await db.roomsDao.findByLocalId(id))!;
      expect(room.unreadCount, 1);
      expect(room.myLastReadSeq, 4, reason: 'arriving is not reading');
    });
  }

  test('my own message and a system message do not count as unread', () async {
    final id = await seed(RoomType.group);
    serve([msg(5, from: 1)]);
    await engine().catchUp(roomLocalId: id, serverRoomId: 7);
    expect((await db.roomsDao.findByLocalId(id))!.unreadCount, 0);
  });

  test('a message of the conversation that is open now is not unread', () async {
    final id = await seed(RoomType.group);
    InAppChatNotifier.instance.setActiveGroup(7);
    serve([msg(5)]);
    await engine().catchUp(roomLocalId: id, serverRoomId: 7);
    expect((await db.roomsDao.findByLocalId(id))!.unreadCount, 0);
  });

  test('opening the conversation zeroes the count', () async {
    final id = await seed(RoomType.group);
    serve([msg(5), msg(6)]);
    await engine().catchUp(roomLocalId: id, serverRoomId: 7);
    expect((await db.roomsDao.findByLocalId(id))!.unreadCount, 2);
    await db.roomsDao.markRead(id, 6);
    final room = (await db.roomsDao.findByLocalId(id))!;
    expect(room.unreadCount, 0);
    expect(room.myLastReadSeq, 6);
  });

  /// What the live path does with one message: the row, then the meta (which counts it and raises lastServerSeq).
  Future<void> live(int roomId, Map<String, dynamic> json) async {
    final companion = RealtimeMessageMapper().toCompanion(json, roomLocalId: roomId, myUserId: 1)!;
    final localId = await db.messagesDao.upsertFromServer(companion);
    await db.roomsDao.applyIncomingMessageMeta(
      roomLocalId: roomId,
      lastMessageLocalId: localId,
      serverSeq: json['server_seq'] as int,
      serverCreatedAt: 1700000000000,
      incrementUnread: true,
    );
  }

  test('the room is at 4, 8 arrives live, the gap 5, 6 and 7 is filled: four unread, not one', () async {
    final id = await seed(RoomType.group);
    await live(id, msg(8));
    serve([msg(5), msg(6), msg(7), msg(8)]);
    await engine().fillGap(roomLocalId: id, serverRoomId: 7, expectedAfterSeq: 8, beforeMax: 4);
    expect((await db.roomsDao.findByLocalId(id))!.unreadCount, 4);
  });

  test('6 arrives live before the gap of 8 is filled and the pull brings 6 and 7 again: each message counts once', () async {
    final id = await seed(RoomType.group);
    await live(id, msg(6));
    await live(id, msg(8));
    serve([msg(5), msg(6), msg(7), msg(8)]);
    await engine().fillGap(roomLocalId: id, serverRoomId: 7, expectedAfterSeq: 8, beforeMax: 4);
    await engine().catchUp(roomLocalId: id, serverRoomId: 7);
    expect((await db.roomsDao.findByLocalId(id))!.unreadCount, 4);
  });
}
