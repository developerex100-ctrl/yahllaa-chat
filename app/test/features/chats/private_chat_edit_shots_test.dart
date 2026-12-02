// test_feature: isolate
// Not a regression test: a SCREENSHOT TOOL for editing a message of the private chat (the menu with Edit, the sheet, the conversation
// after the edit with "Edited" on my message and on the other person's) on the real page, with real fonts. Does nothing unless
// DM_EDIT_SHOTS is set to the folder the pictures go to; CHAT_I18N_ROOT (the server's Modules folder) makes it draw the real Arabic.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/messages_dao.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/domain/entities/user_status_entity.dart';
import 'package:general/src/features/messages/domain/usecases/close_chat_uc.dart';
import 'package:general/src/features/messages/domain/usecases/online_user_uc.dart';
import 'package:general/src/features/messages/messages.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/fetch_messages/fetch_messages_bloc.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

import '../../support/shot_arabic.dart';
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

class _Dio extends Fake implements DioFactory {
  /// While set, the server has not answered: the edit already shows on the row (the shot "instant" is taken in this moment).
  static Completer<void>? hold;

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
    await hold?.future;
    final sent = data as Map<String, dynamic>;
    return Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {
      'data': {'id': sent['message_id'], 'message': sent['message'], 'edited_at': DateTime.now().toUtc().toIso8601String(), 'link_preview': null},
    });
  }
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

const _serverRoom = 55;
const _peer = 11;
const _me = 100;

void main() {
  final out = Platform.environment['DM_EDIT_SHOTS'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();
  final ar = shotArabicRoot != null;
  final suffix = ar ? '_ar' : '';
  late Directory hiveDir;

  setUpAll(() async {
    if (!enabled) return;
    await initializeDateFormatting('en');
    hiveDir = Directory.systemTemp.createTempSync('dm_edit_shots_hive_');
    Hive.init('${hiveDir.path}/hive');
    await Hive.openBox(KeysManager.USER_BOX);
    if (ar) await useRealArabic(shotArabicRoot!);
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  tearDownAll(() async {
    if (!enabled) return;
    await Hive.close();
    try {
      hiveDir.deleteSync(recursive: true);
    } on FileSystemException {}
  });

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> save(WidgetTester tester, GlobalKey key, String name) async {
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2.75);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    final tag = look == ThemeChoice.dark ? 'dark' : 'light';

    testWidgets('shots $tag', (tester) async {
      if (!enabled) return;
      AppThemeMode.setForTest(look);
      addTearDown(() => AppThemeMode.setForTest(null));
      final shadowsWere = debugDisableShadows;
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = shadowsWere);
      final peerSays = ar ? 'صباح الخير، هتيجي النهارده؟' : 'Good morning, are you coming today?';
      final iSay = ar ? 'آه، هوصل الساعة ٥' : 'Yes, I will be there at five';
      final iSayNow = ar ? 'آه، هوصل الساعة ٦' : 'Yes, I will be there at six';
      final peerSaysLater = ar ? 'تمام، هستناك عند الباب' : 'Great, I will wait at the door';
      final peerSaysNow = ar ? 'تمام، هستناك عند البوابة' : 'Great, I will wait at the gate';
      final name = ar ? 'سارة' : 'Sara';

      late AppDatabase db;
      late RealtimeClient client;
      late FetchMessagesBloc bloc;

      Future<void> say(int seq, int by, String body, int ageMinutes) => db.messagesDao.insertPending(MessagesCompanion(
            clientKey: drift.Value('k$seq'),
            serverMessageId: drift.Value(2000 + seq),
            serverSeq: drift.Value(seq),
            roomId: const drift.Value(1),
            senderId: drift.Value(by),
            kind: const drift.Value(MessageKind.user),
            type: const drift.Value(MessageContentType.text),
            body: drift.Value(body),
            createdAtClient: drift.Value(DateTime.now().subtract(Duration(minutes: ageMinutes)).millisecondsSinceEpoch),
            serverCreatedAt: drift.Value(DateTime.now().subtract(Duration(minutes: ageMinutes)).millisecondsSinceEpoch),
            state: const drift.Value(MessageState.read),
          ));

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
        final repo = ChatRepository(
          roomsDao: db.roomsDao,
          messagesDao: db.messagesDao,
          outboxDao: db.outboxDao,
          mediaUploadsDao: db.mediaUploadsDao,
          syncEngine: engine,
          currentUserId: () => _me,
        );
        client = RealtimeClient(messagesDao: db.messagesDao, roomsDao: db.roomsDao, syncStateDao: db.syncStateDao, syncEngine: engine);
        MyDataModel.fromJson(const {'id': _me});
        bloc = FetchMessagesBloc(_NoClose(), repo, client);
        di.registerSingleton<DioFactory>(_Dio());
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
        await say(1, _peer, peerSays, 12);
        await say(2, _me, iSay, 9);
        await say(3, _peer, peerSaysLater, 4);
      });
      addTearDown(() => tester.runAsync(() async {
            await bloc.close();
            await client.dispose();
            RealtimeLinks.clear();
            MyDataModel.getInstance().clearInstance();
            await GetIt.instance.reset();
            await db.close();
          }));

      tester.view.physicalSize = const Size(400, 900) * 2.75;
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: const Size(400, 900),
          builder: (_, __) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: LightTheme.theme,
            builder: (ctx, w) => Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr, child: w!),
            home: MessagesPage(
              params: MessagesParameter(name: name, image: '', userId: '$_peer', conversationId: _serverRoom, hasColorName: false),
            ),
          ),
        ),
      ));
      await pumpUntil(tester, () => find.text(iSay).evaluate().isNotEmpty);
      await settle(tester);

      await tester.longPress(find.text(iSay));
      await settle(tester);
      await save(tester, key, 'dm_edit_menu$suffix' '_$tag');

      await tester.tap(find.text(ChatStrings.editAction.tr()));
      await settle(tester);
      await save(tester, key, 'dm_edit_sheet$suffix' '_$tag');

      await tester.enterText(find.byKey(const ValueKey('message_edit_field')), iSayNow);
      await tester.pump(const Duration(milliseconds: 200));
      _Dio.hold = Completer<void>();
      addTearDown(() => _Dio.hold = null);
      await tester.tap(find.byKey(const ValueKey('message_edit_save')));
      await pumpUntil(tester, () => find.text(iSayNow).evaluate().isNotEmpty);
      await settle(tester);
      await save(tester, key, 'dm_edit_instant$suffix' '_$tag');
      _Dio.hold!.complete();
      await settle(tester);

      client.debugRouteOutsideRoomPublication(utf8.encode(jsonEncode({
        'event': 'message-edited',
        'payload': {'message_id': 2003, 'server_room_id': _serverRoom, 'message': peerSaysNow, 'edited_at': DateTime.now().toUtc().toIso8601String(), 'link_preview': null},
      })));
      await pumpUntil(tester, () => find.text(peerSaysNow).evaluate().isNotEmpty);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      await save(tester, key, 'dm_edited$suffix' '_$tag');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      debugDisableShadows = shadowsWere;
    });
  }
}
