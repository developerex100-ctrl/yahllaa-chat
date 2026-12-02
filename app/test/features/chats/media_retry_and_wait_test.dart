// Two faults the owner met on a phone: a failed voice that is tapped to retry went out with no file
// (the server answered "a message cannot be empty"), and a message whose file was still uploading
// was pushed into the future by the back-off so it left seconds after the file had arrived.

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/media_storage_uploader.dart';
import 'package:general/src/features/chats/data/engine/media_upload_worker.dart';
import 'package:general/src/features/chats/common/send_video_param.dart';
import 'package:general/src/features/chats/data/engine/outbox_worker.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';

import 'support/fake_realtime_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeRealtimeHttp http;
  late Directory dir;
  late File voice;
  var now = 1000000;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    http = FakeRealtimeHttp();
    dir = Directory.systemTemp.createTempSync('media_retry');
    voice = File('${dir.path}/v.m4a')..writeAsBytesSync(List.filled(64, 1));
    now = 1000000;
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
          http: http,
          messagesDao: db.messagesDao,
          roomsDao: db.roomsDao,
          syncStateDao: db.syncStateDao,
          sinceSeqUrl: (roomId, sinceSeq) => '/r/$roomId?since_seq=$sinceSeq',
        ),
        currentUserId: () => 100,
        clock: () => now,
        keepDir: () async => Directory('${dir.path}/app_docs')..createSync(),
      );

  OutboxWorker makeWorker() => OutboxWorker(
        http: http,
        outboxDao: db.outboxDao,
        messagesDao: db.messagesDao,
        mediaUploadsDao: db.mediaUploadsDao,
        roomsDao: db.roomsDao,
        sendMessagePath: '/Chat-Message',
        clock: () => now,
        socketId: () async => null,
      );

  Future<int> seedRoom() => db.roomsDao.insertRoom(
        RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(1)),
      );

  test('retry of a failed voice queues the upload again and sends the file, not an empty message', () async {
    final room = await seedRoom();
    final repo = makeRepo();
    final sent = await repo.sendMedia(
      roomLocalId: room,
      peerUserId: 7,
      localPath: voice.path,
      type: MessageContentType.audio,
      duration: '4',
    );
    // The upload was refused (422): the upload is failed, the send is dropped, the message is failed.
    await db.mediaUploadsDao.markFailed(sent.clientKey);
    await db.outboxDao.removeByClientKey(sent.clientKey);
    await db.messagesDao.markFailed(sent.clientKey);

    await repo.retry(sent.clientKey);

    final upload = await db.mediaUploadsDao.findByClientKey(sent.clientKey);
    expect(upload!.uploadState, MediaUploadState.queued);
    final op = await db.outboxDao.findByClientKey(sent.clientKey);
    expect(op!.mediaLocalRef, sent.clientKey, reason: 'without it the send leaves with no file');
    expect(jsonDecode(op.payloadJson)['duration'], '4');
  });

  test('retry of a media message whose file is gone sends nothing', () async {
    final room = await seedRoom();
    final repo = makeRepo();
    final sent = await repo.sendMedia(
      roomLocalId: room,
      peerUserId: 7,
      localPath: voice.path,
      type: MessageContentType.audio,
    );
    await db.outboxDao.removeByClientKey(sent.clientKey);
    await db.messagesDao.markFailed(sent.clientKey);
    Directory('${dir.path}/app_docs/chat_voice').deleteSync(recursive: true);

    await repo.retry(sent.clientKey);

    expect(await db.outboxDao.findByClientKey(sent.clientKey), isNull);
    expect((await db.messagesDao.findByClientKey(sent.clientKey))!.state, MessageState.failed);
  });

  test('a send waiting for its upload stays due: it leaves the moment the upload is done', () async {
    final room = await seedRoom();
    final repo = makeRepo();
    final sent = await repo.sendMedia(
      roomLocalId: room,
      peerUserId: 7,
      localPath: voice.path,
      type: MessageContentType.audio,
      duration: '3',
    );
    http.onPost = (path, data, headers) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {
            'data': {'id': 1, 'server_seq': 1, 'created_at': 1700000000000},
          },
        );

    await makeWorker().drainOnce();
    final waiting = await db.outboxDao.findByClientKey(sent.clientKey);
    expect(http.postCalls, isEmpty);
    expect(waiting!.nextRetryAt, isNull, reason: 'a back-off here delays the send by seconds after the file is up');
    expect(waiting.attempts, 0);

    await db.mediaUploadsDao.markDone(clientKey: sent.clientKey, remoteUrl: 'https://x/pre-sign/v.m4a');
    await makeWorker().drainOnce();

    expect(http.postCalls.length, 1);
    expect(http.postCalls.single.data['file'], 'https://x/pre-sign/v.m4a');
    expect(http.postCalls.single.data['duration'], '3');
  });

  test('a text typed after a photo that is still uploading is sent now, not after the photo', () async {
    final room = await seedRoom();
    final repo = makeRepo();
    await repo.sendMedia(roomLocalId: room, peerUserId: 7, localPath: voice.path, type: MessageContentType.audio, duration: '3');
    now += 10;
    final text = await repo.send(roomLocalId: room, peerUserId: 7, body: 'hello');
    http.onPost = (path, data, headers) async => Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {'message': {'id': 5, 'server_seq': 1, 'created_at': 1700000000000}},
        );

    await makeWorker().drainOnce();

    expect(http.postCalls.length, 1);
    expect(http.postCalls.single.data['message'], 'hello');
    expect((await db.messagesDao.findByClientKey(text.clientKey))!.state, MessageState.sent);
  });

  for (final status in [401, 409, 423, 425]) {
    test('a $status answer keeps the message pending to be sent again, it is not "not delivered"', () async {
      final room = await seedRoom();
      final sent = await makeRepo().send(roomLocalId: room, peerUserId: 7, body: 'hi');
      http.onPost = (path, data, headers) async => throw DioException(
            requestOptions: RequestOptions(path: path),
            response: Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: status, data: {'message': 'busy'}),
            type: DioExceptionType.badResponse,
          );

      await makeWorker().drainOnce();

      expect((await db.messagesDao.findByClientKey(sent.clientKey))!.state, MessageState.pending);
      expect(await db.outboxDao.findByClientKey(sent.clientKey), isNotNull);
    });
  }

  test('a photo upload that hits one dropped connection is uploaded again, only the fourth miss is "not delivered"', () async {
    final room = await seedRoom();
    final sent = await makeRepo().sendMedia(roomLocalId: room, peerUserId: 7, localPath: voice.path, type: MessageContentType.audio, duration: '3');
    final uploader = _FlakyUploader(failures: 1);
    final worker = MediaUploadWorker(mediaUploadsDao: db.mediaUploadsDao, remote: uploader);

    await worker.drainOnce();
    expect((await db.mediaUploadsDao.findByClientKey(sent.clientKey))!.uploadState, MediaUploadState.queued);

    await worker.drainOnce();
    expect((await db.mediaUploadsDao.findByClientKey(sent.clientKey))!.uploadState, MediaUploadState.done);

    final dead = await makeRepo().sendMedia(roomLocalId: room, peerUserId: 7, localPath: voice.path, type: MessageContentType.audio, duration: '3');
    final deadWorker = MediaUploadWorker(mediaUploadsDao: db.mediaUploadsDao, remote: _FlakyUploader(failures: 99));
    for (var i = 0; i < 4; i++) {
      await deadWorker.drainOnce();
    }
    expect((await db.mediaUploadsDao.findByClientKey(dead.clientKey))!.uploadState, MediaUploadState.failed);
  });
}

class _FlakyUploader implements MediaStorageUploader {
  _FlakyUploader({required this.failures});
  int failures;

  @override
  Future<Map<String, String>> getPreSignedUrl(SendVideoParam param) async {
    if (failures-- > 0) throw DioException(requestOptions: RequestOptions(path: '/presign'), type: DioExceptionType.connectionError);
    return {'upload_url': 'https://s3/up?sig=1', 'name': 'a/b.m4a'};
  }

  @override
  Future<int> uploadFileToStorage(SendVideoParam param) async => 200;
}
