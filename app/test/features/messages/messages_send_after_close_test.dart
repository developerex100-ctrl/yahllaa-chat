// test_feature: isolate
// A send pressed in the private chat and then the page closed before the send finished (Crashlytics, Tego: "Null check operator
// used on a null value" in _SendMessageFieldBodyState). The typed text waits on the network check and the voice on the recorder
// stopping; the page is popped while they wait. Nothing may touch the gone page, and the message still goes, with its reply.

import 'dart:async';
import 'dart:io';

import 'package:audio_waveforms/audio_waveforms.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/features/chats/common/link_preview.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/realtime_client.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/link_preview_service.dart';
import 'package:general/src/features/chats/presentation/link_preview_widgets.dart';
import 'package:general/src/features/messages/messages.dart';
import 'package:general/src/features/messages/messages_connectivity.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:permission_handler/permission_handler.dart';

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

class _NoDio implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Every link has a card, answered at once.
class _Cards extends LinkPreviewService {
  _Cards() : super(_NoDio());

  @override
  Future<LinkPreview?> preview(String url) async => LinkPreview(url: url, title: 'Example');
}

/// Keeps what the page hands over; with [forward] the real bloc handles it too (its states reach every open page).
class _SpySend extends SendMessagesBloc {
  _SpySend(super.repo);

  final sent = <SendMessagesEvent>[];
  bool forward = false;

  @override
  void add(BaseSendMessagesEvent event) {
    if (event is SendMessagesEvent) sent.add(event);
    if (forward) super.add(event);
  }
}

/// Writes a real file on record, and its stop waits for the test (the page is closed meanwhile).
class _SlowStopRecorder extends RecorderController {
  Completer<void>? stopping;

  @override
  Future<void> record({
    String? path,
    AndroidEncoder? androidEncoder,
    AndroidOutputFormat? androidOutputFormat,
    IosEncoder? iosEncoder,
    int? sampleRate,
    int? bitRate,
    int? linearPCMBitDepth,
    bool linearPCMIsBigEndian = false,
    bool linearPCMIsFloat = false,
  }) async {
    if (path != null) File(path).writeAsBytesSync(List.filled(64, 1));
  }

