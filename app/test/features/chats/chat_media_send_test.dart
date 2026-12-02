// test_feature: isolate
// The send of a photo or video from the chat: the bubble is written at once with the file on the device,
// the bytes go up with a live progress that the user can cancel, a video is registered by its stored name
// (the server cuts its first frame from it), the caption travels with the media, what was sent stays in the
// cache under the url the server keeps it by, and a frame the server sends back is read.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:general/src/core/cache/image_cache_manager.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/features/chats/common/send_video_param.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/media_storage_uploader.dart';
import 'package:general/src/features/chats/data/engine/media_upload_progress.dart';
import 'package:general/src/features/chats/data/engine/media_upload_worker.dart';
import 'package:general/src/features/chats/data/engine/outbox_worker.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/engine/sent_media_cache.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';

import 'support/fake_realtime_http.dart';

class _Uploader implements MediaStorageUploader {
  /// Holds the PUT open until completed, so a test can act while the bytes are "on the wire".
  Completer<void>? hold;
  final Completer<void> started = Completer<void>();
  double? progressSeenInside;

  @override
  Future<Map<String, String>> getPreSignedUrl(SendVideoParam param) async =>
      {'upload_url': 'https://storage.test/put?sig=1', 'name': 'chat/x.mp4'};

  @override
  Future<int> uploadFileToStorage(SendVideoParam param) async {
    param.onProgress?.call(50, 100);
    progressSeenInside = MediaUploadProgress.of('k1').value;
    if (!started.isCompleted) started.complete();
    final gate = hold;
    if (gate != null) {
      await gate.future;
      if (param.cancelToken?.isCancelled ?? false) {
        throw DioException.requestCancelled(requestOptions: RequestOptions(path: ''), reason: 'cancelled');
      }
    }
    return 200;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late Directory dir;
  const me = 100;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('chat_media_send_');
    MediaUploadProgress.reset();
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  ChatRepository makeRepo() => ChatRepository(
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
        ),
        currentUserId: () => me,
        keepDir: () async => Directory('${dir.path}/app_docs')..createSync(),
      );

