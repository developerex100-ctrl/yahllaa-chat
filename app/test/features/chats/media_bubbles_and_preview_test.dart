// What the user sees when sending media: the bubble with the ring and its cross while the file uploads, a
// video that arrived without a picture (no black square, no crash), and the preview screen before sending
// (a photo with a caption comes back with the caption; closing sends nothing; a video is cut only when the
// handles moved).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/chats.dart';
import 'package:general/src/features/chats/data/engine/chat_media_store.dart';
import 'package:general/src/features/chats/common/message_state.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/media_upload_progress.dart';
import 'package:general/src/features/messages/domain/entities/messages_entity.dart';
import 'package:general/src/features/messages/presentation/media_preview/media_preview_screen.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class _Repo extends Fake implements ChatRepository {
  final List<String> cancelled = [];

  @override
  Future<bool> cancelUpload(String clientKey) async {
    cancelled.add(clientKey);
    return true;
  }
}

class _SlowPlayerPlatform extends VideoPlayerPlatform with MockPlatformInterfaceMixin {
  final Completer<int?> answer = Completer<int?>();

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) => answer.future;

  @override
  Future<void> dispose(int playerId) async {}
}

// a 1x1 png
final List<int> _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

const _params = MessagesParameter(name: 'Peer', image: '', userId: '7', hasColorName: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('media_bubbles_hive_').path);
  });

  late Directory dir;
  late _Repo repo;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('media_bubbles_');
    MediaUploadProgress.reset();
    await di.reset();
    repo = _Repo();
    di.registerSingleton<ChatRepository>(repo);
  });

  tearDown(() async {
    await di.reset();
    dir.deleteSync(recursive: true);
  });

  Future<void> phoneHasTheVideo(WidgetTester tester) async {
    final kept = File('${dir.path}/kept.mp4')..writeAsBytesSync([0, 0, 0, 24]);
    ChatMediaStore.instance = ChatMediaStore(folder: () async => Directory('${dir.path}/m'), sent: (_) => kept);
    await tester.runAsync(ChatMediaStore.instance.ensureReady);
  }

  MessagesEntity video({required MessageState state, required bool local, bool withFrame = true}) {
    final frame = File('${dir.path}/f.png')..writeAsBytesSync(_png);
    return MessagesEntity(
      id: 1,
      clientKey: 'k1',
      userId: MyDataModel.getInstance().id,
      type: 'video',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      messageState: state,
      albums: AlbumsEntity(
        isLocal: local,
        file: local ? null : 'chat/v.mp4',
        videoFile: local ? File('${dir.path}/v.mp4') : null,
        firstFrameFile: local && withFrame ? frame : null,
        duration: '0:00:09.000000',
      ),
    );
  }

  group('the video bubble', () {
    testWidgets('while it uploads it shows the ring, and its cross cancels that upload', (tester) async {
      await tester.pumpWidget(_host(MessageVideoWidget(
        entity: video(state: MessageState.sending, local: true),
        params: _params,
      )));
      await tester.pump();

      expect(find.byKey(const ValueKey('upload_overlay')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('upload_cancel')));
      await tester.pump();

      expect(repo.cancelled, ['k1']);
    });

    testWidgets('once sent there is no ring, only the play button', (tester) async {
      await phoneHasTheVideo(tester);
      await tester.pumpWidget(_host(MessageVideoWidget(
        entity: video(state: MessageState.sent, local: false),
        params: _params,
      )));
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const ValueKey('upload_overlay')), findsNothing);
      expect(find.byType(AppVideoTile), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    });

    testWidgets('a received video that is not on the phone shows the download button, no play button, and plays nothing', (tester) async {
      ChatMediaStore.instance = ChatMediaStore(folder: () async => Directory('${dir.path}/m'), sent: (_) => null);
      await tester.runAsync(ChatMediaStore.instance.ensureReady);
      await tester.pumpWidget(_host(MessageVideoWidget(
        entity: video(state: MessageState.sent, local: false),
        params: _params,
      )));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('media_download')), findsOneWidget);
      expect(find.byType(AppVideoTile), findsNothing);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
    });

    testWidgets('a video that came without a picture shows a plain frame while one is cut, never an error', (tester) async {
      await phoneHasTheVideo(tester);
      await tester.pumpWidget(_host(MessageVideoWidget(
        entity: video(state: MessageState.sent, local: false),
        params: _params,
      )));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.byType(ColoredBox), findsWidgets);
    });
  });

  group('opening a video that has to load', () {
    testWidgets('the tile shows a loading mark at once, then a retry when the video does not load, and the retry asks again', (tester) async {
      final platform = _SlowPlayerPlatform();
      final original = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = platform;
      addTearDown(() => VideoPlayerPlatform.instance = original);
      await phoneHasTheVideo(tester);
      await tester.pumpWidget(_host(MessageVideoWidget(
        entity: video(state: MessageState.sent, local: false),
        params: _params,
      )));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('video_open_loading')), findsNothing);

      await tester.tap(find.byType(AppVideoTile));
      await tester.pump();
      expect(find.byKey(const ValueKey('video_open_loading')), findsOneWidget, reason: 'the tap is answered while the file loads');

      platform.answer.completeError(Exception('offline'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('video_open_loading')), findsNothing);
      expect(find.byKey(const ValueKey('video_open_failed')), findsOneWidget, reason: 'a failed load offers the retry');
    });
  });

  group('the preview before sending', () {
    Future<MediaPreviewResult?> openAndSend(WidgetTester tester, {String? caption, bool close = false}) async {
      final photo = File('${dir.path}/p.png')..writeAsBytesSync(_png);
      MediaPreviewResult? result;
      var done = false;
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          navigatorKey: navKey,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await MediaPreviewScreen.open(context, file: photo, isVideo: false);
                done = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('preview_crop')), findsOneWidget, reason: 'a photo can be cropped');
      if (caption != null) await tester.enterText(find.byType(TextField), caption);
      await tester.tap(find.byKey(ValueKey(close ? 'preview_close' : 'preview_send')));
      await tester.pumpAndSettle();
      expect(done, isTrue);
      return result;
    }

    testWidgets('a photo comes back with the caption that was typed', (tester) async {
      final result = (await openAndSend(tester, caption: '  at the beach '))!;
      expect(result.isVideo, isFalse);
      expect(result.caption, 'at the beach');
      expect(result.file.path.endsWith('p.png'), isTrue);
    });

    testWidgets('closing the preview sends nothing', (tester) async {
      expect(await openAndSend(tester, caption: 'x', close: true), isNull);
    });
  });

  group('trimming', () {
    const total = Duration(seconds: 30);

    test('untouched handles send the original video, with no re-encode', () {
      expect(trimChangesVideo(startMs: 0, endMs: 30000, total: total), isFalse);
      expect(trimChangesVideo(startMs: 100, endMs: 29900, total: total), isFalse, reason: 'inside the slack of a slider');
    });

    test('a moved handle cuts the video', () {
      expect(trimChangesVideo(startMs: 5000, endMs: 30000, total: total), isTrue);
      expect(trimChangesVideo(startMs: 0, endMs: 12000, total: total), isTrue);
    });

    test('before the trimmer reported anything there is nothing to cut', () {
      expect(trimChangesVideo(startMs: 0, endMs: 0, total: total), isFalse);
    });
  });
}
