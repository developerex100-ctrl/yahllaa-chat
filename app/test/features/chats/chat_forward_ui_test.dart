// test_feature: isolate
// The forward screen: tick one or more conversations, send, and each gets a queued copy; a channel I cannot post to is not offered;
// a message sent on says "Forwarded".

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:general/src/core/ui/app_button.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/presentation/share/forward_sheet.dart';
import 'package:general/src/features/messages/messages.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:get_it/get_it.dart';

import 'support/fake_realtime_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    di.registerSingleton<RoomsDao>(db.roomsDao);
    di.registerSingleton<ChatRepository>(ChatRepository(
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
      currentUserId: () => 100,
    ));
  });

  tearDown(() async {
    await GetIt.instance.reset();
  });

  Future<BuildContext> pump(WidgetTester tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Builder(builder: (c) {
          ctx = c;
          return const Scaffold();
        }),
      ),
    ));
    return ctx;
  }

  test('sending to two conversations queues one copy for each; a channel I only read and a missing peer are skipped', () async {
    final repo = di<ChatRepository>();
    final a = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, peerUserId: const Value(11), serverRoomId: const Value(11)));
    final b = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.group, groupId: const Value(4), serverRoomId: const Value(12)));
    final reader = await db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: RoomType.channel, groupId: const Value(5), myRole: const Value('member'), serverRoomId: const Value(50)));
    final admin = await db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: RoomType.channel, groupId: const Value(6), myRole: const Value('admin'), serverRoomId: const Value(51)));
    final source = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(99)));
    await db.messagesDao.insertPending(MessagesCompanion(
      clientKey: const Value('src'),
      serverMessageId: const Value(7),
      roomId: Value(source),
      senderId: const Value(3),
      kind: const Value(MessageKind.user),
      type: const Value(MessageContentType.text),
      body: const Value('hello'),
      createdAtClient: const Value(1),
      state: const Value(MessageState.sent),
    ));
    final all = [for (final id in [a, b, reader, admin]) (await db.roomsDao.findByLocalId(id))!];

    expect(all.map(canForwardTo), [true, true, false, true]);
    final queued = await forwardMessages(repo, [7], all);

    expect(queued, 3);
    final ops = await db.outboxDao.select(db.outboxDao.outbox).get();
    expect(ops, hasLength(3));
    expect(ops.every((o) => o.payloadJson.contains('"forward_of":7')), isTrue);
    expect(ops.where((o) => o.payloadJson.contains('/groups/')), hasLength(1));
    expect(ops.where((o) => o.payloadJson.contains('/channels/')), hasLength(1));
    await db.close();
  });

  testWidgets('a forwarded message says Forwarded over its content, and a plain one does not', (tester) async {
    final plain = ForwardedAndReply.of(entity: const MessagesEntity(), mine: false);
    expect(plain, isNull);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Builder(builder: (_) => ForwardedAndReply.of(entity: const MessagesEntity(forwarded: true), mine: false)!))),
    ));
    expect(find.byKey(const ValueKey('forwarded_label')), findsOneWidget);
  });

  Future<int> addDm(int peer, String title) => db.roomsDao.insertRoom(
      RoomsCompanion.insert(type: RoomType.dm, peerUserId: Value(peer), serverRoomId: Value(peer), title: Value(title)));

  Future<void> openSheet(WidgetTester tester, ChatRepository repo) async {
    di.unregister<ChatRepository>();
    di.registerSingleton<ChatRepository>(repo);
    final ctx = await pump(tester);
    ChatForwardSheet.show(ctx, [7]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a forward that queued nothing (the message is not saved here) says so and keeps the sheet open', (tester) async {
    await tester.runAsync(() async => addDm(11, 'Aya'));
    await openSheet(tester, di<ChatRepository>());
    await tester.tap(find.byKey(const ValueKey('forward_row_1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('forward_send')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();

    expect(find.byKey(const ValueKey('forward_send')), findsOneWidget, reason: 'the sheet stays open');
    expect(tester.widget<AppButton>(find.byKey(const ValueKey('forward_send'))).isLoading, isFalse);
    expect(find.text('Something went wrong, please try again'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a forward that throws does not leave the send button frozen', (tester) async {
    await tester.runAsync(() async => addDm(11, 'Aya'));
    await openSheet(tester, _ThrowingRepo());
    await tester.tap(find.byKey(const ValueKey('forward_row_1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('forward_send')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();

    expect(tester.widget<AppButton>(find.byKey(const ValueKey('forward_send'))).isLoading, isFalse);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('the search covers every conversation, not the first 40', () async {
    for (var i = 1; i <= 60; i++) {
      await addDm(100 + i, 'Chat $i');
    }
    final rooms = await db.roomsDao.watchRoomsWithLast().first;
    expect(forwardableRooms(rooms, ''), hasLength(60));
    expect(forwardableRooms(rooms, 'chat 57').map((r) => r.room.title), ['Chat 57']);
    expect(forwardableRooms(rooms, 'nobody'), isEmpty);
    await db.close();
  });
}

class _ThrowingRepo extends Fake implements ChatRepository {
  @override
  Future<SentMessage?> forward({
    required int sourceServerMessageId,
    required int roomLocalId,
    int? peerUserId,
    String? sendPath,
    String? clientKey,
  }) async =>
      throw StateError('boom');
}
