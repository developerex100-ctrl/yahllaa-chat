// test_feature: isolate
// The limit on messages to someone who is not a friend, on the real private chat page: only MY messages in the conversation count (the other
// person's do not), an agency owner is not stopped, and before the app settings were read the page asks nothing (the server decides).
// Real MessagesPage and FetchMessagesBloc on an in-memory database, like private_chat_message_edit_test.

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/message_editor.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/messages_dao.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/messages.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:general/src/features/messages/stranger_message_cap.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

import 'support/fake_realtime_http.dart';

class _NoClose implements CloseChatUC {
  @override
  ResultFuture<void> call(int params) async => const Right(null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoOnline implements OnlineUserUC {
  @override
  ResultFuture<UserStatusEntity> call(String params) async => const Right(UserStatusEntity(online: 0));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _serverRoom = 55;
const _peer = 11;
const _me = 100;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late RealtimeClient client;
  late FetchMessagesBloc bloc;

  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('stranger_cap_hive_').path);
  });

  setUp(() {
    MessageEditor.resetForTest();
    StrangerMessageCap.resetForTest();
  });

  tearDown(StrangerMessageCap.resetForTest);

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The page of a conversation with [said] on it (each: who said it), opened with [extras].
  Future<void> open(WidgetTester tester, {required List<int> said, required Map<String, Object?> extras}) async {
    await tester.runAsync(() async {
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
        currentUserId: () => _me,
        onEnqueued: () {},
      );
      client = RealtimeClient(messagesDao: db.messagesDao, roomsDao: db.roomsDao, syncStateDao: db.syncStateDao, syncEngine: engine);
      MyDataModel.fromJson(const {'id': _me});
      bloc = FetchMessagesBloc(_NoClose(), repo, client);
      di.registerSingleton<RoomsDao>(db.roomsDao);
      di.registerSingleton<MessagesDao>(db.messagesDao);
      di.registerSingleton<ChatRepository>(repo);
      di.registerSingleton<RealtimeClient>(client);
      di.registerSingleton<FetchMessagesBloc>(bloc);
      di.registerSingleton<ToggleAppBarBloc>(ToggleAppBarBloc());
      di.registerSingleton<TextFieldBloc>(TextFieldBloc());
      di.registerSingleton<UserOnlineBloc>(UserOnlineBloc(_NoOnline()));
      di.registerSingleton<SendMessagesBloc>(SendMessagesBloc(repo));
      await db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: RoomType.dm,
        serverRoomId: const drift.Value(_serverRoom),
        peerUserId: const drift.Value(_peer),
      ));
      for (var i = 0; i < said.length; i++) {
        final at = DateTime.now().subtract(Duration(minutes: said.length - i)).millisecondsSinceEpoch;
        await db.messagesDao.insertPending(MessagesCompanion(
          clientKey: drift.Value('k$i'),
          serverMessageId: drift.Value(3000 + i),
          serverSeq: drift.Value(i + 1),
          roomId: const drift.Value(1),
          senderId: drift.Value(said[i]),
          kind: const drift.Value(MessageKind.user),
          type: const drift.Value(MessageContentType.text),
          body: drift.Value('said number $i'),
          createdAtClient: drift.Value(at),
          serverCreatedAt: drift.Value(at),
          state: const drift.Value(MessageState.sent),
        ));
      }
    });
    addTearDown(() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.runAsync(() async {
        await bloc.close();
        await client.dispose();
        RealtimeLinks.clear();
        MyDataModel.getInstance().clearInstance();
        await GetIt.instance.reset();
        unawaited(db.close());
      });
    });
    addTearDown(AppToast.resetForTest);
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        navigatorKey: navKey,
        home: MessagesPage(
          params: MessagesParameter(name: 'Sara', image: '', userId: '$_peer', conversationId: _serverRoom, hasColorName: false, extras: extras),
        ),
      ),
    ));
    await pumpUntil(tester, () => find.text('said number 0').evaluate().isNotEmpty);
  }

  Future<void> typeAndSend(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).last, 'a new message');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('composer_send')));
    await settle(tester);
  }

  Finder limitToast() => find.text(ChatStrings.youHaveReachedLimitMessages);

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  testWidgets('three messages of mine to a stranger with the limit at three: the toast comes and nothing is queued', (tester) async {
    StrangerMessageCap.apply({'limit_chat_message': 3, 'limit_chat_message_unlimited': false});
    await open(tester, said: [_me, _me, _me], extras: {'not_friend': true});

    await typeAndSend(tester);

    expect(limitToast(), findsOneWidget);
    final queued = await tester.runAsync(() => db.outboxDao.waitingOfType(OutboxOpType.sendMsg));
    expect(queued, isEmpty, reason: 'the message was stopped before it reached the outbox');
    await teardown(tester);
  });

  testWidgets('five messages of the other person and none of mine: nothing stops me, only my own messages count', (tester) async {
    StrangerMessageCap.apply({'limit_chat_message': 3, 'limit_chat_message_unlimited': false});
    await open(tester, said: [_peer, _peer, _peer, _peer, _peer], extras: {'not_friend': true});

    await typeAndSend(tester);

    expect(limitToast(), findsNothing);
    await teardown(tester);
  });

  testWidgets('an agency owner is not stopped by the limit that stops everybody else', (tester) async {
    StrangerMessageCap.apply({'limit_chat_message': 3, 'limit_chat_message_unlimited': false});
    await open(tester, said: [_me, _me, _me], extras: {'not_friend': true, 'stranger_cap_exempt': true});

    await typeAndSend(tester);

    expect(limitToast(), findsNothing);
    await teardown(tester);
  });

  testWidgets('before the app settings were read the page does not stop the sender: the server decides', (tester) async {
    await open(tester, said: [_me, _me, _me, _me], extras: {'not_friend': true});

    await typeAndSend(tester);

    expect(limitToast(), findsNothing);
    await teardown(tester);
  });
}
