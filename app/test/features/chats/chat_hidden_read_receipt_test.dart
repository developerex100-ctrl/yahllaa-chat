import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';

/// A reader who hides his reading leaves the author two grey ticks: the server answers `received` for those messages and, when the
/// privilege has ended and he reads a new message, tells the author `from_seq` so the old ones are not marked read with it.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> mine(int roomId, String key, int seq, MessageState state) =>
      db.messagesDao.upsertFromServer(MessagesCompanion.insert(
        clientKey: key,
        roomId: roomId,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: seq,
        state: state,
        senderId: const Value(7),
        serverMessageId: Value(900 + seq),
        serverSeq: Value(seq),
        body: Value('m$seq'),
      ));

  Future<MessageState?> stateOf(String key) async =>
      (await db.messagesDao.findByClientKey(key))?.state;

  test('a status update with from_seq marks read only from there up: the old hidden message stays delivered', () async {
    final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(50)));
    await mine(room, 'old', 1, MessageState.delivered);
    await mine(room, 'new', 2, MessageState.delivered);

    await db.messagesDao.markMineSeenUpToSeq(roomId: room, upToSeq: 2, myUserId: 7, fromSeq: 2);

    expect(await stateOf('old'), MessageState.delivered);
    expect(await stateOf('new'), MessageState.read);
  });

  test('without from_seq (an ordinary read) everything up to the seq is read, as before', () async {
    final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(51)));
    await mine(room, 'a', 1, MessageState.delivered);
    await mine(room, 'b', 2, MessageState.delivered);

    await db.messagesDao.markMineSeenUpToSeq(roomId: room, upToSeq: 2, myUserId: 7);

    expect(await stateOf('a'), MessageState.read);
    expect(await stateOf('b'), MessageState.read);
  });

  test('the server status received (what a hidden read looks like to the author) is drawn as delivered, not read', () {
    const mapper = RealtimeMessageMapper();
    final companion = mapper.toCompanion(
      {'id': 1, 'server_seq': 3, 'user_id': 7, 'client_key': 'k', 'message': 'x', 'status': 'received', 'chat_room_id': 50, 'type': 'message'},
      roomLocalId: 1,
      myUserId: 7,
    );

    expect(companion!.state.value, MessageState.delivered);
  });
}
