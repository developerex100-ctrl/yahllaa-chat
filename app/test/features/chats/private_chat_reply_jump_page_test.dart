// test_feature: isolate
// The private chat page itself: tapping the card of a reply takes the list to the original message (older than what was loaded, so the
// bloc brings pages in first) and marks it; a card whose original is not in the chat tells so. Real MessagesPage, real bloc, real
// repository on an in-memory database; the page's blocs come from di like in the app.

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/domain/usecases/close_chat_uc.dart';
import 'package:general/src/features/messages/domain/entities/user_status_entity.dart';
import 'package:general/src/features/messages/domain/usecases/online_user_uc.dart';
import 'package:general/src/features/messages/messages.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/fetch_messages/fetch_messages_bloc.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/conversation_jump.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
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

/// Older pages arrive a little after the tap (a slow disk), so a frame is drawn between two pages: the page must not start walking
/// to the message before it is loaded.
class _SlowRepo extends ChatRepository {
  _SlowRepo({
    required super.roomsDao,
    required super.messagesDao,
    required super.outboxDao,
    required super.mediaUploadsDao,
    required super.syncEngine,
    required super.currentUserId,
  });

  @override
  Future<List<Message>> olderPage({required int roomLocalId, required int beforeServerSeq, int limit = 50}) async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    return super.olderPage(roomLocalId: roomLocalId, beforeServerSeq: beforeServerSeq, limit: limit);
  }
}

const _serverRoom = 55;
const _peer = 11;
const _total = 170;
const _repliedSeq = 10;

int _idOfSeq(int seq) => 1000 + seq;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late RealtimeClient client;
  late FetchMessagesBloc bloc;

  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('private_jump_hive_').path);
  });

  Future<void> seed({required int replyTo}) async {
    final localId = await db.roomsDao.insertRoom(RoomsCompanion.insert(
      type: RoomType.dm,
      serverRoomId: const drift.Value(_serverRoom),
      peerUserId: const drift.Value(_peer),
    ));
    final now = DateTime.now().millisecondsSinceEpoch;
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
        createdAtClient: drift.Value(now - (_total - seq) * 1000),
        state: const drift.Value(MessageState.sent),
        replyPreviewJson: seq == _total
            ? drift.Value(jsonEncode({'messageId': replyTo, 'messageUserId': _peer, 'message': 'the quoted text', 'messageType': 'text'}))
            : const drift.Value.absent(),
      ));
    }
  }

  Future<void> openPage(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(
        home: MessagesPage(
          params: MessagesParameter(name: 'Sara', image: '', userId: '$_peer', conversationId: _serverRoom, hasColorName: false),
        ),
      ),
    ));
    for (var i = 0; i < 20 && find.text('body $_total').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> build(WidgetTester tester, {required int replyTo}) async {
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
      final repo = _SlowRepo(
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
      bloc = FetchMessagesBloc(_NoClose(), repo, client);
      di.registerSingleton<RoomsDao>(db.roomsDao);
      di.registerSingleton<ChatRepository>(repo);
      di.registerSingleton<RealtimeClient>(client);
      di.registerSingleton<FetchMessagesBloc>(bloc);
      di.registerSingleton<ToggleAppBarBloc>(ToggleAppBarBloc());
      di.registerSingleton<TextFieldBloc>(TextFieldBloc());
      di.registerSingleton<UserOnlineBloc>(UserOnlineBloc(_NoOnline()));
      di.registerSingleton<SendMessagesBloc>(SendMessagesBloc(repo));
      await seed(replyTo: replyTo);
    });
    addTearDown(() => tester.runAsync(() async {
          await bloc.close();
          await client.dispose();
          RealtimeLinks.clear();
          MyDataModel.getInstance().clearInstance();
          await GetIt.instance.reset();
          await db.close();
        }));
    await openPage(tester);
  }

  testWidgets('the reply card of the newest message takes the list to the older original and marks it', (tester) async {
    await build(tester, replyTo: _idOfSeq(_repliedSeq));
    expect(find.text('body $_total'), findsOneWidget);
    expect(find.text('body $_repliedSeq'), findsNothing, reason: 'the original is older than the loaded page');

    await tester.tap(find.byKey(const ValueKey('conversation_reply')));
    await pumpUntil(tester, () => find.text('body $_repliedSeq').evaluate().isNotEmpty && _marked(tester, _idOfSeq(_repliedSeq)));

    expect(find.text('body $_repliedSeq'), findsOneWidget, reason: 'the list moved to the original');
    final top = tester.getTopLeft(find.text('body $_repliedSeq')).dy;
    expect(top, greaterThan(0));
    expect(top, lessThan(900));
    expect(_marked(tester, _idOfSeq(_repliedSeq)), isTrue, reason: 'the original carries the highlight');
    expect(_marked(tester, _idOfSeq(_repliedSeq + 1)), isFalse, reason: 'and only it');
    expect(bloc.state.jumpMissed, isFalse);

    await tester.pump(const Duration(seconds: 4));
    expect(_marked(tester, _idOfSeq(_repliedSeq)), isFalse, reason: 'the mark goes away by itself');
    expect(bloc.state.messageIdToMove, isNull, reason: 'and the target is cleared');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a reply card whose original is not in the chat tells so and moves nothing', (tester) async {
    await build(tester, replyTo: 987654);
    final before = bloc.state.scrollController.position.pixels;

    await tester.tap(find.byKey(const ValueKey('conversation_reply')));
    await pumpUntil(tester, () => find.text(ChatStrings.messageNotFound.tr()).evaluate().isNotEmpty);

    expect(find.text(ChatStrings.messageNotFound.tr()), findsOneWidget);
    expect(bloc.state.scrollController.position.pixels, before);
    await tester.pump(const Duration(seconds: 6));
    expect(bloc.state.messageIdToMove, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a message arriving while the page is walking to the original does not restart the walk or say it was not found', (tester) async {
    await build(tester, replyTo: _idOfSeq(_repliedSeq));
    await tester.tap(find.byKey(const ValueKey('conversation_reply')));
    await pumpUntil(tester, () => find.text('body $_repliedSeq').evaluate().isNotEmpty);
    expect(find.text('body $_repliedSeq'), findsOneWidget, reason: 'the walk is under way: the original is drawn, the scroll to it is not over');

    await tester.runAsync(() async {
      await db.messagesDao.insertPending(MessagesCompanion(
        clientKey: const drift.Value('late'),
        serverMessageId: const drift.Value(5000),
        serverSeq: const drift.Value(_total + 1),
        roomId: const drift.Value(1),
        senderId: const drift.Value(_peer),
        kind: const drift.Value(MessageKind.user),
        type: const drift.Value(MessageContentType.text),
        body: const drift.Value('late one'),
        createdAtClient: drift.Value(DateTime.now().millisecondsSinceEpoch),
        state: const drift.Value(MessageState.sent),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump(const Duration(milliseconds: 50));
    await pumpUntil(tester, () => _marked(tester, _idOfSeq(_repliedSeq)));

    expect(find.text(ChatStrings.messageNotFound.tr()), findsNothing);
    expect(_marked(tester, _idOfSeq(_repliedSeq)), isTrue);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}

bool _marked(WidgetTester tester, int messageId) {
  final holders = find.byWidgetPredicate((w) => w is JumpHighlight && w.messageId == messageId);
  if (holders.evaluate().isEmpty) return false;
  final box = tester.widget<AnimatedContainer>(find.descendant(of: holders.first, matching: find.byType(AnimatedContainer)).first);
  final color = (box.decoration as BoxDecoration?)?.color;
  return color != null && color.a > 0.1;
}
