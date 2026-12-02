// test_feature: isolate
// Editing a message of the private chat, like WhatsApp, on the real page: a long press on my own text message offers "Edit message"
// (not on somebody else's, not on an old one), the sheet takes the new words and closes at once, the row shows them with "Edited"
// before the server has answered; a refusal puts the old words back and tells the reason in a toast; the other person's edit arrives
// live and the bubble follows. Real MessagesPage on the app's own navigator key, real bloc, real repository on an in-memory
// database; the page's blocs come from di like in the app.

import 'dart:async';
import 'dart:convert';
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
import 'package:general/src/features/chats/data/engine/outbox_worker.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/messages_dao.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/messages.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

import 'support/dio_put_http.dart';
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

/// The server's side of the one route: records what the page sent and answers as it is told, when [hold] (if set) is completed.
class _Dio extends Fake implements DioFactory {
  final puts = <({String path, dynamic data})>[];
  Completer<void>? hold;
  Object? refuse;
  Map<String, dynamic> Function(Map<String, dynamic> sent)? answer;

  @override
  Future<Response<dynamic>> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    puts.add((path: path, data: data));
    await hold?.future;
    final problem = refuse;
    if (problem != null) throw problem;
    return Response<dynamic>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'data': answer!(data as Map<String, dynamic>)},
    );
  }
}

