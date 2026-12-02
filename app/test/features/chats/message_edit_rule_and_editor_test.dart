// Editing a message of the private chat, below the screen: who is offered "Edit" (the rule the channel shares), what the editor sends and
// keeps when the server takes or refuses the change, and the other side of the same edit: the live event and the sync of a phone that
// was away, on a one-to-one room, with the tie of two edits in the same second.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/features/channels/presentation/channel_chat/view/widgets/channel_post_edit_sheet.dart' show ChannelPostEdit;
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/chats/chats_end_points.dart';
import 'package:general/src/features/chats/common/message_edit.dart';
import 'package:general/src/features/chats/common/share_wire.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/message_editor.dart';
import 'package:general/src/features/chats/data/engine/outbox_worker.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/domain/entities/messages_entity.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart' show MessageTimeLabel;
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

import 'support/dio_put_http.dart';
import 'support/fake_realtime_http.dart';

class _Dio extends Fake implements DioFactory {
  final puts = <({String path, dynamic data})>[];
  Object? refuse;
  Map<String, dynamic>? answer;

  /// While set, the server has not answered: the call waits for it.
  Completer<void>? hold;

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
    return Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {'data': answer});
  }
}

Message _row({
  MessageContentType type = MessageContentType.text,
  MessageKind kind = MessageKind.user,
  String body = 'first words',
  MessageState state = MessageState.sent,
  MessageDeleteState deleteState = MessageDeleteState.none,
  int? sentAt,
}) =>
    Message(
      localId: 1,
      clientKey: 'k1',
      serverMessageId: 5,
      roomId: 1,
      serverSeq: 3,
      senderId: 9,
      kind: kind,
      type: type,
      body: body,
      createdAtClient: sentAt ?? DateTime.now().millisecondsSinceEpoch,
      serverCreatedAt: sentAt ?? DateTime.now().millisecondsSinceEpoch,
      state: state,
      deleteState: deleteState,
      forwarded: false,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('message_edit_hive_').path);
  });

  group('who is offered Edit in the private chat', () {
    String ago(Duration d) => DateTime.now().subtract(d).toUtc().toIso8601String();

    test('my own text message, a few minutes old', () {
      expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: 'hello', sentAtIso: ago(const Duration(minutes: 3))), isTrue);
    });

    test('not somebody else\'s, not a photo, a voice note or a video, not a shared card, not an empty one', () {
      final recent = ago(const Duration(minutes: 3));
      expect(MessageEditRule.allowedOnScreen(isMine: false, type: 'text', body: 'hello', sentAtIso: recent), isFalse);
      for (final wire in ['img', 'voice', 'video', 'unsupported']) {
        expect(MessageEditRule.allowedOnScreen(isMine: true, type: wire, body: 'hello', sentAtIso: recent), isFalse, reason: wire);
      }
      expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: '   ', sentAtIso: recent), isFalse);
      expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: null, sentAtIso: recent), isFalse);
    });

    test('not a shared card (a room or a reel shared into the chat, which the server refuses as text too)', () {
      ShareWire.register(ShareKind(prefix: 'share_card:', kind: 'Card', label: () => 'Card'));
      addTearDown(ShareWire.clearKinds);
      const card = 'share_card:SECRETKEY:A room:12:Card';

      expect(ShareWire.parse(card), isNotNull, reason: 'the fixture is a real card of the wire');
      expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: card, sentAtIso: ago(const Duration(minutes: 3))), isFalse);
      expect(MessageEditRule.allowed(_row(body: card), isMe: true), isFalse);
    });

    test('a body that begins as a card is a card even when its shape is broken: the server judges by the beginning, so Edit is not offered either', () {
      ShareWire.register(ShareKind(prefix: 'share_card:', kind: 'Card', label: () => 'Card'));
      addTearDown(ShareWire.clearKinds);
      final recent = ago(const Duration(minutes: 3));

      // The same bodies the server's ChatMessageEditTest refuses with 422 (`share_card:A room:12:Card` is its fixture).
      for (final broken in ['share_card:A room:12:Card', 'share_card:', 'share_card:SECRETKEY:A room:twelve:Card', 'share_card:SECRETKEY:A room:12:Reel']) {
        expect(ShareWire.parse(broken), isNull, reason: 'the fixture is not a whole card of the wire: $broken');
        expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: broken, sentAtIso: recent), isFalse, reason: broken);
        expect(MessageEditRule.allowed(_row(body: broken), isMe: true), isFalse, reason: broken);
      }

      // Words that only mention it further in are words, on both sides.
      const mention = 'look at share_card:SECRETKEY:A room:12:Card';
      expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: mention, sentAtIso: recent), isTrue);
      expect(MessageEditRule.allowed(_row(body: mention), isMe: true), isTrue);
    });

    test('the minutes the server sends for the kind of room are the window: inside it Edit is offered, after it not, 0 turns it off; until it is known a day stands', () {
      addTearDown(EditWindows.resetForTest);
      final tenMinutes = ago(const Duration(minutes: 10));
      final twentyMinutes = ago(const Duration(minutes: 20));
      bool offered(String at, {RoomType kind = RoomType.dm}) => MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: 'hello', sentAtIso: at, kind: kind);

      expect([offered(tenMinutes), offered(twentyMinutes)], [true, true], reason: 'nothing learnt yet: the day of the panel stands');

      EditWindows.learn(RoomType.dm, 15);
      expect([offered(tenMinutes), offered(twentyMinutes)], [true, false]);
      expect(MessageEditRule.allowed(_row(sentAt: DateTime.now().subtract(const Duration(minutes: 20)).millisecondsSinceEpoch), isMe: true), isFalse);
      expect(MessageEditRule.allowed(_row(sentAt: DateTime.now().subtract(const Duration(minutes: 10)).millisecondsSinceEpoch), isMe: true), isTrue);
      expect(offered(twentyMinutes, kind: RoomType.channel), isTrue, reason: 'each kind of room has its own number');

      EditWindows.learn(RoomType.channel, 5);
      expect(offered(tenMinutes, kind: RoomType.channel), isFalse);
      EditWindows.learn(RoomType.dm, 0);
      expect(offered(ago(const Duration(seconds: 5))), isFalse, reason: '0 minutes: editing is off');
      EditWindows.learn(RoomType.dm, 'garbage');
      EditWindows.learn(RoomType.dm, -3);
      expect(offered(ago(const Duration(seconds: 5))), isFalse, reason: 'a number that is not a number of minutes changes nothing');
    });

    test('not one older than the longest window the panel allows (a day), not one with no time', () {
      expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: 'hello', sentAtIso: ago(const Duration(hours: 23))), isTrue);
      expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: 'hello', sentAtIso: ago(const Duration(hours: 25))), isFalse);
      expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: 'hello', sentAtIso: null), isFalse);
      expect(MessageEditRule.allowedOnScreen(isMine: true, type: 'text', body: 'hello', sentAtIso: 'garbage'), isFalse);
    });

    test('the row of the database follows the same rule', () {
      expect(MessageEditRule.allowed(_row(), isMe: true), isTrue);
      expect(MessageEditRule.allowed(_row(), isMe: false), isFalse);
      expect(MessageEditRule.allowed(_row(type: MessageContentType.image), isMe: true), isFalse);
      expect(MessageEditRule.allowed(_row(kind: MessageKind.system), isMe: true), isFalse);
      expect(MessageEditRule.allowed(_row(state: MessageState.pending), isMe: true), isFalse);
      expect(MessageEditRule.allowed(_row(state: MessageState.failed), isMe: true), isFalse);
      expect(MessageEditRule.allowed(_row(deleteState: MessageDeleteState.deletedForMe), isMe: true), isFalse);
      expect(MessageEditRule.allowed(_row(sentAt: DateTime.now().subtract(const Duration(hours: 25)).millisecondsSinceEpoch), isMe: true), isFalse);
    });
  });

  group('the time of the bubble', () {
    const sent = '2026-11-04T10:30:00Z';

    test('an edited message leads its time with Edited, one never edited does not, a removed one never does', () {
      final plain = MessageTimeLabel.of(const MessagesEntity(createdAt: sent));
      final edited = MessageTimeLabel.of(const MessagesEntity(createdAt: sent, edited: true));

      expect(edited, '${ChatStrings.editedLabel} · $plain');
      expect(plain, isNot(contains(ChatStrings.editedLabel)));
      expect(MessageTimeLabel.of(const MessagesEntity(createdAt: sent, edited: true), deleted: true), plain);
    });
  });

  group('the editor and the other side', () {
    late AppDatabase db;
    late _Dio dio;
    var now = 1800000000000;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      dio = _Dio();
      now = 1800000000000;
      MessageEditor.resetForTest();
    });

    tearDown(() => db.close());

    Future<int> seedRoom({int? editedAt}) async {
      final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const drift.Value(70), peerUserId: const drift.Value(11)));
      final first = await db.messagesDao.upsertFromServer(MessagesCompanion.insert(
        clientKey: 'k1',
        roomId: room,
        kind: MessageKind.user,
        type: MessageContentType.text,
        createdAtClient: 1,
        state: MessageState.delivered,
        senderId: const drift.Value(100),
        serverMessageId: const drift.Value(700),
        serverSeq: const drift.Value(1),
        body: const drift.Value('old words'),
        editedAt: drift.Value(editedAt),
      ));
      await db.roomsDao.applyIncomingMessageMeta(roomLocalId: room, lastMessageLocalId: first, serverSeq: 1, serverCreatedAt: 1, unreadDelta: 0);
      return room;
    }

    late OutboxWorker worker;

    /// The repository the app has, with the outbox worker behind it: an edit is queued and the worker asks the fake server.
    ChatRepository repo({_Dio? server, int? workerClock}) {
      late ChatRepository repository;
      worker = OutboxWorker(
        http: DioPutHttp(server ?? dio),
        outboxDao: db.outboxDao,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        sendMessagePath: '/send',
        clock: () => workerClock ?? now,
        socketId: () async => null,
        onEditAnswered: MessageEditor.answeredBy(() => repository),
      );
      repository = ChatRepository(
        roomsDao: db.roomsDao,
        messagesDao: db.messagesDao,
        outboxDao: db.outboxDao,
        mediaUploadsDao: db.mediaUploadsDao,
        syncEngine: SyncEngine(
          http: FakeRealtimeHttp(),
          messagesDao: db.messagesDao,
          roomsDao: db.roomsDao,
          syncStateDao: db.syncStateDao,
          sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
          roomsListUrl: '/sync/rooms',
        ),
        currentUserId: () => 100,
        clock: () => now,
        onEnqueued: () => unawaited(worker.drainOnce()),
      );
      return repository;
    }

    /// Starts the edit: returns when the words show on the row (the server has not been heard yet).
    Future<EditInFlight?> start(String text) => MessageEditor.save(serverMessageId: 700, text: text, repository: repo());

    /// Starts the edit and waits for the server's verdict: null when it took the change, otherwise the reason.
    Future<String?> save(String text) async => await (await start(text))?.verdict;

    test('the route is the one the server keeps for every app: PUT Chat-Message/{id} with the id and the words', () async {
      await seedRoom();
      dio.answer = {'id': 700, 'message': 'new words', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null};

      await save('new words');

      expect(dio.puts.single.path, ChatsEndPoints.editMessage(700));
      expect(dio.puts.single.path, endsWith('/Chat-Message/700'));
      expect(dio.puts.single.data, {'message_id': 700, 'message': 'new words'});
    });

    test('when the server takes it the row holds its words and time, the room list shows them, and the answer is null', () async {
      final room = await seedRoom();
      dio.answer = {'id': 700, 'message': 'new words', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null};

      expect(await save('new words'), isNull);

      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['new words', DateTime.utc(2026, 11, 4, 10).millisecondsSinceEpoch]);
      expect((await db.roomsDao.findByLocalId(room))!.lastPreviewText, 'new words');
    });

    test('the words the server answers with are the ones kept (it may have cleaned them)', () async {
      await seedRoom();
      dio.answer = {'id': 700, 'message': 'cleaned words', 'edited_at': '2026-11-04T10:00:00Z'};

      await save('  new words  ');

      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'cleaned words');
    });

    test('the card of the answer replaces the old one, and an answer without the key leaves it', () async {
      await seedRoom();
      await db.messagesDao.setLinkPreviewByServerId(700, jsonEncode({'url': 'https://example.com/a', 'title': 'Old page', 'domain': 'example.com'}));

      dio.answer = {'id': 700, 'message': 'no link now', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null};
      await save('no link now');
      expect((await db.messagesDao.findByServerMessageId(700))!.linkPreviewJson, isNull, reason: 'the new words have no link, so the card goes');

      await db.messagesDao.setLinkPreviewByServerId(700, jsonEncode({'url': 'https://example.com/a', 'title': 'Old page', 'domain': 'example.com'}));
      dio.answer = {'id': 700, 'message': 'again https://example.com/a', 'edited_at': '2026-11-04T10:00:05Z'};
      await save('again https://example.com/a');
      expect(jsonDecode((await db.messagesDao.findByServerMessageId(700))!.linkPreviewJson!)['title'], 'Old page', reason: 'an old server says nothing about the card, so the phone keeps the one the same link had');
    });

    test('a refusal comes back as the server\'s own sentence and the row stays as it was', () async {
      final room = await seedRoom();
      dio.refuse = DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(requestOptions: RequestOptions(path: '/x'), statusCode: 422, data: {'status': 422, 'message': 'The time to edit this message has passed'}),
      );

      expect(await save('late words'), 'The time to edit this message has passed');

      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['old words', null]);
      expect((await db.roomsDao.findByLocalId(room))!.lastPreviewText, 'old words');
    });

    test('a phone with no connection keeps the edit in the outbox: the row keeps the new words, and a phone opened again asks the server and confirms', () async {
      final room = await seedRoom();
      dio.refuse = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);

      final flight = (await start('words'))!;
      for (var i = 0; i < 20 && dio.puts.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(dio.puts, hasLength(1), reason: 'the route was asked and the line was down');
      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'words', reason: 'a lost line is not a refusal: the row stays as written');
      final queued = await db.outboxDao.dueOps(nowMs: now + 3600000, limit: 10);
      expect(queued.map((op) => op.opType), [OutboxOpType.edit], reason: 'the edit waits in the outbox, not in the memory of this run');
      expect(jsonDecode(queued.single.payloadJson)['message'], 'words');
      expect(jsonDecode(queued.single.payloadJson)['message_id'], 700);

      // The app is closed and opened again: another run of the code, the same database, the line is back.
      final reopened = _Dio()..answer = {'id': 700, 'message': 'words', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null};
      repo(server: reopened, workerClock: now + 3600000);
      await worker.drainOnce();

      expect(reopened.puts.single.path, ChatsEndPoints.editMessage(700));
      expect(reopened.puts.single.data, {'message_id': 700, 'message': 'words'});
      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['words', DateTime.utc(2026, 11, 4, 10).millisecondsSinceEpoch], reason: 'the server answer confirms the row after the restart');
      expect((await db.roomsDao.findByLocalId(room))!.lastPreviewText, 'words');
      expect(await db.outboxDao.hasAnyOps(), isFalse);
      expect(await flight.verdict, isNull, reason: 'whoever waited for the first run is told the server took it');
    });

    test('a refusal after a restart puts the old words back too', () async {
      await seedRoom();
      dio.refuse = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);
      await start('late words');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'late words');

      final reopened = _Dio()
        ..refuse = DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(requestOptions: RequestOptions(path: '/x'), statusCode: 422, data: {'status': 422, 'message': 'The time to edit this message has passed'}),
        );
      repo(server: reopened, workerClock: now + 3600000);
      await worker.drainOnce();

      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['old words', null]);
      expect(await db.outboxDao.hasAnyOps(), isFalse);
    });

    test('a message that was edited before comes back with its old words AND its old "Edited" time when the server refuses the next edit after a restart', () async {
      await seedRoom(editedAt: 1700000000000);
      dio.refuse = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);
      await start('second words');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'second words');

      final reopened = _Dio()
        ..refuse = DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(requestOptions: RequestOptions(path: '/x'), statusCode: 422, data: {'status': 422, 'message': 'The time to edit this message has passed'}),
        );
      repo(server: reopened, workerClock: now + 3600000);
      await worker.drainOnce();

      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['old words', 1700000000000], reason: 'a message edited before stays marked Edited');
    });

    test('two edits across a restart: the one that waits in the outbox keeps the message from a second edit, and the refusal puts back the words the server holds', () async {
      await seedRoom();
      dio.refuse = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);
      await start('first edit');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(await db.outboxDao.hasAnyOps(), isTrue, reason: 'the first edit waits');

      // The app is closed: nothing of the memory is left. The start of the app reads what waits in the outbox before the outbox sends.
      MessageEditor.resetForTest();
      expect(MessageEditor.isSaving(700), isFalse);
      await MessageEditor.restoreFrom(db.outboxDao);
      expect(MessageEditor.isSaving(700), isTrue, reason: 'the menu knows an edit of this message still waits');

      final online = _Dio()
        ..refuse = DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(requestOptions: RequestOptions(path: '/x'), statusCode: 422, data: {'status': 422, 'message': 'The time to edit this message has passed'}),
        );
      final second = repo(server: online, workerClock: now + 3600000);
      expect(await MessageEditor.save(serverMessageId: 700, text: 'second edit', repository: second), isNull, reason: 'a second edit is not started while the first waits');
      for (var i = 0; i < 40 && await db.outboxDao.hasAnyOps(); i++) {
        await worker.drainOnce();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      expect(online.puts.map((p) => (p.data as Map)['message']), ['first edit'], reason: 'only the first went to the server');
      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['old words', null]);
      expect(MessageEditor.isSaving(700), isFalse, reason: 'the answer frees the message');
    });

    test('a waiting edit of ANOTHER kind does not close the message: only edits are read back', () async {
      await seedRoom();
      await db.outboxDao.enqueue(OutboxCompanion(
        opType: const drift.Value(OutboxOpType.delete),
        clientKey: const drift.Value('d1'),
        roomId: const drift.Value(1),
        payloadJson: drift.Value(jsonEncode({'__shown': {'id': 700}})),
        createdAt: const drift.Value(1),
      ));

      await MessageEditor.restoreFrom(db.outboxDao);

      expect(MessageEditor.isSaving(700), isFalse);
    });

    test('a word on the forbidden list is not judged in a chat edit (owner 11-21): the edit starts and is saved', () async {
      await seedRoom();
      Places.register('word_filter.check', PlaceEntry(id: 'word_filter', data: {'allows': (String text) => !text.toLowerCase().contains('damn')}));
      addTearDown(() => Places.clearPlace('word_filter.check'));
      dio.answer = {'id': 700, 'message': 'what a Damn day', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null};

      final flight = await start('what a Damn day');

      expect(flight, isNotNull);
      expect(await flight!.verdict, isNull);
      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'what a Damn day');
    });

    test('a message the phone does not hold is not edited and nothing is sent', () async {
      dio.answer = {'id': 700, 'message': 'new words', 'edited_at': '2026-11-04T10:00:00Z'};

      expect(await save('new words'), isNull);
      expect(await db.messagesDao.findByServerMessageId(700), isNull);
      expect(dio.puts, isEmpty);
    });

    test('the row shows the new words, the time and the room list before the server has answered, and its answer then replaces the time', () async {
      final room = await seedRoom();
      dio.hold = Completer<void>();
      dio.answer = {'id': 700, 'message': 'new words', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null};

      final flight = (await start('new words'))!;

      var row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['new words', now], reason: 'the words and the time of this phone are on the row while the server is silent');
      expect((await db.roomsDao.findByLocalId(room))!.lastPreviewText, 'new words');
      expect(dio.puts, hasLength(1));
      expect(MessageEditor.isSaving(700), isTrue);

      dio.hold!.complete();
      expect(await flight.verdict, isNull);

      row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['new words', DateTime.utc(2026, 11, 4, 10).millisecondsSinceEpoch], reason: 'the server time replaces the guess even when this phone is ahead');
      expect(MessageEditor.isSaving(700), isFalse);
    });

    test('a refusal puts the words, the time, the card and the room list back, and says why', () async {
      final room = await seedRoom();
      await db.messagesDao.setLinkPreviewByServerId(700, jsonEncode({'url': 'https://example.com/a', 'title': 'Old page', 'domain': 'example.com'}));
      dio.hold = Completer<void>();
      dio.refuse = DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(requestOptions: RequestOptions(path: '/x'), statusCode: 422, data: {'status': 422, 'message': 'The time to edit this message has passed'}),
      );

      final flight = (await start('late words'))!;
      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'late words');
      expect(MessageEditor.isSaving(700), isTrue);
      dio.hold!.complete();

      expect(await flight.verdict, 'The time to edit this message has passed');
      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['old words', null]);
      expect(jsonDecode(row.linkPreviewJson!)['title'], 'Old page');
      expect((await db.roomsDao.findByLocalId(room))!.lastPreviewText, 'old words');
      expect(MessageEditor.isSaving(700), isFalse);
    });

    test('an edit that came from the writer\'s other phone meanwhile is not wiped by a refusal', () async {
      await seedRoom();
      dio.hold = Completer<void>();
      dio.refuse = DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(requestOptions: RequestOptions(path: '/x'), statusCode: 422, data: {'status': 422, 'message': 'The time to edit this message has passed'}),
      );
      final flight = (await start('my words'))!;

      await db.messagesDao.applyEditByServerId(700, 'words from the other phone', now + 5000);
      dio.hold!.complete();

      expect(await flight.verdict, isNotNull);
      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'words from the other phone');
    });

    test('an edit that came from the writer\'s other phone meanwhile is not wiped by the answer either', () async {
      await seedRoom();
      dio.hold = Completer<void>();
      dio.answer = {'id': 700, 'message': 'my words', 'edited_at': '2026-11-04T10:00:00Z'};
      final flight = (await start('my words'))!;

      await db.messagesDao.applyEditByServerId(700, 'words from the other phone', now + 5000);
      dio.hold!.complete();

      expect(await flight.verdict, isNull);
      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'words from the other phone');
    });

    test('the card stays while the new words keep the same first link and goes at once under another one', () async {
      await seedRoom();
      await db.messagesDao.setLinkPreviewByServerId(700, jsonEncode({'url': 'https://example.com/a', 'title': 'Old page', 'domain': 'example.com'}));
      dio.hold = Completer<void>();
      dio.answer = {'id': 700, 'message': 'read https://example.com/a again', 'edited_at': '2026-11-04T10:00:00Z'};

      final same = (await start('read https://example.com/a again'))!;
      expect((await db.messagesDao.findByServerMessageId(700))!.linkPreviewJson, isNotNull, reason: 'the same address keeps its card while the server is silent');
      dio.hold!.complete();
      await same.verdict;

      dio.hold = Completer<void>();
      dio.answer = {'id': 700, 'message': 'now https://example.com/b', 'edited_at': '2026-11-04T10:00:05Z', 'link_preview': null};
      final other = (await start('now https://example.com/b'))!;
      expect((await db.messagesDao.findByServerMessageId(700))!.linkPreviewJson, isNull, reason: 'an old card never stays under another address');
      dio.hold!.complete();
      await other.verdict;
    });

    test('while an edit of a post is on its way the post menu does not offer Edit post again, and offers it once the server has answered', () async {
      await seedRoom();
      dio.hold = Completer<void>();
      dio.answer = {'id': 700, 'message': 'one', 'edited_at': '2026-11-04T10:00:00Z'};
      bool offered() => ChannelPostEdit.offered(_row(), serverMessageId: 700, hasAction: true, isMe: true, canPost: true);

      expect(offered(), isTrue);
      expect(ChannelPostEdit.offered(_row(), serverMessageId: null, hasAction: true, isMe: true, canPost: true), isFalse, reason: 'a post with no number of the server');
      expect(ChannelPostEdit.offered(_row(), serverMessageId: 700, hasAction: false, isMe: true, canPost: true), isFalse, reason: 'the screen gave no action');
      final flight = (await start('one'))!;
      expect(offered(), isFalse);

      dio.hold!.complete();
      await flight.verdict;
      expect(offered(), isTrue);
    });

    test('a second edit of a message whose first one is still on its way is not started', () async {
      await seedRoom();
      dio.hold = Completer<void>();
      dio.answer = {'id': 700, 'message': 'one', 'edited_at': '2026-11-04T10:00:00Z'};

      final first = (await start('one'))!;
      expect(await start('two'), isNull);
      dio.hold!.complete();
      await first.verdict;

      expect(dio.puts, hasLength(1));
      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'one');
    });

    test('a signal that comes while the room is being read is not lost: the room is read again when the first read ends', () async {
      final room = await seedRoom();
      final http = FakeRealtimeHttp();
      final gate = Completer<void>();
      var calls = 0;
      http.onGet = (path) async {
        calls++;
        final first = calls == 1;
        if (first) await gate.future;
        return Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {
          'data': [],
          'edits': first ? [] : [{'id': 700, 'message': 'edit that came during the read', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null}],
          'paginates': {'server_time': 1800000000},
        });
      };
      final engine = SyncEngine(
        http: http,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
        roomsListUrl: '/sync/rooms',
      );

      final reading = engine.syncRoomFrom(roomLocalId: room, serverRoomId: 70, sinceSeq: 1);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await engine.catchUp(roomLocalId: room, serverRoomId: 70), 0, reason: 'asked while the first read is in hand, it answers at once');
      gate.complete();
      await reading;

      expect(calls, 2, reason: 'the room was read once more after the first read ended');
      expect((await db.messagesDao.findByServerMessageId(700))!.body, 'edit that came during the read');
      expect((await db.roomsDao.findByLocalId(room))!.lastPreviewText, 'edit that came during the read');
    });

    test('an answer with no time uses the clock of the phone', () async {
      await seedRoom();
      dio.answer = {'id': 700, 'message': 'new words'};

      await save('new words');

      expect((await db.messagesDao.findByServerMessageId(700))!.editedAt, now);
    });

    test('the live message-edited event of the other person changes the words, the time and the room list of a one-to-one room', () async {
      final room = await seedRoom();
      final engine = SyncEngine(
        http: FakeRealtimeHttp(),
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
        roomsListUrl: '/sync/rooms',
      );
      final client = RealtimeClient(messagesDao: db.messagesDao, roomsDao: db.roomsDao, syncStateDao: db.syncStateDao, syncEngine: engine);
      addTearDown(client.dispose);

      client.debugRouteOutsideRoomPublication(utf8.encode(jsonEncode({
        'event': 'message-edited',
        'payload': {'message_id': 700, 'server_room_id': 70, 'message': 'live words', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null},
      })));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['live words', DateTime.utc(2026, 11, 4, 10).millisecondsSinceEpoch]);
      expect((await db.roomsDao.findByLocalId(room))!.lastPreviewText, 'live words');
    });

    test('the edit on the encrypted channel of the pair is read like any other: the words, the time and the room list', () async {
      final room = await seedRoom();
      final engine = SyncEngine(
        http: FakeRealtimeHttp(),
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
        roomsListUrl: '/sync/rooms',
      );
      final client = RealtimeClient(messagesDao: db.messagesDao, roomsDao: db.roomsDao, syncStateDao: db.syncStateDao, syncEngine: engine);
      addTearDown(client.dispose);

      client.debugRoute(const RealtimeEvent(
        channel: 'private-encrypted-chat.dm.11_100',
        event: 'message-edited',
        payload: {'message_id': 700, 'server_room_id': 70, 'message': 'words from the pair channel', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null},
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['words from the pair channel', DateTime.utc(2026, 11, 4, 10).millisecondsSinceEpoch]);
      expect((await db.roomsDao.findByLocalId(room))!.lastPreviewText, 'words from the pair channel');
    });

    test('the signal of an edit on my own channel carries no words and no seq: the phone catches the room up and reads the edit from the sync', () async {
      final room = await seedRoom();
      final http = FakeRealtimeHttp();
      http.onGet = (path) async => Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {
            'data': [],
            'edits': [
              {'id': 700, 'message': 'edited and told by a signal', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null},
            ],
            'paginates': {'server_time': 1800000000},
          });
      final engine = SyncEngine(
        http: http,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
        roomsListUrl: '/sync/rooms',
      );
      final client = RealtimeClient(messagesDao: db.messagesDao, roomsDao: db.roomsDao, syncStateDao: db.syncStateDao, syncEngine: engine);
      addTearDown(client.dispose);

      client.debugRouteOutsideRoomPublication(utf8.encode(jsonEncode({
        'event': 'chat-updated',
        'payload': {'chat_room_id': 70, 'server_seq': null, 'unread': 1},
      })));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(http.getCalls.single, '/rooms/70/messages?since_seq=1&edited_since=0', reason: 'the seq it holds is 1, and a signal that names none still asks');
      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['edited and told by a signal', DateTime.utc(2026, 11, 4, 10).millisecondsSinceEpoch]);
      expect((await db.roomsDao.findByLocalId(room))!.lastPreviewText, 'edited and told by a signal');
    });

    test('a phone that was away gets the edit in the sync of the room, and asks from the server time next', () async {
      final room = await seedRoom();
      final http = FakeRealtimeHttp();
      final engine = SyncEngine(
        http: http,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
        roomsListUrl: '/sync/rooms',
      );
      http.onGet = (path) async => Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {
            'data': [],
            'edits': [
              {'id': 700, 'message': 'edited while away', 'edited_at': '2026-11-04T10:00:00Z', 'link_preview': null},
            ],
            'paginates': {'server_time': 1800000000},
          });

      await engine.syncRoomFrom(roomLocalId: room, serverRoomId: 70, sinceSeq: 1);

      expect(http.getCalls.single, '/rooms/70/messages?since_seq=1&edited_since=0');
      final row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['edited while away', DateTime.utc(2026, 11, 4, 10).millisecondsSinceEpoch]);
      expect((await db.roomsDao.findByLocalId(room))!.editsSyncedAt, 1800000000);

      await engine.syncRoomFrom(roomLocalId: room, serverRoomId: 70, sinceSeq: 1);
      expect(http.getCalls.last, '/rooms/70/messages?since_seq=1&edited_since=1800000000');
    });

    test('two edits of the same second: the one that arrives last stays, an older second never replaces a newer one', () async {
      await seedRoom();

      await db.messagesDao.applyEditByServerId(700, 'first of the second', 5000);
      await db.messagesDao.applyEditByServerId(700, 'second of the second', 5000);
      var row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['second of the second', 5000], reason: 'a tie is taken: the later arrival is the later edit');

      await db.messagesDao.applyEditByServerId(700, 'an older edit', 4000);
      row = (await db.messagesDao.findByServerMessageId(700))!;
      expect([row.body, row.editedAt], ['second of the second', 5000]);
    });
  });
}