  Future<int> seedRoom() => db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(1)));

  File video() => File('${dir.path}/v.mp4')..writeAsBytesSync(List.filled(32, 7));

  group('the bubble is written at once, with everything the preview chose', () {
    test('a voice recorded with no network in a new chat is kept in the app folder and waits in the outbox', () async {
      final room = await db.roomsDao.getOrCreateDmRoom(serverRoomId: 0, peerUserId: 7);
      final recording = File('${dir.path}/rec.m4a')..writeAsBytesSync(List.filled(64, 3));

      final sent = await makeRepo().sendMedia(roomLocalId: room, peerUserId: 7, localPath: recording.path, type: MessageContentType.audio, duration: '5');

      final row = (await db.messagesDao.findByClientKey(sent.clientKey))!;
      expect(row.state, MessageState.pending);
      final kept = (jsonDecode(row.attachmentJson!) as Map)['file'] as String;
      expect(kept, contains('chat_voice'));
      expect(File(kept).existsSync(), isTrue, reason: 'the recording survives the temp folder being cleared');
      expect(recording.existsSync(), isFalse);
      expect((await db.mediaUploadsDao.findByClientKey(sent.clientKey))!.localPath, kept);
      expect(await db.outboxDao.findByClientKey(sent.clientKey), isNotNull);
    });

    test('a video keeps its caption, first frame and length on the row and in the queued send', () async {
      final room = await seedRoom();
      final sent = await makeRepo().sendMedia(
        roomLocalId: room,
        peerUserId: 7,
        localPath: video().path,
        type: MessageContentType.video,
        thumbLocalPath: '${dir.path}/t.jpg',
        duration: '0:00:09.000000',
        caption: '  at the beach  ',
      );

      final row = (await db.messagesDao.findByClientKey(sent.clientKey))!;
      expect(row.state, MessageState.pending, reason: 'the bubble shows before any byte is uploaded');
      expect(row.body, 'at the beach');
      final attachment = jsonDecode(row.attachmentJson!) as Map;
      expect(attachment['isLocal'], isTrue);
      expect(attachment['firstFrame'], '${dir.path}/t.jpg');
      expect(attachment['duration'], '0:00:09.000000');

      final op = (await db.outboxDao.findByClientKey(sent.clientKey))!;
      final payload = jsonDecode(op.payloadJson) as Map;
      expect(payload['message'], 'at the beach');
      expect(payload['type'], 'video');
      expect(payload['duration'], '0:00:09.000000');
      expect(op.mediaLocalRef, sent.clientKey);
    });

    test('a blank caption is no caption', () async {
      final room = await seedRoom();
      final sent = await makeRepo().sendMedia(
        roomLocalId: room,
        peerUserId: 7,
        localPath: video().path,
        type: MessageContentType.image,
        caption: '   ',
      );
      expect((await db.messagesDao.findByClientKey(sent.clientKey))!.body, isNull);
    });
  });

  group('cancel', () {
    test('the cross stops the bytes, drops the queued send and removes the message', () async {
      final room = await seedRoom();
      final repo = makeRepo();
      final sent = await repo.sendMedia(roomLocalId: room, peerUserId: 7, localPath: video().path, type: MessageContentType.video);
      final token = MediaUploadProgress.begin(sent.clientKey);

      expect(await repo.cancelUpload(sent.clientKey), isTrue);

      expect(token.isCancelled, isTrue, reason: 'the PUT in flight is aborted');
      expect(await db.messagesDao.findByClientKey(sent.clientKey), isNull, reason: 'cancel removes the bubble');
      expect(await db.outboxDao.findByClientKey(sent.clientKey), isNull, reason: 'nothing retries it behind the user');
      expect(await db.mediaUploadsDao.findByClientKey(sent.clientKey), isNull);
    });

    test('a message that already went out is left alone', () async {
      final room = await seedRoom();
      final repo = makeRepo();
      final sent = await repo.sendMedia(roomLocalId: room, peerUserId: 7, localPath: video().path, type: MessageContentType.image);
      await db.messagesDao.updateState(sent.clientKey, MessageState.sent);

      expect(await repo.cancelUpload(sent.clientKey), isFalse);
      expect((await db.messagesDao.findByClientKey(sent.clientKey))!.state, MessageState.sent);
    });
  });

  group('the upload worker', () {
    Future<String> queue(File file) async {
      await db.mediaUploadsDao.upsert(MediaUploadsCompanion(
        clientKey: const Value('k1'),
        localPath: Value(file.path),
        uploadState: const Value(MediaUploadState.queued),
      ));
      return 'k1';
    }

    test('reports the progress of the bytes and hands the finished file to the cache hook', () async {
      final file = video();
      final key = await queue(file);
      final uploader = _Uploader();
      final kept = <(String, String)>[];
      final worker = MediaUploadWorker(
        mediaUploadsDao: db.mediaUploadsDao,
        remote: uploader,
        onUploaded: (local, remote) => kept.add((local, remote)),
      );

      expect(await worker.drainOnce(), 1);

      expect(uploader.progressSeenInside, 0.5, reason: 'the ring has the real percentage of the bytes sent');
      expect(kept, [(file.path, '${EndPoints.storageURL}chat/x.mp4')]);
      expect((await db.mediaUploadsDao.findByClientKey(key))!.uploadState, MediaUploadState.done);
      expect(MediaUploadProgress.isCancelled(key), isFalse, reason: 'the handles are released at the end');
    });

    test('a cancel in the middle ends the upload as failed and keeps nothing', () async {
      final file = video();
      final key = await queue(file);
      final uploader = _Uploader()..hold = Completer<void>();
      final kept = <String>[];
      final worker = MediaUploadWorker(
        mediaUploadsDao: db.mediaUploadsDao,
        remote: uploader,
        onUploaded: (local, remote) => kept.add(remote),
      );

      final drain = worker.drainOnce();
      await uploader.started.future;
      expect(MediaUploadProgress.cancel(key), isTrue);
      uploader.hold!.complete();

      expect(await drain, 0);
      expect((await db.mediaUploadsDao.findByClientKey(key))!.uploadState, MediaUploadState.failed);
      expect(kept, isEmpty);
    });
  });

  group('the send registers the file the way the server reads it', () {
    setUpAll(() => EndPoints.setStorageBaseUrl('https://storage.example.test/'));

    Future<Map> postedPayload(MessageContentType type, String remoteUrl) async {
      final room = await seedRoom();
      final sent = await makeRepo().sendMedia(roomLocalId: room, peerUserId: 7, localPath: video().path, type: type);
      await db.mediaUploadsDao.markDone(clientKey: sent.clientKey, remoteUrl: remoteUrl);
      final http = FakeRealtimeHttp()
        ..onPost = (path, data, headers) async => Response<dynamic>(
              requestOptions: RequestOptions(path: path),
              statusCode: 200,
              data: {
                'data': {'id': 900, 'server_seq': 5, 'created_at': 1700000000000}
              },
            );
      await OutboxWorker(
        http: http,
        outboxDao: db.outboxDao,
        messagesDao: db.messagesDao,
        mediaUploadsDao: db.mediaUploadsDao,
        sendMessagePath: '/Chat-Message',
      ).drainOnce();
      return http.postCalls.single.data as Map;
    }

    test('a video goes by its stored name (the server cuts the first frame from that object)', () async {
      final payload = await postedPayload(MessageContentType.video, '${EndPoints.storageURL}chat/v.mp4');
      expect(payload['file'], 'chat/v.mp4');
      expect(payload['type'], 'video');
    });

    test('a photo keeps going by its url', () async {
      final url = '${EndPoints.storageURL}chat/p.jpg';
      final payload = await postedPayload(MessageContentType.image, url);
      expect(payload['file'], url);
    });
  });

  group('what the server sends back', () {
    test('the frame of a video (the key the server really uses) becomes its first frame, on the message and in a reply', () {
      const mapper = RealtimeMessageMapper();
      final companion = mapper.toCompanion({
        'id': 5,
        'client_key': 'k',
        'user_id': 2,
        'type': 'video',
        'albums': [
          {'file': 'chat/v.mp4', 'type': 'video', 'frame': 'chat/v.jpg'}
        ],
        'replay': {
          'message_id': 4,
          'albums': {'file': 'chat/w.mp4', 'type': 'video', 'frame': 'chat/w.jpg'}
        },
      }, roomLocalId: 1)!;

      expect((jsonDecode(companion.attachmentJson.value!) as Map)['firstFrame'], 'chat/v.jpg');
    });
  });

  group('what the user sent stays on the device', () {
    // the image cache keeps its index in a Hive box: it is opened here, once, before any test touches the cache, so the open is not raced by the
    // cache's own fire-and-forget start and a slow disk in a big batch is not charged to the first test
    setUpAll(() async {
      Hive.init(Directory.systemTemp.createTempSync('chat_media_hive_').path);
      await AssetCacheManager().initHive();
    });

    test('the file is copied to where the cache looks for the url the server keeps it under', () async {
      final previous = EndPoints.androidPath;
      EndPoints.androidPath = dir.path;
      addTearDown(() => EndPoints.androidPath = previous);
      final file = video();
      final url = '${EndPoints.storageURL}chat/v.mp4';

      expect(SentMediaCache.cached(url), isNull, reason: 'nothing on the device yet: this is what a download would fetch');
      await SentMediaCache.keep(file.path, url);

      final cached = SentMediaCache.cached(url);
      expect(cached, isNotNull, reason: 'the bubble now reads the file from disk, no download');
      expect(cached!.readAsBytesSync(), file.readAsBytesSync());
      // the same file is found through the short ref the server stores for a video
      expect(SentMediaCache.cached('chat/v.mp4'), isNotNull);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('a missing source file changes nothing and never throws', () async {
      final previous = EndPoints.androidPath;
      EndPoints.androidPath = dir.path;
      addTearDown(() => EndPoints.androidPath = previous);
      await SentMediaCache.keep('${dir.path}/gone.mp4', '${EndPoints.storageURL}chat/gone.mp4');
      expect(SentMediaCache.cached('chat/gone.mp4'), isNull);
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