const _serverRoom = 55;
const _peer = 11;
const _me = 100;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late RealtimeClient client;
  late FetchMessagesBloc bloc;
  late _Dio dio;

  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('private_edit_hive_').path);
  });

  setUp(MessageEditor.resetForTest);

  Future<void> say(int seq, {required int by, required String body, required int ageMinutes, MessageContentType type = MessageContentType.text}) async {
    await db.messagesDao.insertPending(MessagesCompanion(
      clientKey: drift.Value('k$seq'),
      serverMessageId: drift.Value(2000 + seq),
      serverSeq: drift.Value(seq),
      roomId: const drift.Value(1),
      senderId: drift.Value(by),
      kind: const drift.Value(MessageKind.user),
      type: drift.Value(type),
      body: drift.Value(body),
      createdAtClient: drift.Value(DateTime.now().subtract(Duration(minutes: ageMinutes)).millisecondsSinceEpoch),
      serverCreatedAt: drift.Value(DateTime.now().subtract(Duration(minutes: ageMinutes)).millisecondsSinceEpoch),
      state: const drift.Value(MessageState.sent),
    ));
  }

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> build(WidgetTester tester) async {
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
      dio = _Dio();
      late final ChatRepository repo;
      final worker = OutboxWorker(
        http: DioPutHttp(dio),
        outboxDao: db.outboxDao,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        sendMessagePath: '/send',
        socketId: () async => null,
        onEditAnswered: MessageEditor.answeredBy(() => repo),
      );
      repo = ChatRepository(
        roomsDao: db.roomsDao,
        messagesDao: db.messagesDao,
        outboxDao: db.outboxDao,
        mediaUploadsDao: db.mediaUploadsDao,
        syncEngine: engine,
        currentUserId: () => _me,
        onEnqueued: () => unawaited(worker.drainOnce()),
      );
      client = RealtimeClient(messagesDao: db.messagesDao, roomsDao: db.roomsDao, syncStateDao: db.syncStateDao, syncEngine: engine);
      MyDataModel.fromJson(const {'id': _me});
      bloc = FetchMessagesBloc(_NoClose(), repo, client);
      di.registerSingleton<DioFactory>(dio);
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
      await say(1, by: _me, body: 'my old words', ageMinutes: 30 * 60);
      await say(2, by: _peer, body: 'peer words', ageMinutes: 5);
      await say(3, by: _me, body: 'my words', ageMinutes: 2);
    });
    addTearDown(() async {
      // What a clock of the page started (the read receipt that waits five seconds) is finished in the fake time first: the database cannot close under it.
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
        // the database is in memory: a close that waits for an operation the fake clock still holds would hold the whole file, so it is not waited for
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
        home: const MessagesPage(
          params: MessagesParameter(name: 'Sara', image: '', userId: '$_peer', conversationId: _serverRoom, hasColorName: false),
        ),
      ),
    ));
    await pumpUntil(tester, () => find.text('my words').evaluate().isNotEmpty);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pressAndHold(WidgetTester tester, String text) async {
    await tester.longPress(find.text(text));
    await settle(tester);
  }

  Future<void> closeBar(WidgetTester tester) async {
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
  }

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  }

  const editLabel = ChatStrings.editAction;

  testWidgets('a long press on my recent text message offers Edit message; the other person\'s and an old one of mine do not', (tester) async {
    await build(tester);

    await pressAndHold(tester, 'my words');
    expect(find.text(editLabel), findsOneWidget);
    await closeBar(tester);

    await pressAndHold(tester, 'peer words');
    expect(find.text(editLabel), findsNothing, reason: 'not somebody else\'s message');
    expect(find.text(ChatStrings.replyAction), findsOneWidget, reason: 'the bar itself came up');
    await closeBar(tester);

    await pressAndHold(tester, 'my old words');
    expect(find.text(editLabel), findsNothing, reason: 'older than the longest window the panel allows');
    await teardown(tester);
  });

  testWidgets('the sheet takes the new words and closes; the bubble shows them with Edited before the server answers, and keeps them after', (tester) async {
    await build(tester);
    dio.hold = Completer<void>();
    dio.answer = (sent) => {
          'id': 2003,
          'message': sent['message'],
          'edited_at': DateTime.now().toUtc().toIso8601String(),
          'link_preview': null,
        };

    await pressAndHold(tester, 'my words');
    await tester.tap(find.text(editLabel));
    await settle(tester);
    expect(find.byKey(const ValueKey('message_edit_field')), findsOneWidget);
    expect(tester.widget<TextField>(find.descendant(of: find.byKey(const ValueKey('message_edit_field')), matching: find.byType(TextField))).controller!.text, 'my words', reason: 'the sheet opens with the words of the message');
    expect(find.text('my words'), findsWidgets);

    await tester.enterText(find.byKey(const ValueKey('message_edit_field')), '  new words  ');
    await tester.tap(find.byKey(const ValueKey('message_edit_save')));
    await pumpUntil(tester, () => find.byKey(const ValueKey('message_edit_field')).evaluate().isEmpty);
    await settle(tester);

    expect(dio.puts, hasLength(1), reason: 'the route was asked, and has not answered yet');
    expect(find.byKey(const ValueKey('message_edit_field')), findsNothing, reason: 'the sheet closed at once');
    expect(find.text('new words'), findsOneWidget, reason: 'the row already shows the change');
    expect(find.text('my words'), findsNothing);
    expect(find.textContaining('${ChatStrings.editedLabel} · '), findsOneWidget);

    dio.hold!.complete();
    await settle(tester);

    expect(dio.puts.single.path, endsWith('/Chat-Message/2003'));
    expect(dio.puts.single.data, {'message_id': 2003, 'message': 'new words'});
    expect(find.text('new words'), findsOneWidget);
    expect(find.text('my words'), findsNothing);
    expect(find.textContaining('${ChatStrings.editedLabel} · '), findsOneWidget, reason: 'only the edited one says Edited');
    final row = (await tester.runAsync(() => db.messagesDao.findByServerMessageId(2003)))!;
    expect([row.body, row.editedAt != null], ['new words', true]);
    expect(di<ToggleAppBarBloc>().state.isToggle, isFalse, reason: 'the selection closed');
    await teardown(tester);
  });

  testWidgets('a refusal of the server puts the old words back on the row and tells the reason in a toast; the sheet had closed at once', (tester) async {
    await build(tester);
    dio.hold = Completer<void>();
    dio.refuse = DioException(
      requestOptions: RequestOptions(path: '/Chat-Message/2003'),
      type: DioExceptionType.badResponse,
      response: Response<dynamic>(
        requestOptions: RequestOptions(path: '/Chat-Message/2003'),
        statusCode: 422,
        data: {'status': 422, 'message': 'The time to edit this message has passed'},
      ),
    );

    await pressAndHold(tester, 'my words');
    await tester.tap(find.text(editLabel));
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('message_edit_field')), 'late words');
    await tester.tap(find.byKey(const ValueKey('message_edit_save')));
    await pumpUntil(tester, () => find.byKey(const ValueKey('message_edit_field')).evaluate().isEmpty);
    await settle(tester);

    expect(find.byKey(const ValueKey('message_edit_field')), findsNothing, reason: 'the sheet closed at once, with no toast of its own');
    expect(find.text('late words'), findsOneWidget, reason: 'until the server answers the row shows the change');
    expect(find.text('The time to edit this message has passed'), findsNothing);

    dio.hold!.complete();
    await pumpUntil(tester, () => find.text('The time to edit this message has passed').evaluate().isNotEmpty);

    expect(find.text('The time to edit this message has passed'), findsOneWidget, reason: 'the refusal is told as the server said it');
    expect(find.text('my words'), findsOneWidget, reason: 'the old words are back on the row');
    expect(find.textContaining('${ChatStrings.editedLabel} · '), findsNothing, reason: 'and so is the missing Edited');
    await settle(tester);
    final row = (await tester.runAsync(() => db.messagesDao.findByServerMessageId(2003)))!;
    expect([row.body, row.editedAt], ['my words', null]);
    final field = find.byKey(const ValueKey('message_edit_field'));
    expect(field, findsOneWidget, reason: 'the sheet is open again, so the words that were typed are not lost');
    expect(tester.widget<TextField>(find.descendant(of: field, matching: find.byType(TextField))).controller!.text, 'late words');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the Edit option is not offered while the first edit is on its way, and is offered after the answer', (tester) async {
    await build(tester);
    dio.hold = Completer<void>();
    dio.answer = (sent) => {'id': 2003, 'message': sent['message'], 'edited_at': DateTime.now().toUtc().toIso8601String(), 'link_preview': null};

    await pressAndHold(tester, 'my words');
    await tester.tap(find.text(editLabel));
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('message_edit_field')), 'new words');
    await tester.tap(find.byKey(const ValueKey('message_edit_save')));
    await pumpUntil(tester, () => find.byKey(const ValueKey('message_edit_field')).evaluate().isEmpty);
    await settle(tester);

    expect(MessageEditor.isSaving(2003), isTrue);
    await pressAndHold(tester, 'new words');
    expect(find.text(ChatStrings.replyAction), findsOneWidget, reason: 'the bar itself came up');
    expect(find.text(editLabel), findsNothing, reason: 'a second edit of the message is not offered while the first is on its way');
    await closeBar(tester);

    dio.hold!.complete();
    await settle(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(MessageEditor.isSaving(2003), isFalse);
    di<ToggleAppBarBloc>().add(const ToggleAppBarEvent(isToggle: false));
    await settle(tester);
    await pressAndHold(tester, 'new words');
    expect(find.text(editLabel), findsOneWidget, reason: 'offered again once the server has answered');
    await teardown(tester);
  });

  testWidgets('the other person\'s edit arrives live: the open bubble shows the new words and Edited at once', (tester) async {
    await build(tester);
    expect(find.text('peer words'), findsOneWidget);
    expect(find.textContaining('${ChatStrings.editedLabel} · '), findsNothing);

    client.debugRouteOutsideRoomPublication(utf8.encode(jsonEncode({
      'event': 'message-edited',
      'payload': {'message_id': 2002, 'server_room_id': _serverRoom, 'message': 'peer words changed', 'edited_at': '2026-11-04T10:00:00Z'},
    })));
    await pumpUntil(tester, () => find.text('peer words changed').evaluate().isNotEmpty);

    expect(find.text('peer words changed'), findsOneWidget);
    expect(find.text('peer words'), findsNothing);
    expect(find.textContaining('${ChatStrings.editedLabel} · '), findsOneWidget);
    await teardown(tester);
  });
}
