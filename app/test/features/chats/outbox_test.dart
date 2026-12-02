import 'dart:math';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/engine/outbox_backoff.dart';
import 'package:general/src/features/chats/data/engine/outbox_worker.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'support/fake_realtime_http.dart';




void main_0() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;
  late int now;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
    now = 1000000;
  });

  tearDown(() async => db.close());

  OutboxWorker makeWorker() => OutboxWorker(
        http: http,
        outboxDao: db.outboxDao,
        messagesDao: db.messagesDao,
        mediaUploadsDao: db.mediaUploadsDao,
        sendMessagePath: '/Chat-Message',
        clock: () => now,
      );

  Future<void> seedRoom(int roomLocalId) async {
    await db.roomsDao.insertRoom(
      RoomsCompanion.insert(type: RoomType.dm, serverRoomId: Value(roomLocalId)),
    );
  }

  Future<void> enqueueSend({
    required String clientKey,
    required int roomId,
    String body = 'hi',
    int createdAt = 0,
    String? mediaRef,
    String payloadFile = '',
  }) async {
    await db.messagesDao.insertPending(MessagesCompanion.insert(
      clientKey: clientKey,
      roomId: roomId,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: createdAt,
      state: MessageState.pending,
      body: Value(body),
    ));
    await db.outboxDao.enqueue(OutboxCompanion.insert(
      opType: OutboxOpType.sendMsg,
      clientKey: clientKey,
      roomId: roomId,
      payloadJson: payloadFile.isEmpty
          ? '{"user_id":2,"message":"$body"}'
          : '{"user_id":2,"file":"$payloadFile"}',
      createdAt: createdAt,
      mediaLocalRef: Value(mediaRef),
    ));
  }

  Response<dynamic> okSend(int id, int seq) => Response<dynamic>(
        requestOptions: RequestOptions(path: '/Chat-Message'),
        statusCode: 200,
        data: {
          'data': {'id': id, 'server_seq': seq, 'created_at': 1700000000000}
        },
      );

  test('successful send marks message sent and removes the outbox op', () async {
    await seedRoom(1);
    await enqueueSend(clientKey: 'u1', roomId: 1);
    http.onPost = (_, __, ___) async => okSend(900, 5);

    final report = await makeWorker().drainOnce();

    expect(report.succeeded, 1);
    final msg = await db.messagesDao.findByClientKey('u1');
    expect(msg!.state, MessageState.sent);
    expect(msg.serverMessageId, 900);
    expect(msg.serverSeq, 5);
    expect(await db.outboxDao.findByClientKey('u1'), isNull);
  });

  test('Idempotency-Key header equals the client_key', () async {
    await seedRoom(1);
    await enqueueSend(clientKey: 'idem-1', roomId: 1);
    String? sentKey;
    http.onPost = (path, data, headers) async {
      sentKey = headers?['Idempotency-Key'] as String?;
      return okSend(1, 1);
    };

    await makeWorker().drainOnce();

    expect(sentKey, 'idem-1');
  });

  test('the send carries this device socket id so the server leaves it out of what it publishes', () async {
    await seedRoom(1);
    await enqueueSend(clientKey: 'sock-1', roomId: 1);
    Map<String, dynamic>? sent;
    http.onPost = (path, data, headers) async {
      sent = headers;
      return okSend(1, 1);
    };

    await OutboxWorker(
      http: http,
      outboxDao: db.outboxDao,
      messagesDao: db.messagesDao,
      mediaUploadsDao: db.mediaUploadsDao,
      sendMessagePath: '/Chat-Message',
      clock: () => now,
      socketId: () async => '123.456',
    ).drainOnce();

    expect(sent?['X-Socket-ID'], '123.456');
    expect(sent?['Idempotency-Key'], 'sock-1');
  });

  test('without a connection there is no socket id header', () async {
    await seedRoom(1);
    await enqueueSend(clientKey: 'sock-2', roomId: 1);
    Map<String, dynamic>? sent;
    http.onPost = (path, data, headers) async {
      sent = headers;
      return okSend(1, 1);
    };

    await OutboxWorker(
      http: http,
      outboxDao: db.outboxDao,
      messagesDao: db.messagesDao,
      mediaUploadsDao: db.mediaUploadsDao,
      sendMessagePath: '/Chat-Message',
      clock: () => now,
      socketId: () async => null,
    ).drainOnce();

    expect(sent!.containsKey('X-Socket-ID'), isFalse);
  });

  test('FIFO: a failing head op blocks later ops and is backed off', () async {
    await seedRoom(1);
    await enqueueSend(clientKey: 'a', roomId: 1, createdAt: 1);
    await enqueueSend(clientKey: 'b', roomId: 1, createdAt: 2);

    var calls = 0;
    http.onPost = (path, data, headers) async {
      calls++;
      throw DioException.connectionError(
        requestOptions: RequestOptions(path: path),
        reason: 'offline',
      );
    };

    final report = await makeWorker().drainRoom(1);

    expect(calls, 1);
    expect(report.failed, 1);
    expect(report.succeeded, 0);

    final headOp = await db.outboxDao.findByClientKey('a');
    expect(headOp!.attempts, 1);
    expect(headOp.nextRetryAt, isNotNull);
    expect(headOp.nextRetryAt! > now, isTrue);
    final msg = await db.messagesDao.findByClientKey('a');
    expect(msg!.state, MessageState.pending);
  });

  test('permanent 4xx drops the op and marks the message failed', () async {
    await seedRoom(1);
    await enqueueSend(clientKey: 'bad', roomId: 1);
    http.onPost = (path, data, headers) async {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 422,
        ),
      );
    };

    final report = await makeWorker().drainOnce();

    expect(report.skipped, 1);
    expect(await db.outboxDao.findByClientKey('bad'), isNull);
    final msg = await db.messagesDao.findByClientKey('bad');
    expect(msg!.state, MessageState.failed);
  });

  test('429 is retryable (not dropped) and gets backed off', () async {
    await seedRoom(1);
    await enqueueSend(clientKey: 'throttle', roomId: 1);
    http.onPost = (path, data, headers) async {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 429,
        ),
      );
    };

    final report = await makeWorker().drainOnce();

    expect(report.failed, 1);
    final op = await db.outboxDao.findByClientKey('throttle');
    expect(op, isNotNull);
    expect(op!.attempts, 1);
  });

  test('media op defers until upload is done, then sends with remote_url',
      () async {
    await seedRoom(1);
    await enqueueSend(
      clientKey: 'mediamsg',
      roomId: 1,
      mediaRef: 'mediamsg',
    );
    await db.mediaUploadsDao.upsert(MediaUploadsCompanion.insert(
      clientKey: 'mediamsg',
      localPath: '/tmp/x.jpg',
      uploadState: MediaUploadState.uploading,
    ));

    var posted = false;
    String? sentFile;
    http.onPost = (path, data, headers) async {
      posted = true;
      sentFile = (data as Map)['file'] as String?;
      return okSend(10, 1);
    };

    final first = await makeWorker().drainOnce();
    expect(posted, isFalse);
    expect(first.failed, 1);

    await db.mediaUploadsDao.markDone(
      clientKey: 'mediamsg',
      remoteUrl: 'https://cdn/x.jpg',
    );
    final op = await db.outboxDao.findByClientKey('mediamsg');
    now = (op!.nextRetryAt ?? now) + 1;

    final second = await makeWorker().drainOnce();
    expect(posted, isTrue);
    expect(sentFile, 'https://cdn/x.jpg');
    expect(second.succeeded, 1);
    expect(await db.outboxDao.findByClientKey('mediamsg'), isNull);
  });

  test('two rooms each drain independently in one pass', () async {
    await seedRoom(1);
    await seedRoom(2);
    await enqueueSend(clientKey: 'r1', roomId: 1);
    await enqueueSend(clientKey: 'r2', roomId: 2);
    var seq = 0;
    http.onPost = (_, __, ___) async => okSend(++seq, seq);

    final report = await makeWorker().drainOnce();

    expect(report.succeeded, 2);
    expect(await db.outboxDao.findByClientKey('r1'), isNull);
    expect(await db.outboxDao.findByClientKey('r2'), isNull);
  });

  group('a 422 on a send', () {
    DioException refusal(String path, String code) => DioException(
          requestOptions: RequestOptions(path: path),
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: path),
            statusCode: 422,
            data: {
              'success': false,
              'code': code,
              'message': 'server says: $code',
            },
          ),
        );

    OutboxWorker workerWith(List<String> toasts) => OutboxWorker(
          http: http,
          outboxDao: db.outboxDao,
          messagesDao: db.messagesDao,
          mediaUploadsDao: db.mediaUploadsDao,
          sendMessagePath: '/Chat-Message',
          clock: () => now,
          onRefused: toasts.add,
        );

    test('with the banned-word code: op dropped, message failed, the server message shown', () async {
      await seedRoom(1);
      await enqueueSend(clientKey: 'bw', roomId: 1);
      http.onPost = (path, _, __) async =>
          throw refusal(path, 'word_filter.banned_word');
      final toasts = <String>[];

      final report = await workerWith(toasts).drainOnce();

      expect(report.succeeded, 0);
      expect(await db.outboxDao.findByClientKey('bw'), isNull);
      expect((await db.messagesDao.findByClientKey('bw'))!.state,
          MessageState.failed);
      expect(toasts, ['server says: word_filter.banned_word']);
    });

    test('with another code and a sentence: same drop, the sentence is shown', () async {
      await seedRoom(1);
      await enqueueSend(clientKey: 'other', roomId: 1);
      http.onPost = (path, _, __) async =>
          throw refusal(path, 'common.validation');
      final toasts = <String>[];

      await workerWith(toasts).drainOnce();

      expect(await db.outboxDao.findByClientKey('other'), isNull);
      expect((await db.messagesDao.findByClientKey('other'))!.state,
          MessageState.failed);
      expect(toasts, ['server says: common.validation']);
    });

    test('with no sentence in the body: same drop, no toast', () async {
      await seedRoom(1);
      await enqueueSend(clientKey: 'quiet', roomId: 1);
      http.onPost = (path, _, __) async => throw DioException(
            requestOptions: RequestOptions(path: path),
            response: Response<dynamic>(
              requestOptions: RequestOptions(path: path),
              statusCode: 422,
              data: {'success': false, 'code': 'common.validation', 'message': ''},
            ),
          );
      final toasts = <String>[];

      await workerWith(toasts).drainOnce();

      expect(await db.outboxDao.findByClientKey('quiet'), isNull);
      expect((await db.messagesDao.findByClientKey('quiet'))!.state,
          MessageState.failed);
      expect(toasts, isEmpty);
    });
  });

  group('a permanent 4xx on a react, a delete or a read', () {
    DioException refused(String path, int status) => DioException(
          requestOptions: RequestOptions(path: path),
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: path),
            statusCode: status,
            data: {'success': false, 'code': 'common.refused', 'message': 'server says no'},
          ),
        );

    OutboxWorker workerWith(List<String> toasts) => OutboxWorker(
          http: http,
          outboxDao: db.outboxDao,
          messagesDao: db.messagesDao,
          mediaUploadsDao: db.mediaUploadsDao,
          sendMessagePath: '/Chat-Message',
          clock: () => now,
          onRefused: toasts.add,
        );

    Future<void> enqueueSimple(OutboxOpType type, String path) async {
      await db.outboxDao.enqueue(OutboxCompanion.insert(
        opType: type,
        clientKey: 'k-${type.name}',
        roomId: 1,
        payloadJson: '{"__path":"$path","message_id":5}',
        createdAt: 0,
      ));
    }

    test('a react the server refused tells the person with the server sentence, and is dropped', () async {
      await seedRoom(1);
      await enqueueSimple(OutboxOpType.react, '/Chat-Message-React');
      http.onPost = (path, _, __) async => throw refused(path, 404);
      final toasts = <String>[];

      await workerWith(toasts).drainOnce();

      expect(await db.outboxDao.findByClientKey('k-react'), isNull);
      expect(toasts, ['server says no']);
    });

    test('a read cursor the server refused is dropped without bothering the person', () async {
      await seedRoom(1);
      await enqueueSimple(OutboxOpType.markRead, '/Chat-room/1/read');
      http.onPost = (path, _, __) async => throw refused(path, 403);
      final toasts = <String>[];

      await workerWith(toasts).drainOnce();

      expect(await db.outboxDao.findByClientKey('k-markRead'), isNull);
      expect(toasts, isEmpty);
    });
  });

  group('a 429 on a send', () {
    DioException tooMany(String path, Map<String, Object?> body) => DioException(
          requestOptions: RequestOptions(path: path),
          response: Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 429, data: body),
        );

    OutboxWorker workerWith(List<String> toasts) => OutboxWorker(
          http: http,
          outboxDao: db.outboxDao,
          messagesDao: db.messagesDao,
          mediaUploadsDao: db.mediaUploadsDao,
          sendMessagePath: '/Chat-Message',
          clock: () => now,
          onRefused: toasts.add,
        );

    test('with friendship_required: friendship lifts it, waiting does not, so the op is dropped and the sentence shown', () async {
      await seedRoom(1);
      await enqueueSend(clientKey: 'cap', roomId: 1);
      http.onPost = (path, _, __) async =>
          throw tooMany(path, {'status': 429, 'code': 'friendship_required', 'message': 'be friends first'});
      final toasts = <String>[];

      await workerWith(toasts).drainOnce();

      expect(await db.outboxDao.findByClientKey('cap'), isNull);
      expect((await db.messagesDao.findByClientKey('cap'))!.state, MessageState.failed);
      expect(toasts, ['be friends first']);
    });

    test('any other 429 is still a wait: the op stays for the retry', () async {
      await seedRoom(1);
      await enqueueSend(clientKey: 'slow', roomId: 1);
      http.onPost = (path, _, __) async => throw tooMany(path, {'message': 'slow down'});
      final toasts = <String>[];

      await workerWith(toasts).drainOnce();

      expect(await db.outboxDao.findByClientKey('slow'), isNotNull);
      expect(toasts, isEmpty);
    });
  });
}





