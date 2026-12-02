import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/chat_name_look.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/room_to_conversation_mapper.dart';

import 'support/fake_realtime_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the chats list row of a person with a blank title says user #<id> in English words, as the server does', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final http = FakeRealtimeHttp();
    http.onGet = (path) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {
            'data': [
              {'room_id': 9, 'type': 'dm', 'last_seq': 0, 'my_last_read_seq': 0, 'peer_user_id': 42, 'title': '   '},
            ],
          },
        );
    await SyncEngine(
      http: http,
      messagesDao: db.messagesDao,
      roomsDao: db.roomsDao,
      syncStateDao: db.syncStateDao,
      sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
      roomsListUrl: '/sync/rooms',
    ).syncRoomsList();

    final row = (await db.roomsDao.watchRoomsWithLast().first).single;

    expect(RoomToConversationMapper.toUserChat(row).name, 'user #42');
    expect(chatUnnamedUserName(42), 'user #42');
  });
}
