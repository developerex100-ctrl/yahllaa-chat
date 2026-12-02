import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  const mapper = RealtimeMessageMapper();

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Map<String, dynamic> wire({String? message, List<Map<String, dynamic>>? albums, bool senderDeleted = false, bool receiverDeleted = false}) => {
        'id': 77,
        'server_seq': 3,
        'client_key': 'k-77',
        'sender_id': 5,
        'kind': 'user',
        'type': 'img',
        'message': message,
        'sender_deleted': senderDeleted,
        'receiver_deleted': receiverDeleted,
        'albums': albums,
        'reacts': null,
        'status': 'received',
        'created_at': '2026-11-02T10:00:00+00:00',
      };

  test('a tombstone from the sync wipes the words and the files already cached and marks the message deleted', () async {
    final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(10)));
    final live = mapper.toCompanion(
      wire(message: 'secret words', albums: [
        {'id': 1, 'file': 'pre-sign/secret.jpg', 'type': 'img'},
      ]),
      roomLocalId: room,
    )!;
    await db.messagesDao.upsertFromServer(live);
    expect((await db.messagesDao.findByClientKey('k-77'))!.body, 'secret words');
    expect((await db.messagesDao.findByClientKey('k-77'))!.attachmentJson, isNotNull);

    final tomb = mapper.toCompanion(wire(senderDeleted: true, receiverDeleted: true), roomLocalId: room, myUserId: 9)!;
    await db.messagesDao.upsertFromServer(tomb);

    final row = (await db.messagesDao.findByClientKey('k-77'))!;
    expect(row.body, isNull);
    expect(row.attachmentJson, isNull);
    expect(row.deleteState, MessageDeleteState.deletedForAll);
  });

  test('a message the sync reports deleted for me only is marked deleted for me and has no words', () async {
    final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(10)));
    await db.messagesDao.upsertFromServer(mapper.toCompanion(wire(message: 'mine'), roomLocalId: room)!);

    await db.messagesDao.upsertFromServer(
      mapper.toCompanion(wire(receiverDeleted: true), roomLocalId: room, myUserId: 9)!,
    );

    final row = (await db.messagesDao.findByClientKey('k-77'))!;
    expect(row.body, isNull);
    expect(row.deleteState, MessageDeleteState.deletedForMe);
  });
}