void main_1() {
  group('OutboxBackoff', () {
    const backoff = OutboxBackoff(
      base: Duration(seconds: 2),
      cap: Duration(minutes: 5),
    );

    test('full jitter keeps every delay within [0, exp window]', () {
      final rnd = Random(42);
      for (var attempt = 0; attempt < 10; attempt++) {
        final windowMs = (2000 * (1 << (attempt > 20 ? 20 : attempt)))
            .clamp(0, 5 * 60 * 1000);
        for (var i = 0; i < 50; i++) {
          final d = backoff.nextDelay(attempt, rnd).inMilliseconds;
          expect(d, greaterThanOrEqualTo(0));
          expect(d, lessThanOrEqualTo(windowMs));
        }
      }
    });

    test('delay window is clamped to cap for large attempt counts', () {
      final maxRnd = _MaxRandom();
      final d = backoff.nextDelay(30, maxRnd).inMilliseconds;
      expect(d, lessThanOrEqualTo(const Duration(minutes: 5).inMilliseconds));
      expect(d, greaterThan(0));
    });

  });

  group('RealtimeMessageMapper', () {
    const mapper = RealtimeMessageMapper();

    test('maps a full server message to a delivered companion', () {
      final c = mapper.toCompanion(
        {
          'id': 555,
          'client_key': 'uid-1',
          'server_seq': 42,
          'user_id': 9,
          'kind': 'user',
          'type': 'image',
          'message': 'hello',
          'reply_to_client_key': 'uid-0',
          'created_at': '2026-06-01T10:00:00Z',
        },
        roomLocalId: 3,
      );

      expect(c, isNotNull);
      expect(c!.serverMessageId, const Value(555));
      expect(c.clientKey, const Value('uid-1'));
      expect(c.serverSeq, const Value(42));
      expect(c.senderId, const Value(9));
      expect(c.roomId, const Value(3));
      expect(c.kind, const Value(MessageKind.user));
      expect(c.type, const Value(MessageContentType.image));
      expect(c.body, const Value('hello'));
      expect(c.replyToClientKey, const Value('uid-0'));
      expect(c.state, const Value(MessageState.delivered));
      expect(c.serverCreatedAt.present, isTrue);
    });

    test('returns null when neither client_key nor id is present', () {
      final c = mapper.toCompanion({'message': 'x'}, roomLocalId: 1);
      expect(c, isNull);
    });

    test('serverRoomId reads chat_room_id then room_id', () {
      expect(mapper.serverRoomId({'chat_room_id': 77}), 77);
      expect(mapper.serverRoomId({'room_id': 88}), 88);
      expect(mapper.serverRoomId({'x': 1}), isNull);
    });

    test('epoch parses both int and ISO string timestamps', () {
      final fromInt =
          mapper.toCompanion({'id': 1, 'created_at': 1700000000000}, roomLocalId: 1);
      expect(fromInt!.serverCreatedAt, const Value(1700000000000));

      final fromIso = mapper.toCompanion(
        {'id': 1, 'created_at': '2026-06-01T00:00:00Z'},
        roomLocalId: 1,
      );
      expect(fromIso!.serverCreatedAt.present, isTrue);
      expect(fromIso.serverCreatedAt.value, isNotNull);
    });
  });
}

