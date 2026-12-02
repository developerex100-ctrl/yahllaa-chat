// A received photo or video the way WhatsApp shows it, in the one piece the private chat, the group and the channel share: a faded
// preview and a download button (with the size) until the file is on the phone; the ring with a cancel while it comes; a retry when
// it failed; the file from the phone afterwards, never downloaded twice. Photos come by themselves unless switched off, videos only
// when switched on. The widget is tried on a store whose states the test drives; the store itself on a fake Dio adapter.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/core/utils/cache/keys_manager.dart';
import 'package:general/src/features/chats/common/media_auto_download_prefs.dart';
import 'package:general/src/features/chats/data/engine/chat_media_store.dart';
import 'package:general/src/features/messages/presentation/messages/view/widgets/media_download_gate.dart';
import 'package:hive/hive.dart';

class _Adapter implements HttpClientAdapter {
  final gets = <String>[];
  final heads = <String>[];
  Completer<void> release = Completer<void>();
  bool failNext = false;
  bool cancelled = false;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    cancelFuture?.then((_) => cancelled = true);
    if (options.method == 'HEAD') {
      heads.add(options.uri.toString());
      return ResponseBody(const Stream.empty(), 200, headers: {
        Headers.contentLengthHeader: ['2097152'],
      });
    }
    gets.add(options.uri.toString());
    if (failNext) {
      failNext = false;
      throw DioException(requestOptions: options, type: DioExceptionType.connectionError);
    }
    final out = StreamController<Uint8List>();
    out.add(Uint8List.fromList([1, 2, 3]));
    unawaited(release.future.then((_) async {
      if (out.isClosed) return;
      out.add(Uint8List.fromList([4, 5, 6]));
      await out.close();
    }));
    return ResponseBody(out.stream, 200, headers: {
      Headers.contentLengthHeader: ['6'],
    });
  }

  @override
  void close({bool force = false}) {}
}

class _Store extends ChatMediaStore {
  final states = <String, ValueNotifier<MediaDownloadState>>{};
  final started = <String>[];
  final cancelled = <String>[];

  @override
  bool get isReady => true;

  @override
  Future<void> ensureReady() async {}

  @override
  File? localSync(String url) => states[url]?.value.file;

  @override
  ValueListenable<MediaDownloadState> watch(String url) =>
      states.putIfAbsent(url, () => ValueNotifier(MediaDownloadState.idle));

  @override
  Future<void> start(String url) async {
    started.add(url);
    (watch(url) as ValueNotifier<MediaDownloadState>).value = const MediaDownloadState(MediaDownloadStatus.downloading, progress: 0.4);
  }

  @override
  void cancel(String url) {
    cancelled.add(url);
    (watch(url) as ValueNotifier<MediaDownloadState>).value = MediaDownloadState.idle;
  }

  @override
  Future<int?> sizeOf(String url) async => 2097152;

