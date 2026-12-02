// test_feature: isolate
// The private chat's jump (a reply card or a search hit): the bloc brings older pages in until the message is among them, and says
// "missed" once it reaches the top of the chat without it. Real bloc, real repository on an in-memory database.

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/domain/fetch_messages_params.dart';
import 'package:general/src/features/messages/domain/usecases/close_chat_uc.dart';
import 'package:general/src/features/messages/messages.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/fetch_messages/fetch_messages_bloc.dart';
import 'package:get_it/get_it.dart';

import 'support/fake_realtime_http.dart';

class _NoClose implements CloseChatUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _serverRoom = 55;
const _peer = 11;
const _total = 120;

int _idOfSeq(int seq) => 1000 + seq;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late RealtimeClient client;
  late FetchMessagesBloc bloc;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final engine = SyncEngine(
      http: FakeRealtimeHttp(),
      messagesDao: db.messagesDao,
      roomsDao: db.roomsDao,
      syncStateDao: db.syncStateDao,
      sinceSeqUrl: (r, s) => '/rooms/$r/messages?since_seq=$s',
      beforeSeqUrl: (r, b, {int limit = 30}) => '/rooms/$r/messages?before_seq=$b&limit=$limit',
      roomsListUrl: '/sync/rooms',
    );
    final repo = ChatRepository(
      roomsDao: db.roomsDao,
      messagesDao: db.messagesDao,
      outboxDao: db.outboxDao,
      mediaUploadsDao: db.mediaUploadsDao,
      syncEngine: engine,
      currentUserId: () => 100,
    );
    client = RealtimeClient(
      messagesDao: db.messagesDao,
      roomsDao: db.roomsDao,
      syncStateDao: db.syncStateDao,
      syncEngine: engine,
    );
    MyDataModel.fromJson(const {'id': 100});

    final localId = await db.roomsDao.insertRoom(RoomsCompanion.insert(
      type: RoomType.dm,
      serverRoomId: const drift.Value(_serverRoom),
      peerUserId: const drift.Value(_peer),
    ));
    for (var seq = 1; seq <= _total; seq++) {
      await db.messagesDao.insertPending(MessagesCompanion(
        clientKey: drift.Value('k$seq'),
        serverMessageId: drift.Value(_idOfSeq(seq)),
        serverSeq: drift.Value(seq),
        roomId: drift.Value(localId),
        senderId: const drift.Value(_peer),
        kind: const drift.Value(MessageKind.user),
        type: const drift.Value(MessageContentType.text),
        body: drift.Value('body $seq'),
        createdAtClient: drift.Value(seq),
        state: const drift.Value(MessageState.sent),
      ));
    }

    bloc = FetchMessagesBloc(_NoClose(), repo, client);
    bloc.add(const FetchMessagesEvent(
      params: FetchMessagesParamsUC(userId: '$_peer', chatId: _serverRoom),
      isFirstPage: true,
      isLoading: false,
    ));
    await bloc.stream.firstWhere((s) => s.reqState == RequestState.loaded).timeout(const Duration(seconds: 10));
    // the open handler still has its tail (relink, read marks) to run; the test must not tear di down under it
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });

  tearDown(() async {
    await bloc.close();
    await client.dispose();
    RealtimeLinks.clear();
    MyDataModel.getInstance().clearInstance();
    await GetIt.instance.reset();
    await db.close();
  });

  Future<FetchMessagesState> until(bool Function(FetchMessagesState) done) async {
    if (done(bloc.state)) return bloc.state;
    return bloc.stream.firstWhere(done).timeout(const Duration(seconds: 10));
  }

  test('the chat opens on the newest page only, so the older message is really not loaded', () {
    expect(bloc.state.data, hasLength(50));
    expect(bloc.state.data.any((m) => m.id == _idOfSeq(10)), isFalse);
    expect(bloc.state.data.any((m) => m.id == _idOfSeq(_total)), isTrue);
  });

  test('a jump to a loaded message sets the target at once and asks for nothing', () async {
    bloc.add(JumpToMessageEvent(_idOfSeq(_total - 3)));
    final s = await until((s) => s.messageIdToMove == _idOfSeq(_total - 3));

    expect(s.jumpMissed, isFalse);
    expect(s.data, hasLength(50), reason: 'no older page was fetched');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(bloc.state.data, hasLength(50));
    expect(bloc.state.jumpMissed, isFalse);
  });

  test('a jump to a message older than the loaded window brings older pages in until it is among them', () async {
    bloc.add(JumpToMessageEvent(_idOfSeq(10)));
    final s = await until((s) => s.data.any((m) => m.id == _idOfSeq(10)));

    expect(s.messageIdToMove, _idOfSeq(10), reason: 'the target stays so the page can scroll to it');
    expect(s.jumpMissed, isFalse);
    expect(s.data.length, greaterThan(50));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(bloc.state.jumpMissed, isFalse, reason: 'found, so never reported missing');
  });

  test('a jump to a message that is nowhere in the chat walks to the top and reports jumpMissed', () async {
    bloc.add(const JumpToMessageEvent(987654));
    final s = await until((s) => s.jumpMissed);

    expect(s.data, hasLength(_total), reason: 'every older page was tried before giving up');
    expect(s.messageIdToMove, 987654);
  });

  test('after a miss the target is cleared and a later jump to a real message works again', () async {
    bloc.add(const JumpToMessageEvent(987654));
    await until((s) => s.jumpMissed);
    bloc.add(const ClearJumpTargetEvent());
    await until((s) => s.messageIdToMove == null);
    expect(bloc.state.jumpMissed, isFalse);

    bloc.add(JumpToMessageEvent(_idOfSeq(5)));
    final s = await until((s) => s.messageIdToMove == _idOfSeq(5));
    expect(s.jumpMissed, isFalse);
    expect(s.data.any((m) => m.id == _idOfSeq(5)), isTrue);
  });
}
