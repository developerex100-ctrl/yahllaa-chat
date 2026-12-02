// test_feature: isolate
// The private chat page when its conversation could not be read: the failed panel is pullable, and the pull circle stays until the
// conversation has been read again (the button of the panel is gone; pulling down is how it is refreshed). Real MessagesPage, real bloc.

import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/messages/messages.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

import '../chats/support/fake_realtime_http.dart';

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

class _FlakyRepo extends ChatRepository {
  _FlakyRepo({
    required super.roomsDao,
    required super.messagesDao,
    required super.outboxDao,
    required super.mediaUploadsDao,
    required super.syncEngine,
    required super.currentUserId,
  });

  bool failing = true;
  Completer<void>? hold;
  int reads = 0;

  @override
  Future<int> ensureDmRoom({required int serverRoomId, int? peerUserId, String? title, String? avatarUrl}) async {
    reads++;
    if (failing) throw StateError('offline');
    await hold?.future;
    return super.ensureDmRoom(serverRoomId: serverRoomId, peerUserId: peerUserId, title: title, avatarUrl: avatarUrl);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late RealtimeClient client;
  late FetchMessagesBloc bloc;
  late _FlakyRepo repo;

  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('private_pull_hive_').path);
  });

  Future<void> boot(WidgetTester tester) async {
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
      repo = _FlakyRepo(
        roomsDao: db.roomsDao,
        messagesDao: db.messagesDao,
        outboxDao: db.outboxDao,
        mediaUploadsDao: db.mediaUploadsDao,
        syncEngine: engine,
        currentUserId: () => 100,
      );
      client = RealtimeClient(messagesDao: db.messagesDao, roomsDao: db.roomsDao, syncStateDao: db.syncStateDao, syncEngine: engine);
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
    });
    addTearDown(() => tester.runAsync(() async {
          await bloc.close();
          await client.dispose();
          RealtimeLinks.clear();
          MyDataModel.getInstance().clearInstance();
          await GetIt.instance.reset();
          await db.close();
        }));

    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(
        home: MessagesPage(params: MessagesParameter(name: 'Sara', image: '', userId: '11', conversationId: 55, hasColorName: false)),
      ),
    ));
    for (var i = 0; i < 10 && find.byType(AppErrorView).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(AppErrorView), findsOneWidget, reason: 'the read failed: the failed panel is drawn');
  }

  testWidgets('a pull on the failed conversation reads it again, and the circle stays until that read is over', (tester) async {
    await boot(tester);
    final before = repo.reads;

    repo.failing = false;
    repo.hold = Completer<void>();
    await tester.drag(find.byType(AppErrorView), const Offset(0, 400));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 2));

    expect(repo.reads, greaterThan(before), reason: 'the pull read the conversation again');
    expect(find.byType(RefreshProgressIndicator), findsOneWidget, reason: 'the read is not over: the circle stays');

    repo.hold!.complete();
    for (var i = 0; i < 20 && find.byType(AppErrorView).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AppErrorView), findsNothing, reason: 'the conversation came back');
    expect(find.byType(RefreshProgressIndicator), findsNothing, reason: 'and the circle went with the read');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the try again button of the failed panel reads the conversation again', (tester) async {
    await boot(tester);
    final before = repo.reads;

    repo.failing = false;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    for (var i = 0; i < 20 && find.byType(AppErrorView).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(repo.reads, greaterThan(before), reason: 'the tap read the conversation again');
    expect(find.byType(AppErrorView), findsNothing, reason: 'the conversation came back');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
