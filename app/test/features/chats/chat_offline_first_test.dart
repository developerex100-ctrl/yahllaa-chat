
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/engine/chat_history_sync.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/history_sync_banner.dart';

import 'support/fake_realtime_http.dart';

class _MemoryStore implements HistorySyncStore {
  Map<String, dynamic>? saved;
  @override
  Future<Map<String, dynamic>?> load() async =>
      saved == null ? null : Map<String, dynamic>.from(saved!);
  @override
  Future<void> save(Map<String, dynamic> state) async =>
      saved = Map<String, dynamic>.from(state);
  @override
  Future<void> clear() async => saved = null;
}

Response<dynamic> _json(String path, Object data) => Response<dynamic>(
    requestOptions: RequestOptions(path: path), statusCode: 200, data: data);

DioException _status(String path, int code) => DioException(
      requestOptions: RequestOptions(path: path),
      response: Response<dynamic>(
          requestOptions: RequestOptions(path: path), statusCode: code),
      type: DioExceptionType.badResponse,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;
  late _MemoryStore store;
  late StreamController<bool> online;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
    store = _MemoryStore();
    online = StreamController<bool>.broadcast();
  });

  tearDown(() async {
    await online.close();
    await db.close();
  });

  SyncEngine engine() => SyncEngine(
        http: http,
        messagesDao: db.messagesDao,
        roomsDao: db.roomsDao,
        syncStateDao: db.syncStateDao,
        sinceSeqUrl: (r, s) => '/rooms/$r/messages?since_seq=$s',
        beforeSeqUrl: (r, b, {int limit = 30}) =>
            '/rooms/$r/messages?before_seq=$b&limit=$limit',
        roomsListUrl: '/sync/rooms',
      );

  ChatHistorySync makeSync() => ChatHistorySync(
        engine: engine(),
        roomsDao: db.roomsDao,
        store: store,
        onlineChanges: online.stream,
        retryDelay: const Duration(milliseconds: 20),
        pageGap: Duration.zero,
      );

  ChatRepository makeRepo() => ChatRepository(
        roomsDao: db.roomsDao,
        messagesDao: db.messagesDao,
        outboxDao: db.outboxDao,
        mediaUploadsDao: db.mediaUploadsDao,
        syncEngine: engine(),
        currentUserId: () => 100,
      );

  Map<String, dynamic> room(int id) => {
        'room_id': id,
        'type': 'dm',
        'title': 'Peer $id',
        'peer_user_id': 1000 + id,
        'last_seq': 250,
        'my_last_read_seq': 250,
      };

  Map<String, dynamic> msg(int roomId, int seq) => {
        'id': roomId * 1000 + seq,
        'client_key': 'k-$roomId-$seq',
        'server_seq': seq,
        'chat_room_id': roomId,
        'user_id': 5,
        'type': 'text',
        'message': 'm$seq',
        'created_at': 1700000000000 + seq,
      };

  void serveAccount({int perRoom = 150}) {
    http.onGet = (path) async {
      if (path.startsWith('/sync/rooms')) {
        final before =
            RegExp(r'before_room_id=(\d+)').firstMatch(path)?.group(1);
        final firstPage = before == null;
        return _json(path, {
          'data': [room(firstPage ? 20 : 10)],
          'paginates': {
            'has_more': firstPage,
            'next_before_room_id': firstPage ? 20 : null,
            'total_rooms': 2,
          },
        });
      }
      final m = RegExp(r'/rooms/(\d+)/messages\?before_seq=(\d+)&limit=(\d+)')
          .firstMatch(path);
      if (m != null) {
        final r = int.parse(m.group(1)!);
        final before = int.parse(m.group(2)!);
        final limit = int.parse(m.group(3)!);
        final top = before > perRoom ? perRoom : before - 1;
        final rows = <Map<String, dynamic>>[
          for (var s = top; s >= 1 && top - s < limit; s--) msg(r, s),
        ];
        return _json(path, {'data': rows});
      }
      return _json(path, {'data': []});
    };
  }

  Future<int> storedCount(int serverRoomId) async {
    final r = await db.roomsDao.serverRoomsNewestFirst();
    final match = r.where((x) => x.serverRoomId == serverRoomId);
    if (match.isEmpty) return 0;
    final localId = match.first.localId;
    return (await db.select(db.messages).get())
        .where((m) => m.roomId == localId)
        .length;
  }

  Future<int> newRoom(int serverRoomId) =>
      db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: RoomType.dm,
        serverRoomId: Value(serverRoomId),
        title: const Value('Mona'),
      ));

  group('a new phone', () {
    test('starts downloading every conversation and its whole history by itself',
        () async {
      serveAccount();
      final sync = makeSync();
      expect(await store.load(), isNull);

      await sync.start();

      expect(await storedCount(20), 150);
      expect(await storedCount(10), 150);
      expect(sync.status.value.phase, HistorySyncPhase.done);
      expect(sync.status.value.totalRooms, 2);
      expect(store.saved!['finished'], true);
    });

    test('the bar is up while it downloads and gone when it is done', () async {
      serveAccount();
      final sync = makeSync();
      final seen = <HistorySyncPhase>[];
      sync.status.addListener(() => seen.add(sync.status.value.phase));
      await sync.start();
      expect(seen.first, HistorySyncPhase.running);
      expect(seen.last, HistorySyncPhase.done);
      expect(sync.status.value.visible, isFalse);
    });

    testWidgets('banner shows the progress, then nothing', (tester) async {
      serveAccount();
      final sync = makeSync();
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(body: HistorySyncBanner(sync: sync)),
        ),
      ));
      expect(find.byType(LinearProgressIndicator), findsNothing);

      sync.status.value = const HistorySyncStatus(HistorySyncPhase.running,
          doneRooms: 1, totalRooms: 4);
      await tester.pump();
      expect(find.text('1/4'), findsOneWidget);
      expect(
          tester
              .widget<LinearProgressIndicator>(
                  find.byType(LinearProgressIndicator))
              .value,
          0.25);

      sync.status.value = const HistorySyncStatus(HistorySyncPhase.waiting,
          doneRooms: 1, totalRooms: 4);
      await tester.pump();
      expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);

      sync.status.value = const HistorySyncStatus(HistorySyncPhase.done);
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });
  });

  group('the download carries on', () {
    test('after the app is closed and opened again, from where it stopped',
        () async {
      serveAccount();
      final healthy = http.onGet!;
      http.onGet = (path) async {
        if (path.contains('/rooms/20/messages')) throw _status(path, 500);
        return healthy(path);
      };
      final first = makeSync();
      unawaited(first.start());
      for (var i = 0; i < 200 && first.status.value.phase != HistorySyncPhase.waiting; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(first.status.value.phase, HistorySyncPhase.waiting);
      expect(await storedCount(10), 150);
      expect(await storedCount(20), 0);
      first.stop();
      expect(store.saved!['roomsDone'], true);
      expect(store.saved!['doneRooms'], [10]);

      http.onGet = healthy;
      http.getCalls.clear();
      final second = makeSync();
      await second.start();

      expect(await storedCount(20), 150);
      expect(second.status.value.phase, HistorySyncPhase.done);
      expect(http.getCalls.where((p) => p.startsWith('/sync/rooms')), isEmpty);
      expect(http.getCalls.where((p) => p.contains('/rooms/10/')), isEmpty);
    });

    test('waits for the connection, then finishes by itself when it is back',
        () async {
      serveAccount();
      final healthy = http.onGet!;
      var offline = true;
      http.onGet = (path) async {
        if (offline) throw _status(path, 503);
        return healthy(path);
      };
      final sync = makeSync();
      final done = sync.start();
      for (var i = 0; i < 200 && sync.status.value.phase != HistorySyncPhase.waiting; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(sync.status.value.phase, HistorySyncPhase.waiting);

      offline = false;
      online.add(true);
      await done;

      expect(sync.status.value.phase, HistorySyncPhase.done);
      expect(await storedCount(20), 150);
    });

    test('the connection flapping while it waits wakes it once, not an error', () async {
      serveAccount();
      final healthy = http.onGet!;
      var offline = true;
      http.onGet = (path) async {
        if (offline) throw _status(path, 503);
        return healthy(path);
      };
      final sync = makeSync();
      final done = sync.start();
      for (var i = 0; i < 200 && sync.status.value.phase != HistorySyncPhase.waiting; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      offline = false;
      online.add(true);
      online.add(true); // back, gone and back again before the loop moved
      sync.stop(); // and the app closes right after: a third signal
      await done;
    });

    test('a conversation we may no longer read is skipped, not retried forever',
        () async {
      serveAccount();
      final healthy = http.onGet!;
      http.onGet = (path) async {
        if (path.contains('/rooms/20/messages')) throw _status(path, 403);
        return healthy(path);
      };
      final sync = makeSync();
      await sync.start();
      expect(sync.status.value.phase, HistorySyncPhase.done);
      expect(await storedCount(10), 150);
    });

    test('a finished download is never started again', () async {
      store.saved = {'finished': true};
      serveAccount();
      final sync = makeSync();
      await sync.start();
      expect(http.getCalls, isEmpty);
      expect(sync.status.value.phase, HistorySyncPhase.done);
    });

    test('reset (logout / switch account) forgets the place', () async {
      serveAccount();
      final sync = makeSync();
      await sync.start();
      await sync.reset();
      expect(store.saved, isNull);
    });
  });

  group('the screen reads the device', () {
    test('rooms and messages come from the local database with no network',
        () async {
      http.onGet = (path) async => throw _status(path, 503);
      final repo = makeRepo();
      final localId = await newRoom(7);
      await repo.send(roomLocalId: localId, peerUserId: 9, body: 'hello');

      final rooms = await repo.watchRooms().first;
      expect(rooms.single.room.title, 'Mona');
      final messages = await repo.conversation(localId);
      expect(messages.single.body, 'hello');
      expect(messages.single.state, MessageState.pending);
    });
  });

  group('a message that did not send', () {
    test('Delete removes it, its queued send and fixes the chats-list preview',
        () async {
      final repo = makeRepo();
      final localId = await newRoom(7);
      final ok =
          await repo.send(roomLocalId: localId, peerUserId: 9, body: 'first');
      await db.messagesDao.updateState(ok.clientKey, MessageState.sent);
      final bad =
          await repo.send(roomLocalId: localId, peerUserId: 9, body: 'lost');
      await db.messagesDao.markFailed(bad.clientKey);

      expect(await repo.discardFailed(bad.clientKey), isTrue);

      expect(await db.messagesDao.findByClientKey(bad.clientKey), isNull);
      expect(await db.outboxDao.findByClientKey(bad.clientKey), isNull);
      final kept = await db.messagesDao.findByClientKey(ok.clientKey);
      expect(kept, isNotNull);
      final r = await db.roomsDao.findByLocalId(localId);
      expect(r!.lastMessageLocalId, kept!.localId);
      expect(r.lastPreviewText, 'first');
    });

    test('it stays on the device after the app closes and can be tried again',
        () async {
      final repo = makeRepo();
      final localId = await newRoom(7);
      final bad = await repo.send(roomLocalId: localId, peerUserId: 9, body: 'x');
      await db.messagesDao.markFailed(bad.clientKey);

      final reopened = makeRepo();
      expect((await reopened.conversation(localId)).single.state,
          MessageState.failed);
      await reopened.retry(bad.clientKey);
      final row = await db.messagesDao.findByClientKey(bad.clientKey);
      expect(row!.state, MessageState.pending);
      expect(row.clientKey, bad.clientKey);
    });

    test('a message still sending cannot be deleted', () async {
      final repo = makeRepo();
      final localId = await newRoom(7);
      final pending =
          await repo.send(roomLocalId: localId, peerUserId: 9, body: 'p');
      expect(await repo.discardFailed(pending.clientKey), isFalse);
      expect(await db.messagesDao.findByClientKey(pending.clientKey), isNotNull);
    });
  });
}
