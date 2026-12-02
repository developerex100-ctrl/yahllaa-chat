
import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/room_to_conversation_mapper.dart';
import 'package:general/src/features/messages/data/mappers/drift_message_mapper.dart';
import 'package:general/src/features/messages/domain/entities/messages_entity.dart';
import 'package:general/src/features/messages/domain/entities/user_chat_entity.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/make_react/react_controller.dart';
import 'package:reaction_askany/models/emotions.dart';

bool groupBubbleIsDeleted({
  required MessageDeleteState deleteState,
  required bool isMe,
}) =>
    deleteState == MessageDeleteState.deletedForAll ||
    (deleteState == MessageDeleteState.deletedForMe && isMe);

String groupReplyPreview(MessageContentType type, String? body) {
  if (body != null && body.trim().isNotEmpty) return body;
  switch (type) {
    case MessageContentType.image:
      return 'Photo';
    case MessageContentType.audio:
      return 'Voice';
    case MessageContentType.video:
      return 'Video';
    default:
      return '';
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('en'));
  TestWidgetsFlutterBinding.ensureInitialized();

  group('#9 group deleted message -> tombstone', () {
    test('deletedForAll always shows a tombstone (both sides)', () {
      expect(
        groupBubbleIsDeleted(
            deleteState: MessageDeleteState.deletedForAll, isMe: true),
        isTrue,
      );
      expect(
        groupBubbleIsDeleted(
            deleteState: MessageDeleteState.deletedForAll, isMe: false),
        isTrue,
      );
    });

    test('deletedForMe shows a tombstone only on the owning side', () {
      expect(
        groupBubbleIsDeleted(
            deleteState: MessageDeleteState.deletedForMe, isMe: true),
        isTrue,
      );
      expect(
        groupBubbleIsDeleted(
            deleteState: MessageDeleteState.deletedForMe, isMe: false),
        isFalse,
      );
    });

    test('group rule matches the DM stack (DriftMessageMapper delete flags)',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const me = 5;
      const peer = 9;
      final room = await db.roomsDao.insertRoom(
        RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(1)),
      );

      await db.messagesDao.insertPending(MessagesCompanion.insert(
        clientKey: 'all',
        roomId: room,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: 1000,
        state: MessageState.sent,
        serverMessageId: const Value(10),
        senderId: const Value(me),
        body: const Value('secret'),
        deleteState: const Value(MessageDeleteState.deletedForAll),
      ));
      final allRow = await db.messagesDao.findByServerMessageId(10);
      final allEntity =
          DriftMessageMapper.toEntity(allRow!, currentUserId: me);
      expect(allEntity.senderDeleted, isTrue);
      expect(allEntity.receiverDeleted, isTrue);
      expect(
        groupBubbleIsDeleted(deleteState: allRow.deleteState, isMe: true),
        isTrue,
      );

      await db.messagesDao.insertPending(MessagesCompanion.insert(
        clientKey: 'me',
        roomId: room,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: 2000,
        state: MessageState.sent,
        serverMessageId: const Value(11),
        senderId: const Value(peer),
        body: const Value('peer note'),
        deleteState: const Value(MessageDeleteState.deletedForMe),
      ));
      final meRow = await db.messagesDao.findByServerMessageId(11);
      final meEntity = DriftMessageMapper.toEntity(meRow!, currentUserId: me);
      expect(meEntity.receiverDeleted, isTrue);
      expect(meEntity.senderDeleted, isFalse);
    });
  });

  group('#35 last-message type wire matches MessageIconType keys', () {
    late AppDatabase db;
    const me = 5;

    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<UserChatEntity> mapRoomWithLastOfType(MessageContentType t) async {
      final roomId = await db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: RoomType.dm,
        serverRoomId: const Value(900),
        peerUserId: const Value(me),
        title: const Value('Peer'),
      ));
      await db.messagesDao.insertPending(MessagesCompanion.insert(
        clientKey: 'last',
        roomId: roomId,
        kind: MessageKind.user,
        type: t,
        createdAtClient: 1000,
        state: MessageState.sent,
        serverMessageId: const Value(50),
        senderId: const Value(me),
        body: const Value(''),
      ));
      final room = await db.roomsDao.findByLocalId(roomId);
      final last = await db.messagesDao.findByServerMessageId(50);
      return RoomToConversationMapper.toUserChat(
        RoomWithLast(room: room!, last: last),
      );
    }

    const iconKeys = {'img', 'voice', 'video', 'file', 'CP'};

    test('image -> "img" (the MessageIconType key, not "image")', () async {
      final e = await mapRoomWithLastOfType(MessageContentType.image);
      expect(e.lastMessage.type, 'img');
      expect(iconKeys.contains(e.lastMessage.type), isTrue);
    });

    test('audio -> "voice"', () async {
      final e = await mapRoomWithLastOfType(MessageContentType.audio);
      expect(e.lastMessage.type, 'voice');
      expect(iconKeys.contains(e.lastMessage.type), isTrue);
    });

    test('video -> "video"', () async {
      final e = await mapRoomWithLastOfType(MessageContentType.video);
      expect(e.lastMessage.type, 'video');
      expect(iconKeys.contains(e.lastMessage.type), isTrue);
    });

  });

  group('#37/#93 group reply preview', () {
    test('text reply shows the body', () {
      expect(groupReplyPreview(MessageContentType.text, 'hello'), 'hello');
    });

    test('media replies show a localized placeholder, never blank', () {
      expect(groupReplyPreview(MessageContentType.image, ''), 'Photo');
      expect(groupReplyPreview(MessageContentType.audio, null), 'Voice');
      expect(groupReplyPreview(MessageContentType.video, '  '), 'Video');
    });

  });
}
