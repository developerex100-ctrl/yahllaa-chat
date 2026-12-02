// The start of the app: the edits that waited in the outbox when it was closed are read BEFORE the outbox starts to send, so the menu
// does not offer "Edit" for a message whose edit is still on its way.

import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/data/engine/chat_history_sync.dart';
import 'package:general/src/features/chats/data/engine/media_upload_worker.dart';
import 'package:general/src/features/chats/data/engine/message_editor.dart';
import 'package:general/src/features/chats/data/engine/outbox_worker.dart';
import 'package:general/src/features/chats/data/engine/realtime_bootstrap.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/outbox_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:hive/hive.dart';

class _Outbox extends Fake implements OutboxWorker {
  bool? messageWasClosedWhenItStarted;

  @override
  void start() => messageWasClosedWhenItStarted = MessageEditor.isSaving(700);
}

class _Uploads extends Fake implements MediaUploadWorker {
  @override
  void start() {}
}

class _History extends Fake implements ChatHistorySync {
  @override
  Future<void> start() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('restart_edits_hive_').path));

  late AppDatabase db;
  late _Outbox outbox;

  setUp(() async {
    MessageEditor.resetForTest();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    outbox = _Outbox();
    await di.reset();
    di.registerSingleton<OutboxDao>(db.outboxDao);
    di.registerSingleton<OutboxWorker>(outbox);
    di.registerSingleton<MediaUploadWorker>(_Uploads());
    di.registerSingleton<ChatHistorySync>(_History());
  });

  tearDown(() async {
    await di.reset();
    await db.close();
  });

  test('an edit that waited in the outbox is known to the menu before the outbox starts to send', () async {
    await db.outboxDao.enqueue(OutboxCompanion(
      opType: const drift.Value(OutboxOpType.edit),
      clientKey: const drift.Value('e1'),
      roomId: const drift.Value(1),
      payloadJson: drift.Value('{"__shown":{"id":700},"message":"first edit"}'),
      createdAt: const drift.Value(1),
    ));

    startChatWorkersForTest();
    for (var i = 0; i < 50 && outbox.messageWasClosedWhenItStarted == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(outbox.messageWasClosedWhenItStarted, isTrue, reason: 'the outbox started with the message already closed to a second edit');
    expect(MessageEditor.isSaving(700), isTrue);
  });

  test('an edit whose saved row is broken does not hide the ones after it: the good one is still closed to a second edit', () async {
    for (final row in [('e1', 'this is not json at all'), ('e2', '{"__shown":{"id":701},"message":"second edit"}')]) {
      await db.outboxDao.enqueue(OutboxCompanion(
        opType: const drift.Value(OutboxOpType.edit),
        clientKey: drift.Value(row.$1),
        roomId: const drift.Value(1),
        payloadJson: drift.Value(row.$2),
        createdAt: const drift.Value(1),
      ));
    }

    startChatWorkersForTest();
    for (var i = 0; i < 50 && outbox.messageWasClosedWhenItStarted == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(MessageEditor.isSaving(701), isTrue, reason: 'the row after the broken one was read');
    expect(outbox.messageWasClosedWhenItStarted, isFalse, reason: 'the outbox still started (700 is not in the rows)');
  });

  test('with nothing waiting the outbox still starts', () async {
    startChatWorkersForTest();
    for (var i = 0; i < 50 && outbox.messageWasClosedWhenItStarted == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(outbox.messageWasClosedWhenItStarted, isFalse);
  });
}
