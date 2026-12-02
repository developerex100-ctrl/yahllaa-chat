import 'dart:convert';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/channels/domain/usecases/channel_usecases.dart';
import 'package:general/src/features/channels/presentation/channel_chat/bloc/channel_chat_bloc.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/groups/domain/entities/group_entity.dart';
import 'package:general/src/features/groups/domain/usecases/group_usecases.dart';
import 'package:general/src/features/groups/presentation/group_chat/bloc/group_chat_bloc.dart';

import 'support/fake_realtime_http.dart';

class _FakeMembers implements FetchGroupMembersUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeDetail implements FetchGroupDetailUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeChannelMembers implements FetchChannelMembersUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeChannelDetail implements FetchChannelDetailUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakePinChannelMessage implements PinChannelMessageUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _SeededGroupBloc extends GroupChatBloc {
  _SeededGroupBloc(super.repo, super.client, super.members, super.detail);

  void seed(int roomLocalId) => emit(state.copyWith(group: const GroupEntity(id: 9, chatRoomId: 77), roomLocalId: roomLocalId));
}

class _SeededChannelBloc extends ChannelChatBloc {
  _SeededChannelBloc(super.repo, super.client, super.members, super.detail, super.pin);

  void seed(int roomLocalId) => emit(state.copyWith(channel: const ChannelEntity(id: 5, chatRoomId: 78), roomLocalId: roomLocalId));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;
  late RealtimeClient client;
  late ChatRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
    final engine = SyncEngine(
      http: http,
      messagesDao: db.messagesDao,
      roomsDao: db.roomsDao,
      syncStateDao: db.syncStateDao,
      sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
      roomsListUrl: '/sync/rooms',
    );
    client = RealtimeClient(messagesDao: db.messagesDao, roomsDao: db.roomsDao, syncStateDao: db.syncStateDao, syncEngine: engine);
    repo = ChatRepository(
      roomsDao: db.roomsDao,
      messagesDao: db.messagesDao,
      outboxDao: db.outboxDao,
      mediaUploadsDao: db.mediaUploadsDao,
      syncEngine: engine,
      currentUserId: () => 100,
    );
    MyDataModel.fromJson(const {'id': 100});
    ChatRepository.readReceiptEvery = const Duration(milliseconds: 150);
  });

  tearDown(() async {
    await client.dispose();
    ChatRepository.readReceiptEvery = const Duration(seconds: 5);
    MyDataModel.getInstance().clearInstance();
    await db.close();
  });

  Future<(int, List<Message>)> seedRoomWithMessages(int serverRoomId) async {
    final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.group, serverRoomId: drift.Value(serverRoomId)));
    for (var seq = 1; seq <= 60; seq++) {
      await db.messagesDao.upsertFromServer(MessagesCompanion.insert(
        clientKey: 'k$serverRoomId-$seq',
        roomId: room,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: seq,
        state: MessageState.delivered,
        serverMessageId: drift.Value(1000 + seq),
        serverSeq: drift.Value(seq),
        senderId: const drift.Value(200),
        body: drift.Value('m$seq'),
      ));
    }
    final all = await db.select(db.messages).get();
    all.sort((a, b) => a.serverSeq!.compareTo(b.serverSeq!));
    return (room, all);
  }

  Future<List<OutboxData>> readOps() async => (await db.select(db.outbox).get()).where((o) => o.opType == OutboxOpType.markRead).toList();

  test('sixty messages in a group cost two read requests, the last one carrying the newest seq', () async {
    final (room, all) = await seedRoomWithMessages(77);
    final bloc = _SeededGroupBloc(repo, client, _FakeMembers(), _FakeDetail())..seed(room);

    for (var i = 1; i <= 60; i++) {
      bloc.add(GroupMessagesUpdatedEvent(all.take(i).toList()));
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));

    final ops = await readOps();
    expect(http.postCalls.where((p) => p.path.contains('/read')), isEmpty, reason: 'nothing goes straight to the wire per message');
    expect(ops.length, lessThanOrEqualTo(2));
    expect(ops.every((o) => (jsonDecode(o.payloadJson)['__path'] as String).endsWith('/groups/9/read')), isTrue);
    expect(jsonDecode(ops.last.payloadJson)['last_read_seq'], 60, reason: 'the last word is the newest seq, none is lost');
    await bloc.close();
  });

  test('the newest seq is not lost when the screen closes inside the window', () async {
    final (room, all) = await seedRoomWithMessages(77);
    final bloc = _SeededGroupBloc(repo, client, _FakeMembers(), _FakeDetail())..seed(room);

    bloc.add(GroupMessagesUpdatedEvent(all.take(1).toList()));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    bloc.add(GroupMessagesUpdatedEvent(all.take(60).toList()));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await bloc.close();
    await Future<void>.delayed(const Duration(milliseconds: 400));

    final ops = await readOps();
    expect(jsonDecode(ops.last.payloadJson)['last_read_seq'], 60);
  });

  test('a read that could not be queued does not mark the seq as reported', () async {
    final (room, all) = await seedRoomWithMessages(77);
    final bloc = _SeededGroupBloc(repo, client, _FakeMembers(), _FakeDetail())..seed(room);

    bloc.add(GroupMessagesUpdatedEvent(all.take(10).toList()));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect((await readOps()).length, 1);

    await db.delete(db.outbox).go();
    bloc.add(GroupMessagesUpdatedEvent(all.take(10).toList()));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(await readOps(), isEmpty, reason: 'the same seq is not repeated once reported');

    bloc.add(GroupMessagesUpdatedEvent(all.take(11).toList()));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(jsonDecode((await readOps()).last.payloadJson)['last_read_seq'], 11);
    await bloc.close();
  });

  test('sixty messages in a channel cost two read requests too', () async {
    final (room, all) = await seedRoomWithMessages(78);
    final bloc = _SeededChannelBloc(repo, client, _FakeChannelMembers(), _FakeChannelDetail(), _FakePinChannelMessage())..seed(room);

    for (var i = 1; i <= 60; i++) {
      bloc.add(ChannelMessagesUpdatedEvent(all.take(i).toList()));
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));

    final ops = await readOps();
    expect(http.postCalls.where((p) => p.path.contains('/read')), isEmpty);
    expect(ops.length, lessThanOrEqualTo(2));
    expect(jsonDecode(ops.last.payloadJson)['last_read_seq'], 60);
    await bloc.close();
  });
}
