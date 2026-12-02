// The preview screen with the native plugins replaced by fakes (crop, trimmer, first-frame cut, video player):
// it shows, the caption goes out with the result, one tap on send gives one result, going back gives none.
// The plugins themselves are tried on a phone.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/messages/presentation/media_preview/media_preview_screen.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

final List<int> _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

class _Player extends VideoPlayerPlatform {
  final _events = <int, StreamController<VideoEvent>>{};
  int _next = 1;

  @override
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource dataSource) async {
    final id = _next++;
    _events[id] = StreamController<VideoEvent>()
      ..add(VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(seconds: 3),
        size: const Size(720, 1280),
      ));
    return id;
  }

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) => create(options.dataSource);
  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Widget buildView(int playerId) => const SizedBox();
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
  @override
  Future<void> dispose(int playerId) async {
    await _events.remove(playerId)?.close();
  }
}

class _Pops extends NavigatorObserver {
  int count = 0;
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late _Pops pops;
  late List<MethodCall> calls;
  String? cropTo;
  Completer<void>? frameGate;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('chat_preview_plugins_');
    pops = _Pops();
    calls = [];
    cropTo = null;
    frameGate = null;
    VideoPlayerPlatform.instance = _Player();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    void fake(String channel, Future<Object?> Function(MethodCall) handler) =>
        messenger.setMockMethodCallHandler(MethodChannel(channel), (call) {
          calls.add(call);
          return handler(call);
        });
    fake('plugins.hunghd.vn/image_cropper', (_) async => cropTo);
    fake('flutter_video_thumbnail_plus', (_) async {
      await frameGate?.future;
      return '${dir.path}/frame.png';
    });
    fake('video_thumbnail', (_) async => Uint8List.fromList(_png));
    fake('flutter_native_video_trimmer', (_) async => null);
    fake('plugins.flutter.io/path_provider', (_) async => dir.path);
    File('${dir.path}/frame.png').writeAsBytesSync(_png);
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps a just-read image open for a moment; the temp folder is the OS's to clean
    }
  });

  Future<void> openPreview(WidgetTester tester, File file, bool isVideo, void Function(MediaPreviewResult?) onDone) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        navigatorObservers: [pops],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => onDone(await MediaPreviewScreen.open(context, file: file, isVideo: isVideo)),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tapCrop(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('preview_crop')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
  }

  final send = find.byKey(const ValueKey('preview_send'));

  group('a photo', () {
    testWidgets('cropped: the cropper is asked and the cropped file goes out with the caption', (tester) async {
      final photo = File('${dir.path}/p.png')..writeAsBytesSync(_png);
      cropTo = (File('${dir.path}/cropped.jpg')..writeAsBytesSync(_png)).path;
      MediaPreviewResult? result;
      await openPreview(tester, photo, false, (r) => result = r);
      await tapCrop(tester);
      expect(calls.where((c) => c.method == 'cropImage').single.arguments['source_path'], photo.path);
      await tester.enterText(find.byType(TextField), 'cropped one');
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(result!.file.path, cropTo);
      expect(result!.caption, 'cropped one');
    });

    testWidgets('a crop that was cancelled keeps the original photo', (tester) async {
      final photo = File('${dir.path}/p.png')..writeAsBytesSync(_png);
      MediaPreviewResult? result;
      await openPreview(tester, photo, false, (r) => result = r);
      await tapCrop(tester);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(result!.file.path, photo.path);
    });

    testWidgets('two quick taps on send give one result', (tester) async {
      final photo = File('${dir.path}/p.png')..writeAsBytesSync(_png);
      var results = 0;
      await openPreview(tester, photo, false, (_) => results++);
      await tester.tap(send);
      await tester.tap(send, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(results, 1);
      expect(pops.count, 1);
    });

    testWidgets('going back sends nothing', (tester) async {
      final photo = File('${dir.path}/p.png')..writeAsBytesSync(_png);
      final results = <MediaPreviewResult?>[];
      await openPreview(tester, photo, false, results.add);
      await tester.enterText(find.byType(TextField), 'draft');
      await tester.tap(find.byKey(const ValueKey('preview_close')));
      await tester.pumpAndSettle();
      expect(results, [null]);
    });
  });

  group('a video', () {
    late File video;

    setUp(() => video = File('${dir.path}/v.mp4')..writeAsBytesSync([0, 1, 2]));

    testWidgets('the screen shows with no crop button; untouched, it goes out as the original with caption, frame and length', (tester) async {
      MediaPreviewResult? result;
      await openPreview(tester, video, true, (r) => result = r);
      expect(send, findsOneWidget);
      expect(find.byKey(const ValueKey('preview_crop')), findsNothing);
      await tester.enterText(find.byType(TextField), 'the trip');
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(result!.isVideo, isTrue);
      expect(result!.file.path, video.path, reason: 'untouched handles are not re-encoded');
      expect(result!.caption, 'the trip');
      expect(result!.thumb!.path, '${dir.path}/frame.png');
      expect(result!.duration, const Duration(seconds: 3));
    });

    testWidgets('a second tap while the first is still cutting the frame gives one result', (tester) async {
      var results = 0;
      await openPreview(tester, video, true, (_) => results++);
      frameGate = Completer<void>();
      await tester.tap(send);
      await tester.pump();
      await tester.tap(send, warnIfMissed: false);
      await tester.pump();
      expect(calls.where((c) => c.method == 'file'), hasLength(1), reason: 'the frame is cut once');
      frameGate!.complete();
      await tester.pumpAndSettle();
      expect(results, 1);
      expect(pops.count, 1);
    });

    testWidgets('going back sends nothing', (tester) async {
      final results = <MediaPreviewResult?>[];
      await openPreview(tester, video, true, results.add);
      await tester.tap(find.byKey(const ValueKey('preview_close')));
      await tester.pumpAndSettle();
      expect(results, [null]);
    });
  });
}