class _MaxRandom implements Random {
  @override
  int nextInt(int max) => max <= 0 ? 0 : max - 1;

  @override
  bool nextBool() => true;

  @override
  double nextDouble() => 1.0;
}





void main_2() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;
  late int now;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
    now = 1000000;
  });

  tearDown(() async => db.close());

  Future<void> until(
    Future<bool> Function() condition,
    String what, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (!await condition()) {
      if (DateTime.now().isAfter(deadline)) fail('timed out waiting for $what');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  OutboxWorker makeWorker({
    Duration tickInterval = const Duration(milliseconds: 100),
  }) =>
      OutboxWorker(
        http: http,
        outboxDao: db.outboxDao,
        messagesDao: db.messagesDao,
        mediaUploadsDao: db.mediaUploadsDao,
        sendMessagePath: '/Chat-Message',
        clock: () => now,
        tickInterval: tickInterval,
      );

  Future<void> seedRoom(int roomLocalId) async {
    await db.roomsDao.insertRoom(
      RoomsCompanion.insert(
          type: RoomType.dm, serverRoomId: Value(roomLocalId)),
    );
  }

  Future<void> enqueueSend({
    required String clientKey,
    required int roomId,
  }) async {
    await db.messagesDao.insertPending(MessagesCompanion.insert(
      clientKey: clientKey,
      roomId: roomId,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: 0,
      state: MessageState.pending,
      body: const Value('hi'),
    ));
    await db.outboxDao.enqueue(OutboxCompanion.insert(
      opType: OutboxOpType.sendMsg,
      clientKey: clientKey,
      roomId: roomId,
      payloadJson: '{"user_id":2,"message":"hi"}',
      createdAt: 0,
    ));
  }

  Response<dynamic> okSend(int id, int seq) => Response<dynamic>(
        requestOptions: RequestOptions(path: '/Chat-Message'),
        statusCode: 200,
        data: {
          'data': {'id': id, 'server_seq': seq, 'created_at': 1700000000000}
        },
      );

  test('empty outbox: started worker runs no backstop (no periodic sends)',
      () async {
    final worker = makeWorker();
    worker.start();
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(http.postCalls, isEmpty);
    worker.stop();
  });

  test('failing op keeps backstop armed; retry fires from the timer, and the '
      'backstop tears down after the queue drains', () async {
    await seedRoom(1);
    await enqueueSend(clientKey: 'w1', roomId: 1);

    var calls = 0;
    http.onPost = (path, data, headers) async {
      calls++;
      if (calls == 1) {
        throw DioException(requestOptions: RequestOptions(path: path));
      }
      return okSend(1, 1);
    };

    final worker = makeWorker();
    worker.start();
    await until(() async => calls >= 1, 'the first drain to post');
    expect(calls, 1);
    expect(await db.outboxDao.hasAnyOps(), isTrue);

    now += const Duration(minutes: 10).inMilliseconds;
    await until(() async => calls >= 2 && !await db.outboxDao.hasAnyOps(),
        'the backstop tick to retry and drain the op');
    expect(calls, 2);

    final callsAfterDrain = calls;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(calls, callsAfterDrain);
    worker.stop();
  });

  test('pause() parks the backstop; resume() drains immediately', () async {
    await seedRoom(1);
    await enqueueSend(clientKey: 'p1', roomId: 1);

    var calls = 0;
    http.onPost = (path, data, headers) async {
      calls++;
      if (calls == 1) {
        throw DioException(requestOptions: RequestOptions(path: path));
      }
      return okSend(2, 2);
    };

    final worker = makeWorker();
    worker.start();
    await until(() async => calls >= 1, 'the first drain to post');
    expect(calls, 1);

    worker.pause();
    now += const Duration(minutes: 10).inMilliseconds;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(calls, 1);

    worker.resume();
    await until(() async => calls >= 2 && !await db.outboxDao.hasAnyOps(),
        'resume() to drain the op');
    expect(calls, 2);
    worker.stop();
  });
}





void main_3() {
  TestWidgetsFlutterBinding.ensureInitialized();


  group('#17 — media op terminal state', () {
    late AppDatabase db;
    late FakeRealtimeHttp http;
    late int now;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      http = FakeRealtimeHttp();
      now = 1000000;
    });

    tearDown(() async => db.close());

    OutboxWorker makeWorker() => OutboxWorker(
          http: http,
          outboxDao: db.outboxDao,
          messagesDao: db.messagesDao,
          mediaUploadsDao: db.mediaUploadsDao,
          sendMessagePath: '/Chat-Message',
          clock: () => now,
        );

    Future<void> seedRoom(int id) async {
      await db.roomsDao.insertRoom(
        RoomsCompanion.insert(type: RoomType.dm, serverRoomId: Value(id)),
      );
    }

    Future<void> enqueueMediaSend({
      required String clientKey,
      required int roomId,
      required String mediaRef,
    }) async {
      await db.messagesDao.insertPending(MessagesCompanion.insert(
        clientKey: clientKey,
        roomId: roomId,
        kind: MessageKind.user,
        type: MessageContentType.image,
        createdAtClient: 0,
        state: MessageState.pending,
      ));
      await db.outboxDao.enqueue(OutboxCompanion.insert(
        opType: OutboxOpType.sendMsg,
        clientKey: clientKey,
        roomId: roomId,
        payloadJson: '{"user_id":2,"type":"image"}',
        createdAt: 0,
        mediaLocalRef: Value(mediaRef),
      ));
    }

    test('upload record missing → terminal drop (no retry, message failed)',
        () async {
      await seedRoom(1);
      await enqueueMediaSend(
        clientKey: 'no-record',
        roomId: 1,
        mediaRef: 'no-record',
      );
      var posted = false;
      http.onPost = (_, __, ___) async {
        posted = true;
        return Response(
          requestOptions: RequestOptions(path: '/Chat-Message'),
          statusCode: 200,
          data: {'data': {}},
        );
      };

      final report = await makeWorker().drainOnce();

      expect(posted, isFalse);
      expect(report.skipped, 1);
      expect(await db.outboxDao.findByClientKey('no-record'), isNull);
      final msg = await db.messagesDao.findByClientKey('no-record');
      expect(msg!.state, MessageState.failed);
    });

    test('upload failed state → terminal drop (no retry, message failed)',
        () async {
      await seedRoom(1);
      await enqueueMediaSend(
        clientKey: 'upload-failed',
        roomId: 1,
        mediaRef: 'upload-failed',
      );
      await db.mediaUploadsDao.upsert(MediaUploadsCompanion.insert(
        clientKey: 'upload-failed',
        localPath: '/tmp/img.jpg',
        uploadState: MediaUploadState.failed,
      ));

      var posted = false;
      http.onPost = (_, __, ___) async {
        posted = true;
        return Response(
          requestOptions: RequestOptions(path: '/Chat-Message'),
          statusCode: 200,
          data: {'data': {}},
        );
      };

      final report = await makeWorker().drainOnce();

      expect(posted, isFalse);
      expect(report.skipped, 1);
      expect(await db.outboxDao.findByClientKey('upload-failed'), isNull);
      final msg = await db.messagesDao.findByClientKey('upload-failed');
      expect(msg!.state, MessageState.failed);
    });

    test('attempts cap (≥8) → terminal drop even while upload is still pending',
        () async {
      await seedRoom(1);
      await enqueueMediaSend(
        clientKey: 'capped',
        roomId: 1,
        mediaRef: 'capped',
      );
      await db.mediaUploadsDao.upsert(MediaUploadsCompanion.insert(
        clientKey: 'capped',
        localPath: '/tmp/img.jpg',
        uploadState: MediaUploadState.uploading,
      ));

      final op = await db.outboxDao.findByClientKey('capped');
      for (var i = 0; i < 8; i++) {
        await db.outboxDao.recordFailure(
          localId: op!.localId,
          nextRetryAt: now,
          error: 'awaiting_media_upload',
        );
      }

      http.onPost = (_, __, ___) async => Response(
            requestOptions: RequestOptions(path: '/Chat-Message'),
            statusCode: 200,
            data: {'data': {}},
          );

      final report = await makeWorker().drainOnce();

      expect(report.skipped, 1);
      expect(await db.outboxDao.findByClientKey('capped'), isNull);
      final msg = await db.messagesDao.findByClientKey('capped');
      expect(msg!.state, MessageState.failed);
    });

    test('upload still in progress (attempts < 8) → deferred with backoff',
        () async {
      await seedRoom(1);
      await enqueueMediaSend(
        clientKey: 'in-progress',
        roomId: 1,
        mediaRef: 'in-progress',
      );
      await db.mediaUploadsDao.upsert(MediaUploadsCompanion.insert(
        clientKey: 'in-progress',
        localPath: '/tmp/img.jpg',
        uploadState: MediaUploadState.uploading,
      ));

      var posted = false;
      http.onPost = (_, __, ___) async {
        posted = true;
        return Response(
          requestOptions: RequestOptions(path: '/Chat-Message'),
          statusCode: 200,
          data: {'data': {}},
        );
      };

      final report = await makeWorker().drainOnce();

      expect(posted, isFalse);
      expect(report.failed, 1);
      expect(report.skipped, 0);
      expect(await db.outboxDao.findByClientKey('in-progress'), isNotNull);
      final msg = await db.messagesDao.findByClientKey('in-progress');
      expect(msg!.state, MessageState.pending);
    });
  });



}


void main() {
  group('outbox_worker', main_0);
  group('outbox_backoff_and_mapper', main_1);
  group('outbox_backstop', main_2);
  group('media_offline', main_3);
}