  void set(String url, MediaDownloadState s) => (watch(url) as ValueNotifier<MediaDownloadState>).value = s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const url = 'https://cdn.example.test/chat/p1.jpg';
  const videoUrl = 'https://cdn.example.test/chat/v1.mp4';
  late Directory dir;
  late _Store store;
  var built = <File>[];

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('media_gate');
    Hive.init(dir.path);
    await Hive.openBox(KeysManager.USER_BOX);
    store = _Store();
  });

  tearDown(() async {
    await Hive.close();
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  Future<void> pump(WidgetTester tester, String u, ChatMediaKind kind) async {
    built = [];
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: MediaDownloadGate(
              url: u,
              kind: kind,
              width: 200,
              height: 150,
              store: store,
              builder: (_, file) {
                built.add(file);
                return const SizedBox(key: ValueKey('the_media'), width: 200, height: 150);
              },
            ),
          ),
        ),
      ),
    ));
    await settle(tester);
  }

  final download = find.byKey(const ValueKey('media_download'));
  final cancel = find.byKey(const ValueKey('media_cancel'));
  final retry = find.byKey(const ValueKey('media_retry'));
  final media = find.byKey(const ValueKey('the_media'));

  testWidgets('a photo comes by itself by default: the ring while it comes, then the media from the phone', (tester) async {
    await pump(tester, url, ChatMediaKind.photo);
    expect(store.started, [url]);
    expect(cancel, findsOneWidget, reason: 'the ring with a cancel while it comes');
    expect(media, findsNothing, reason: 'nothing shows or plays while it comes down');
    final f = File('${dir.path}/p.jpg')..writeAsBytesSync([1]);
    store.set(url, MediaDownloadState(MediaDownloadStatus.done, progress: 1, file: f));
    await settle(tester);
    expect(media, findsOneWidget);
    expect(built.single.path, f.path);
  });

  testWidgets('a video does not come by itself by default: the preview with a download button and the size; the tap starts it', (tester) async {
    await pump(tester, videoUrl, ChatMediaKind.video);
    expect(store.started, isEmpty);
    expect(download, findsOneWidget);
    expect(find.text('2.0 MB'), findsOneWidget);
    await tester.tap(download);
    await settle(tester);
    expect(store.started, [videoUrl]);
    expect(cancel, findsOneWidget);
    expect(media, findsNothing);
  });

  testWidgets('the settings decide: photos off gives the button, videos on gives the download by itself', (tester) async {
    await tester.runAsync(() => MediaAutoDownloadPrefs.setAutoDownloadEnabled(ChatMediaKind.photo, false));
    await pump(tester, url, ChatMediaKind.photo);
    expect(store.started, isEmpty);
    expect(download, findsOneWidget);

    store = _Store();
    await tester.runAsync(() => MediaAutoDownloadPrefs.setAutoDownloadEnabled(ChatMediaKind.video, true));
    await pump(tester, videoUrl, ChatMediaKind.video);
    expect(store.started, [videoUrl]);
    expect(cancel, findsOneWidget);
  });

  testWidgets('the cancel stops the download and gives the button back', (tester) async {
    await pump(tester, videoUrl, ChatMediaKind.video);
    await tester.tap(download);
    await settle(tester);
    await tester.tap(cancel);
    await settle(tester);
    expect(store.cancelled, [videoUrl]);
    expect(download, findsOneWidget);
    expect(cancel, findsNothing);
    expect(media, findsNothing);
  });

  testWidgets('a failed download gives a retry; the retry starts it again', (tester) async {
    store.set(url, const MediaDownloadState(MediaDownloadStatus.failed));
    await pump(tester, url, ChatMediaKind.photo);
    expect(retry, findsOneWidget);
    expect(media, findsNothing);
    await tester.tap(retry);
    await settle(tester);
    expect(store.started, [url]);
    expect(cancel, findsOneWidget);
  });

  testWidgets('a file already on the phone is shown at once, nothing is asked', (tester) async {
    final f = File('${dir.path}/q.jpg')..writeAsBytesSync([1]);
    store.set(url, MediaDownloadState(MediaDownloadStatus.done, progress: 1, file: f));
    await pump(tester, url, ChatMediaKind.photo);
    expect(media, findsOneWidget);
    expect(store.started, isEmpty);
  });

  test('the auto-download defaults are the ones of WhatsApp: photos on, videos off', () {
    expect(MediaAutoDownloadPrefs.isAutoDownloadEnabled(ChatMediaKind.photo), isTrue);
    expect(MediaAutoDownloadPrefs.isAutoDownloadEnabled(ChatMediaKind.video), isFalse);
  });

  group('the store, on a fake storage host', () {
    late _Adapter net;
    late ChatMediaStore real;
    setUp(() {
      EndPoints.setStorageBaseUrl('https://cdn.example.test/');
      net = _Adapter();
      final dio = Dio()..httpClientAdapter = net;
      real = ChatMediaStore(dio: () => dio, folder: () async => Directory('${dir.path}/chat_media'), sent: (_) => null);
    });

    test('the file is downloaded once with progress, kept on the phone, and the second ask reads it', () async {
      await real.ensureReady();
      final f = real.start(url);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(real.watch(url).value.status, MediaDownloadStatus.downloading);
      net.release.complete();
      await f;
      final state = real.watch(url).value;
      expect(state.status, MediaDownloadStatus.done);
      expect(state.file!.readAsBytesSync(), [1, 2, 3, 4, 5, 6]);
      expect(real.localSync(url)!.path, state.file!.path);
      await real.start(url);
      expect(net.gets.length, 1);
    });

    test('the cancel stops the request and leaves nothing on the phone', () async {
      await real.ensureReady();
      final f = real.start(url);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      real.cancel(url);
      await f;
      expect(net.cancelled, isTrue);
      expect(real.watch(url).value.status, MediaDownloadStatus.idle);
      expect(real.localSync(url), isNull);
    });

    test('a failure is kept as failed, and the retry brings the file', () async {
      await real.ensureReady();
      net.failNext = true;
      await real.start(url);
      expect(real.watch(url).value.status, MediaDownloadStatus.failed);
      net.release.complete();
      await real.start(url);
      expect(real.watch(url).value.status, MediaDownloadStatus.done);
    });

    test('a link of a foreign host is never requested', () async {
      await real.ensureReady();
      await real.start('https://evil.example.org/p.jpg');
      expect(net.gets, isEmpty);
      expect(real.watch('https://evil.example.org/p.jpg').value.status, MediaDownloadStatus.failed);
    });

    test('the size comes from one header-only request, asked once', () async {
      expect(await real.sizeOf(url), 2097152);
      expect(await real.sizeOf(url), 2097152);
      expect(net.heads.length, 1);
    });
  });
}
