// The microphone of the chat composer, on the kit recording pieces: hold records, lift sends, slide to the start to cancel,
// slide up to lock (the panel takes over), and a cancelled touch or going to the background locks and pauses instead of
// sending or losing the recording. The recorder is a fake that answers like the native side.

import 'dart:async';
import 'dart:io';

import 'package:audio_waveforms/audio_waveforms.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/chats/common/link_preview_draft.dart';
import 'package:general/src/features/channels/presentation/channel_chat/bloc/channel_chat_bloc.dart';
import 'package:general/src/features/channels/presentation/channel_chat/view/widgets/channel_composer.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart' show MessageContentType;
import 'package:general/src/features/groups/domain/entities/group_entity.dart';
import 'package:general/src/features/groups/presentation/group_chat/bloc/group_chat_bloc.dart';
import 'package:general/src/features/groups/presentation/group_chat/view/widgets/group_composer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';

class _GroupBloc extends Bloc<GroupChatEvent, GroupChatState> implements GroupChatBloc {
  _GroupBloc() : super(const GroupChatState(group: GroupEntity(id: 1, chatRoomId: 1))) {
    on<GroupChatEvent>((e, _) => events.add(e));
  }
  final events = <GroupChatEvent>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ChannelBloc extends Bloc<ChannelChatEvent, ChannelChatState> implements ChannelChatBloc {
  _ChannelBloc() : super(const ChannelChatState(channel: ChannelEntity(id: 1, chatRoomId: 1))) {
    on<ChannelChatEvent>((e, _) => events.add(e));
  }
  final events = <ChannelChatEvent>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Recorder extends RecorderController {
  bool paused = false;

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
    paused = false;
    if (path != null) File(path).writeAsBytesSync(List.filled(64, 1));
  }

  @override
  Future<void> pause() async => paused = true;

  @override
  Future<String?> stop([bool callReset = true]) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late TextFieldBloc bloc;
  var released = 0;
  var sent = 0;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('mic_gesture');
    await di.reset();
    bloc = TextFieldBloc(
      recorderFactory: _Recorder.new,
      micStatus: () async => PermissionStatus.granted,
      micAsk: () async => PermissionStatus.granted,
      tempDir: () async => dir,
    );
    di.registerSingleton<TextFieldBloc>(bloc);
    released = 0;
    sent = 0;
  });

  tearDown(() async {
    await di.reset();
    dir.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester) {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(children: [
                const Spacer(),
                const VoiceBoxBody(),
                Center(child: chatMicButton(onRelease: () async => released++, onSend: () async => sent++)),
              ]),
            ),
          ),
        ),
      ));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump();
  }

  final mic = find.byKey(const ValueKey('composer_mic'));

  testWidgets('hold starts the recording and shows the lock pill; lift calls release (the send), nothing else', (tester) async {
    await pump(tester);
    final g = await tester.startGesture(tester.getCenter(mic));
    await settle(tester);
    expect(bloc.state.isRecording, isTrue);
    expect(find.byKey(const ValueKey('record_lock_pill')), findsOneWidget);
    expect(find.byKey(const ValueKey('record_slide_bar')), findsOneWidget, reason: 'the bar replaces the text field while holding');
    await g.up();
    await settle(tester);
    expect(released, 1);
  });

  testWidgets('a tap too short says "hold to record" in a bubble right above the microphone, then goes away', (tester) async {
    await pump(tester);
    final g = await tester.startGesture(tester.getCenter(mic));
    await settle(tester);
    await g.up();
    await tester.runAsync(() => bloc.finishRecord());
    await settle(tester);
    final hint = find.byKey(const ValueKey('mic_hint'));
    expect(hint, findsOneWidget);
    expect(tester.getBottomLeft(hint).dy, lessThanOrEqualTo(tester.getTopLeft(mic).dy), reason: 'above the button, not at the top of the screen');
    expect(tester.getTopLeft(mic).dy - tester.getBottomLeft(hint).dy, lessThan(40), reason: 'right above it');
    await tester.pump(const Duration(seconds: 4));
    expect(hint, findsNothing);
  });

  testWidgets('slide toward the start cancels and deletes: no release, not recording', (tester) async {
    await pump(tester);
    final g = await tester.startGesture(tester.getCenter(mic));
    await settle(tester);
    await g.moveBy(const Offset(-120, 0));
    await settle(tester);
    expect(bloc.state.isRecording, isFalse);
    await g.up();
    await settle(tester);
    expect(released, 0);
    expect(dir.listSync(), isEmpty, reason: 'the cancelled file is deleted');
  });

  testWidgets('slide up locks: the kit panel shows delete, pause and send; lifting does not send; send sends once', (tester) async {
    await pump(tester);
    final g = await tester.startGesture(tester.getCenter(mic));
    await settle(tester);
    await g.moveBy(const Offset(0, -90));
    await settle(tester);
    expect(bloc.state.isLocked, isTrue);
    await g.up();
    await settle(tester);
    expect(released, 0);
    expect(find.byKey(const ValueKey('record_locked_panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('record_delete')), findsOneWidget);
    expect(find.byKey(const ValueKey('record_toggle')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('record_toggle')));
    await settle(tester);
    expect(bloc.state.isPaused, isTrue);
    await tester.tap(find.byKey(const ValueKey('record_send')));
    await settle(tester);
    expect(sent, 1);
  });

  testWidgets('the app going to the background while holding locks and pauses: nothing is sent, nothing is lost', (tester) async {
    await pump(tester);
    final g = await tester.startGesture(tester.getCenter(mic));
    await settle(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(tester);
    expect(bloc.state.isRecording, isTrue);
    expect(bloc.state.isLocked, isTrue);
    expect(bloc.state.isPaused, isTrue);
    await g.up();
    await settle(tester);
    expect(released, 0);
    expect(bloc.state.voice!.existsSync(), isTrue);
  });

  testWidgets('a cancelled touch (a call, a system gesture) while holding also keeps the recording locked and paused', (tester) async {
    await pump(tester);
    final g = await tester.startGesture(tester.getCenter(mic));
    await settle(tester);
    await g.cancel();
    await settle(tester);
    expect(bloc.state.isLocked, isTrue);
    expect(bloc.state.isPaused, isTrue);
    expect(released, 0);
  });

  Future<void> lockedRecording(WidgetTester tester) async {
    bloc.startRecord();
    await settle(tester);
    bloc.lockRecord();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1400)));
    await tester.pump();
    expect(bloc.state.isLocked, isTrue);
    expect(find.byKey(const ValueKey('record_send')), findsOneWidget);
  }

  Future<void> pumpComposer(WidgetTester tester, Widget composer) {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Directionality(textDirection: TextDirection.ltr, child: Column(children: [const Spacer(), composer])))),
    ));
  }

  testWidgets('private, group and channel: the send of the locked panel finishes the recording and sends the voice, never the text path', (tester) async {
    var typedSends = 0;
    final group = _GroupBloc();
    await pumpComposer(tester, GroupComposer(controller: TextEditingController(), linkDraft: LinkPreviewDraft(fetch: (_) async => null), group: const GroupEntity(id: 1, chatRoomId: 1, detailLoaded: true), canPost: true, bloc: group, onSend: () => typedSends++));
    await lockedRecording(tester);
    await tester.tap(find.byKey(const ValueKey('record_send')));
    await settle(tester);
    await settle(tester);
    await settle(tester);
    expect(typedSends, 0, reason: 'a recording is open: the text send is not the answer');
    expect(group.events.whereType<SendGroupMediaEvent>().single.type, MessageContentType.audio);
    expect(bloc.state.isRecording, isFalse);

    final channel = _ChannelBloc();
    await pumpComposer(tester, ChannelComposer(controller: TextEditingController(), linkDraft: LinkPreviewDraft(fetch: (_) async => null), channel: const ChannelEntity(id: 1, chatRoomId: 1), canPost: true, bloc: channel, onSend: () => typedSends++));
    await lockedRecording(tester);
    await tester.tap(find.byKey(const ValueKey('record_send')));
    await settle(tester);
    await settle(tester);
    await settle(tester);
    expect(typedSends, 0);
    expect(channel.events.whereType<SendChannelMediaEvent>().single.type, MessageContentType.audio);
  });

  test('chatSendAction (the one send of every composer): voice while recording, text otherwise', () async {
    var voice = 0;
    var text = 0;
    await chatSendAction(sendVoice: () async => voice++, sendText: () => text++);
    expect([voice, text], [0, 1]);
    bloc.startRecord();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await chatSendAction(sendVoice: () async => voice++, sendText: () => text++);
    expect([voice, text], [1, 1]);
  });

  test('leaving a conversation cancels the open recording so it never shows or sends in another chat', () {
    for (final path in [
      'lib/src/features/messages/presentation/messages/view/messages_page.dart',
      'lib/src/features/groups/presentation/group_chat/view/group_chat_screen.dart',
      'lib/src/features/channels/presentation/channel_chat/view/channel_chat_screen.dart',
    ]) {
      final src = File(path).readAsStringSync();
      final dispose = src.substring(src.indexOf('void dispose()'));
      expect(dispose.substring(0, dispose.indexOf('super.dispose()')), contains('di<TextFieldBloc>().cancelRecord()'), reason: path);
    }
  });

  test('a recorded voice is never dropped for want of a network: the private chat hands it to the outbox like a picked photo', () {
    final src = File('lib/src/features/messages/presentation/messages/view/messages_page.dart').readAsStringSync();
    final voice = src.substring(src.indexOf('Future<void> _voice('));
    expect(voice.substring(0, voice.indexOf(RegExp(r'^  }', multiLine: true))), isNot(contains('isCheckInternet')));
  });
}
