import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/chats/data/engine/in_app_chat_notifier.dart';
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

  Map<String, dynamic> msg(int seq, {int from = 2, String? name}) => {
        'id': 100 + seq,
        'client_key': 'srv-$seq',
        'server_seq': seq,
        'chat_room_id': 7,
        'user_id': from,
        if (name != null) 'sender_name': name,
        'type': 'text',
        'message': 'hello $seq',
        'created_at': 1700000000000 + seq,
      };

  Future<int> seedGroup() => db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: RoomType.group,
        serverRoomId: const Value(7),
        lastServerSeq: const Value(4),
        myLastReadSeq: const Value(4),
      ));

  test('a group row says who sent the last message, then what it says; mine says You', () async {
    final id = await seedGroup();
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {'data': [msg(5, name: 'Lina')]},
        );
    await engine().catchUp(roomLocalId: id, serverRoomId: 7);
    var row = (await db.roomsDao.watchRoomsWithLast().first).single;
    expect(RoomToConversationMapper.groupPreview(row, myId: 1), 'Lina: hello 5');
    expect(row.room.unreadCount, 1);

    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {'data': [msg(6, from: 1)]},
        );
    await engine().catchUp(roomLocalId: id, serverRoomId: 7);
    row = (await db.roomsDao.watchRoomsWithLast().first).single;
    expect(RoomToConversationMapper.groupPreview(row, myId: 1), endsWith(': hello 6'));
    expect(RoomToConversationMapper.groupPreview(row, myId: 1), isNot(contains('Lina')));
  });
}