  @override
  Future<String?> stop([bool callReset = true]) async {
    await stopping?.future;
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late RealtimeClient client;
  late FetchMessagesBloc bloc;
  late _SpySend send;
  late TextFieldBloc recorder;
  late _SlowStopRecorder native;
  late ToggleAppBarBloc appBar;
  late Directory voices;
  final nav = GlobalKey<NavigatorState>();
  var clock = DateTime(2026, 11, 21, 12);

  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('send_after_close_hive_').path);
  });

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> openChat(WidgetTester tester, String userId, int roomId) async {
    unawaited(nav.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => MessagesPage(
        params: MessagesParameter(name: 'Sara', image: '', userId: userId, conversationId: roomId, hasColorName: false),
      ),
    )));
    await settle(tester);
    expect(find.byKey(const ValueKey('composer_mic_slot')), findsOneWidget, reason: 'the private chat composer is drawn');
  }

  Future<void> open(WidgetTester tester) async {
    await tester.runAsync(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      voices = Directory.systemTemp.createTempSync('send_after_close_voice_');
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
        currentUserId: () => 100,
      );
      client = RealtimeClient(messagesDao: db.messagesDao, roomsDao: db.roomsDao, syncStateDao: db.syncStateDao, syncEngine: engine);
      MyDataModel.fromJson(const {'id': 100});
      bloc = FetchMessagesBloc(_NoClose(), repo, client);
      send = _SpySend(repo);
      native = _SlowStopRecorder();
      recorder = TextFieldBloc(
        recorderFactory: () => native,
        micStatus: () async => PermissionStatus.granted,
        micAsk: () async => PermissionStatus.granted,
        tempDir: () async => voices,
        now: () => clock,
      );
      appBar = ToggleAppBarBloc();
      di.registerSingleton<RoomsDao>(db.roomsDao);
      di.registerSingleton<ChatRepository>(repo);
      di.registerSingleton<RealtimeClient>(client);
      di.registerSingleton<FetchMessagesBloc>(bloc);
      di.registerSingleton<ToggleAppBarBloc>(appBar);
      di.registerSingleton<TextFieldBloc>(recorder);
      di.registerSingleton<UserOnlineBloc>(UserOnlineBloc(_NoOnline()));
      di.registerSingleton<SendMessagesBloc>(send);
      di.registerSingleton<LinkPreviewService>(_Cards());
    });
    addTearDown(() => tester.runAsync(() async {
          await bloc.close();
          await client.dispose();
          RealtimeLinks.clear();
          MyDataModel.getInstance().clearInstance();
          await GetIt.instance.reset();
          await db.close();
          voices.deleteSync(recursive: true);
        }));

    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(navigatorKey: nav, home: const SizedBox()),
    ));
    await openChat(tester, '11', 55);
  }

  /// The reply the person picked before pressing send; closing the page clears it from the app bar.
  void quote([String id = '777']) =>
      appBar.add(SelectedMessagesEvent(messageId: id, senderId: '11', message: 'the quoted text', messageType: 'text'));

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester, 3);
  }

  /// The network check of the next send waits for the test.
  Completer<List<InternetAddress>> holdNetwork() {
    final answer = Completer<List<InternetAddress>>();
    internetLookup = (_) => answer.future;
    addTearDown(() => internetLookup = InternetAddress.lookup);
    return answer;
  }

  String field(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).controller!.text;

  Future<void> closePage(WidgetTester tester) async {
    nav.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MessagesPage), findsNothing, reason: 'the page is gone before the send finished');
  }

  /// Presses send on [text] with the network check held, closes the page, then lets the check answer [online].
  Future<void> sendThenClose(WidgetTester tester, String text, {required bool online}) async {
    final answer = holdNetwork();
    await open(tester);
    quote();
    await tester.pump();
    await type(tester, text);
    await tester.tap(find.byKey(const ValueKey('composer_send')));
    await tester.pump();
    expect(send.sent, isEmpty, reason: 'the network check is still running');

    await closePage(tester);
    online ? answer.complete([InternetAddress.loopbackIPv4]) : answer.completeError(const SocketException('no network'));
    await settle(tester);
  }

  testWidgets('typed text: the page closes during the network check; nothing touches it and the text goes with its reply', (tester) async {
    await sendThenClose(tester, 'hello after close', online: true);

    expect(tester.takeException(), isNull, reason: 'the gone page (its text box, its link card) is never touched');
    expect(send.sent.single.message, 'hello after close', reason: 'the text still goes');
    expect(send.sent.single.messageId, '777', reason: 'with the reply it had when send was pressed');
  });

  testWidgets('typed link: the page closes during the network check; the card shown when send was pressed goes with it', (tester) async {
    await sendThenClose(tester, 'see https://example.com/a', online: true);

    expect(tester.takeException(), isNull, reason: 'the link card of the gone composer is read, not reset');
    expect(send.sent.single.message, 'see https://example.com/a');
    expect(send.sent.single.linkPreview?.title, 'Example', reason: 'the card is not lost because the page closed');
  });

  testWidgets('typed text with no network: the page closed during the check, no toast is drawn on it (the Crashlytics crash)', (tester) async {
    await sendThenClose(tester, 'hello offline', online: false);

    expect(tester.takeException(), isNull, reason: 'the toast never reads the context of the gone page');
    expect(send.sent, isEmpty, reason: 'no network: nothing is sent, as before');
  });

  testWidgets('a double press during the network check sends the message once (the box empties at the first press)', (tester) async {
    final answer = holdNetwork();
    await open(tester);
    await type(tester, 'hi twice');
    await tester.tap(find.byKey(const ValueKey('composer_send')));
    await tester.tap(find.byKey(const ValueKey('composer_send')));
    await tester.pump();
    final boxAtPress = field(tester);

    answer.complete([InternetAddress.loopbackIPv4]);
    await settle(tester);
    expect(send.sent.map((e) => e.message), ['hi twice'], reason: 'one message, not two');
    expect(boxAtPress, isEmpty, reason: 'the box empties at the press, before the network answers');
  });

  testWidgets('a send with the page open: the link card goes with it, the card and the reply bar close', (tester) async {
    final answer = holdNetwork();
    await open(tester);
    send.forward = true;
    quote();
    await type(tester, 'see https://example.com/b');
    final draftCard = find.descendant(of: find.byType(ChatLinkPreviewBar), matching: find.text('Example'));
    expect(draftCard, findsOneWidget, reason: 'the card is shown above the box');

    await tester.tap(find.byKey(const ValueKey('composer_send')));
    answer.complete([InternetAddress.loopbackIPv4]);
    await settle(tester);

    expect(send.sent.single.linkPreview?.title, 'Example');
    expect(send.sent.single.messageId, '777');
    expect(draftCard, findsNothing, reason: 'the card above the box is reset with the send');
    expect(field(tester), isEmpty);
    expect(appBar.state.replay, isNull, reason: 'the reply bar of this chat closes with its send');
  });

  testWidgets('a lookup that answers no address is no network: nothing goes and the text comes back to the box', (tester) async {
    final answer = holdNetwork();
    await open(tester);
    await type(tester, 'hello empty lookup');
    await tester.tap(find.byKey(const ValueKey('composer_send')));
    answer.complete(const []);
    await settle(tester);

    expect(tester.takeException(), isNull, reason: 'an empty answer is false, not a null in an if');
    expect(send.sent, isEmpty);
    expect(field(tester), 'hello empty lookup', reason: 'the typed text is not lost');
  });

  testWidgets('a removed card stays removed when the text comes back for no network, and the next send says so', (tester) async {
    var answer = holdNetwork();
    await open(tester);
    await type(tester, 'see https://example.com/c');
    tester.widget<AppLinkPreviewBar>(find.byType(AppLinkPreviewBar)).onClose();
    await tester.pump();
    expect(find.byType(AppLinkPreviewBar), findsNothing, reason: 'the person removed the card');

    await tester.tap(find.byKey(const ValueKey('composer_send')));
    answer.completeError(const SocketException('no network'));
    await settle(tester);
    expect(field(tester), 'see https://example.com/c', reason: 'the text came back');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(AppLinkPreviewBar), findsNothing, reason: 'and the removed card did not come back with it');

    answer = holdNetwork();
    await tester.tap(find.byKey(const ValueKey('composer_send')));
    answer.complete([InternetAddress.loopbackIPv4]);
    await settle(tester);
    expect(send.sent.single.noLinkPreview, isTrue, reason: 'the server is told the card was removed');
    expect(send.sent.single.linkPreview, isNull);
  });

  testWidgets('a card shown when the send failed for no network is back at once with the text', (tester) async {
    final answer = holdNetwork();
    await open(tester);
    await type(tester, 'see https://example.com/d');
    expect(find.byType(AppLinkPreviewBar), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('composer_send')));
    await tester.pump();
    expect(find.byType(AppLinkPreviewBar), findsNothing, reason: 'taken with the press');
    answer.completeError(const SocketException('no network'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(AppLinkPreviewBar), findsOneWidget, reason: 'given back, not asked again after the typing pause');
  });

  testWidgets('what was typed during the check is kept with the text that came back for no network', (tester) async {
    final answer = holdNetwork();
    await open(tester);
    await type(tester, 'first');
    await tester.tap(find.byKey(const ValueKey('composer_send')));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'second');
    await tester.pump();

    answer.completeError(const SocketException('no network'));
    await settle(tester);
    expect(send.sent, isEmpty);
    expect(field(tester), 'first\nsecond', reason: 'neither the sent text nor what was typed meanwhile is lost');
  });

  testWidgets('a send that finishes after its page closed leaves the reply picked in the next chat alone', (tester) async {
    final answer = holdNetwork();
    await open(tester);
    send.forward = true;
    await type(tester, 'from the first chat');
    await tester.tap(find.byKey(const ValueKey('composer_send')));
    await tester.pump();
    await closePage(tester);

    await openChat(tester, '12', 56);
    quote('888');
    await tester.pump();
    answer.complete([InternetAddress.loopbackIPv4]);
    await settle(tester);

    expect(send.sent.single.userId, '11', reason: 'the first chat message went');
    expect(send.state.reqState, RequestState.loaded, reason: 'and the bloc finished sending it');
    expect(appBar.state.replay?.messageId, '888', reason: 'the reply picked in the second chat stays');
  });

  testWidgets('voice with the page open: it goes with its reply and the reply bar closes', (tester) async {
    await open(tester);
    quote();
    recorder.startRecord();
    await settle(tester, 5);
    recorder.lockRecord();
    await settle(tester, 3);
    tester.takeException();

    clock = clock.add(const Duration(seconds: 5));
    tester.widget<AppRecordLockedPanel>(find.byType(AppRecordLockedPanel)).onSend();
    await settle(tester);

    expect(send.sent.single.xFile, isNotNull);
    expect(send.sent.single.messageId, '777');
    expect(appBar.state.replay, isNull, reason: 'the reply bar of this chat closes with the voice');
  });

  testWidgets('voice: the page closes while the recorder stops; the voice still goes with its reply', (tester) async {
    await open(tester);
    quote();
    recorder.startRecord();
    await settle(tester, 5);
    recorder.lockRecord();
    await settle(tester, 3);
    expect(find.byType(AppRecordLockedPanel), findsOneWidget, reason: 'a locked recording with its send button');

    native.stopping = Completer<void>();
    clock = clock.add(const Duration(seconds: 5));
    tester.widget<AppRecordLockedPanel>(find.byType(AppRecordLockedPanel)).onSend();
    await tester.pump();

    await closePage(tester);
    // The kit recording bar overflows with the test font while it is drawn; only what happens after the stop is asked about.
    tester.takeException();
    native.stopping!.complete();
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(send.sent, hasLength(1), reason: 'the recorded voice is not dropped because the page closed');
    expect(send.sent.single.xFile, isNotNull);
    expect(send.sent.single.messageId, '777');
  });
}
